import { validLastResortUse } from '../core/PreKeyPolicy';
import { REGISTRATION_PRE_KEY_ID_LIMIT } from './ProtocolProfile';
import util from '@ohos.util';
import { EncryptedPreKey } from './EncryptedPreKey';
import { IdentityNamespace } from './LocalIdentity';
import { OutgoingEnvelope } from './RegistrationTransport';
import { SignalAttachmentDraft, SignalAttachmentPointer } from './SignalAttachment';
import { exportAttachmentPointer, restoreAttachmentPointer } from './AttachmentBackup';

export interface SignalPeerSession {
  // Preserve the persisted name used by the original receive store.
  sender: string;
  device: number;
  identity: string;
  record: string;
}

export interface ReceivedText {
  id: string;
  sender: string;
  text: string;
  timestamp: number;
  attachments?: SignalAttachmentPointer[];
}

export interface ReceivedSignalEvent {
  id: string;
  sender: string;
  timestamp: number;
  kind: 'receipt' | 'typing' | 'profile-key';
  action: number;
  timestamps: number[];
}

export interface SentSignalMessage {
  destination: string;
  timestamp: number;
  text: string;
  status: 'pending' | 'sent';
  attachments?: SignalAttachmentPointer[];
}

export interface SignalConversationPreference {
  destination: string;
  title: string;
  pinned: boolean;
  archived: boolean;
  readThrough: number;
}

export interface SignalPeerProfile {
  sender: string;
  key: string;
  timestamp: number;
}

export interface SignalSessionState {
  sessions: SignalPeerSession[];
  messages: ReceivedText[];
  events: ReceivedSignalEvent[];
  profiles: SignalPeerProfile[];
  consumedEc: number[];
  consumedKyber: number[];
  usedLastResort?: string[];
  sentMessages?: SentSignalMessage[];
  conversationPreferences?: SignalConversationPreference[];
  outbox: OutgoingEnvelope[];
  attachmentDrafts: SignalAttachmentDraft[];
  migratedOutgoing: string[];
}

export class SignalSessionStore {
  private static active: Map<string, Promise<void>> = new Map();
  private storage: EncryptedPreKey;
  private key: string;

  constructor(directory: string, account: string, namespace: IdentityNamespace) {
    if (!/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(account)) {
      throw new Error('Invalid Signal account identity');
    }
    const owner = account.toLowerCase() + '.' + namespace;
    this.key = directory + '/' + owner;
    this.storage = new EncryptedPreKey(directory, owner, 'incoming-messages');
  }

  private parse(bytes: Uint8Array | null): SignalSessionState {
    if (!bytes) {
      return { sessions: [], messages: [], events: [], profiles: [], consumedEc: [], consumedKyber: [], outbox: [], attachmentDrafts: [],
        migratedOutgoing: [] };
    }
    try {
      const text = util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(bytes);
      const state = JSON.parse(text) as SignalSessionState;
      if (!state || !Array.isArray(state.sessions) || !Array.isArray(state.messages) ||
          !Array.isArray(state.consumedEc) || !Array.isArray(state.consumedKyber)) {
        throw new Error('Invalid encrypted Signal session store');
      }
      // Existing encrypted inboxes already contain peer records and consumed pre-key IDs.
      state.outbox = state.outbox ?? [];
      state.migratedOutgoing = state.migratedOutgoing ?? [];
      state.events = state.events ?? [];
      state.profiles = state.profiles ?? [];
      state.attachmentDrafts = state.attachmentDrafts ?? [];
      state.usedLastResort = state.usedLastResort ?? [];
      state.sentMessages = state.sentMessages ?? [];
      state.conversationPreferences = state.conversationPreferences ?? [];
      if (!Array.isArray(state.outbox) || !Array.isArray(state.migratedOutgoing) || !Array.isArray(state.events) ||
          !Array.isArray(state.profiles) || !Array.isArray(state.attachmentDrafts) ||
          !Array.isArray(state.sentMessages) || !Array.isArray(state.conversationPreferences) ||
          !Array.isArray(state.usedLastResort) || !state.usedLastResort.every((value: string) =>
            validLastResortUse(value, REGISTRATION_PRE_KEY_ID_LIMIT))) {
        throw new Error('Invalid encrypted Signal session metadata');
      }
      return state;
    } finally { bytes.fill(0); }
  }

  async read(): Promise<SignalSessionState> {
    return this.parse(await this.storage.read());
  }

  async exportAttachment(messageId: string, index: number, portableWaveforms: boolean = false): Promise<Uint8Array> {
    const state = await this.read();
    const message = state.messages.find((value: ReceivedText) => value.id === messageId);
    if (!Number.isInteger(index) || index < 0 || !message?.attachments?.[index]) throw new Error('Attachment to back up not found');
    return exportAttachmentPointer(message.attachments[index], portableWaveforms);
  }

  async restoreAttachment(message: ReceivedText, index: number, bytes: Uint8Array,
    portableWaveforms: boolean = false): Promise<void> {
    if (!message.id || !/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(message.sender) ||
        !Number.isSafeInteger(message.timestamp) || message.timestamp < 0 || !Number.isInteger(index) || index < 0) {
      throw new Error('Invalid backup message identity');
    }
    const attachment = restoreAttachmentPointer(bytes, portableWaveforms);
    await this.update(async (state: SignalSessionState) => {
      let saved = state.messages.find((value: ReceivedText) => value.id === message.id);
      if (saved && (saved.sender !== message.sender || saved.timestamp !== message.timestamp || saved.text !== message.text)) {
        throw new Error('Backup message conflicts with the existing message');
      }
      if (!saved) {
        saved = {id: message.id, sender: message.sender, timestamp: message.timestamp, text: message.text, attachments: []};
        state.messages.push(saved);
      }
      saved.attachments = saved.attachments ?? [];
      if (index > saved.attachments.length) throw new Error('Backup attachment order has a gap');
      saved.attachments[index] = attachment;
    });
  }

  async update<T>(change: (state: SignalSessionState) => Promise<T>): Promise<T> {
    const previous = SignalSessionStore.active.get(this.key) ?? Promise.resolve();
    let release = (): void => {};
    const current = new Promise<void>((resolve: () => void) => { release = resolve; });
    SignalSessionStore.active.set(this.key, current);
    await previous;
    try {
      const bytes = await this.storage.read();
      const state = this.parse(bytes);
      const result = await change(state);
      const updated = new util.TextEncoder().encodeInto(JSON.stringify(state));
      try { await this.storage.write(updated, bytes !== null); }
      finally { updated.fill(0); }
      return result;
    } finally {
      release();
      if (SignalSessionStore.active.get(this.key) === current) SignalSessionStore.active.delete(this.key);
    }
  }
}
