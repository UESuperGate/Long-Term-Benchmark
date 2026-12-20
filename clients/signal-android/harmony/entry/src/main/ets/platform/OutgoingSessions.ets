import util from '@ohos.util';
import fs from '@ohos.file.fs';
import crypto from '@ohos.security.cryptoFramework';
import native, { OutgoingSessionBundle, OutgoingSessionState } from 'libsignalprobe.so';
import { EncryptedPreKey } from './EncryptedPreKey';
import { LocalIdentity } from './LocalIdentity';
import { OutgoingEnvelope, RemotePreKeyBundle, SignalAttachmentUpload } from './RegistrationTransport';
import { ATTACHMENT_CHUNK_BYTES, MAX_ATTACHMENT_CIPHERTEXT_BYTES, readAttachmentChunk, sealSignalAttachment,
  signalAttachmentName, SignalAttachmentDraft, SignalAttachmentUploadSource } from './SignalAttachment';
import { SignalPeerSession, SignalSessionState, SignalSessionStore } from './SignalSessionStore';
import { AudioWaveformRecord } from '../core/AudioWaveform';
import { PORTABLE_WAVEFORMS_ENABLED } from './WaveformProfile';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const KEY_BYTES = 33;
const HEADER_BYTES = KEY_BYTES + 1;
const DEVICE_BYTES = 7;

interface DeviceSession {
  deviceId: number;
  registrationId: number;
  record: Uint8Array;
}

interface SavedSessions {
  remoteIdentity: Uint8Array;
  devices: DeviceSession[];
  pending: OutgoingEnvelope | null;
}

function appendVarint(bytes: number[], value: number): void {
  while (value >= 128) {
    bytes.push(value % 128 + 128);
    value = Math.floor(value / 128);
  }
  bytes.push(value);
}

function fieldBytes(header: number[], tag: number, data: Uint8Array): void {
  appendVarint(header, tag);
  appendVarint(header, data.length);
  for (const byte of data) header.push(byte);
}

function varintField(header: number[], tag: number, value: number): void {
  header.push(tag);
  appendVarint(header, value);
}

export function messageContent(text: string, timestamp: number, draft?: SignalAttachmentDraft,
  portableAudio: boolean = false): Uint8Array {
  // OpenHarmony's TextEncoder returns undefined for empty input.
  const body = text.length ? new util.TextEncoder().encodeInto(text) : new Uint8Array(0);
  const fields: number[] = [];
  try {
    if ((!body.length && !draft) || body.length > 64 * 1024) throw new Error('Enter a Signal message up to 64 KiB');
    if (body.length) fieldBytes(fields, 0x0a, body);
    if (draft) {
      if (draft.waveformPending) throw new Error('Audio waveform generation is pending');
      const pointer: number[] = [];
      const encoder = new util.TextEncoder();
      const base64 = new util.Base64Helper();
      const key = base64.decodeSync(draft.key);
      try {
        fieldBytes(pointer, 0x12, encoder.encodeInto(draft.contentType));
        fieldBytes(pointer, 0x1a, key);
        varintField(pointer, 0x20, draft.size);
        fieldBytes(pointer, 0x32, base64.decodeSync(draft.digest));
        fieldBytes(pointer, 0x3a, encoder.encodeInto(draft.name));
        if (draft.flags !== undefined) {
          if (!Number.isSafeInteger(draft.flags) || draft.flags < 0 || draft.flags > 0xffffffff) {
            throw new Error('Invalid Signal attachment flags');
          }
          varintField(pointer, 0x40, draft.flags);
        }
        varintField(pointer, 0x70, draft.cdn);
        fieldBytes(pointer, 0x7a, encoder.encodeInto(draft.remoteId));
        if (portableAudio && draft.audioWaveform !== undefined) {
          if (draft.audioWaveform.length > 100 || !draft.audioWaveform.every((v: number) => Number.isInteger(v) && v >= 0 && v <= 255)) {
            throw new Error('Invalid outgoing audio waveform');
          }
          fieldBytes(pointer, 170, Uint8Array.from(draft.audioWaveform));
        }
        if (portableAudio && draft.audioDurationSeconds !== undefined) {
          if (!Number.isFinite(draft.audioDurationSeconds) || draft.audioDurationSeconds < 0) throw new Error('Invalid audio duration');
          const duration = new ArrayBuffer(4);
          new DataView(duration).setFloat32(0, draft.audioDurationSeconds, true);
          appendVarint(pointer, 181);
          for (const byte of new Uint8Array(duration)) pointer.push(byte);
        }
        const bytes = Uint8Array.from(pointer);
        try { fieldBytes(fields, 0x12, bytes); }
        finally { bytes.fill(0); }
      } finally {
        key.fill(0);
        pointer.fill(0);
      }
    }
    varintField(fields, 0x38, timestamp);
    const content: number[] = [0x0a];
    appendVarint(content, fields.length);
    const terminator = content.length + fields.length;
    // PushTransportDetails adds a 0x80 marker and leaves room for the cipher's padding byte.
    const padded = new Uint8Array(Math.ceil((terminator + 2) / 160) * 160 - 1);
    padded.set(content);
    for (let index = 0; index < fields.length; index++) padded[content.length + index] = fields[index];
    padded[terminator] = 0x80;
    return padded;
  } finally {
    body.fill(0);
    fields.fill(0);
  }
}

export function sessionDestination(value: string): string {
  const pni = value.slice(0, 4).toUpperCase() === 'PNI:';
  const uuid = (pni ? value.slice(4) : value).toLowerCase();
  if (!UUID.test(uuid)) throw new Error('Invalid Signal recipient identity');
  return pni ? 'PNI:' + uuid : uuid;
}

function readLegacySession(record: Uint8Array, destination: string): SavedSessions {
    if (record.length < HEADER_BYTES || record[0] !== 5 || record[KEY_BYTES] === 0) {
      throw new Error('Invalid Signal session record');
    }
    const data = new DataView(record.buffer, record.byteOffset, record.byteLength);
    const seen = new Set<number>();
    const devices: DeviceSession[] = [];
    let offset = HEADER_BYTES;
    for (let index = 0; index < record[KEY_BYTES]; index++) {
      if (offset + DEVICE_BYTES > record.length) throw new Error('Incomplete Signal session');
      const device = data.getUint8(offset);
      const registration = data.getUint16(offset + 1);
      const size = data.getUint32(offset + 3);
      offset += DEVICE_BYTES;
      if (device < 1 || device > 127 || seen.has(device) || size === 0 || offset + size > record.length ||
          native.sessionRegistrationId(record.subarray(offset, offset + size)) !== registration) {
        throw new Error('Invalid Signal device session');
      }
      seen.add(device);
      devices.push({ deviceId: device, registrationId: registration, record: record.subarray(offset, offset + size) });
      offset += size;
    }
    let pending: OutgoingEnvelope | null = null;
    if (offset < record.length) {
      const reader = util.TextDecoder.create('utf-8', { fatal: true });
      pending = JSON.parse(reader.decodeToString(record.subarray(offset))) as OutgoingEnvelope;
      if (!pending || pending.destination !== destination || !Number.isSafeInteger(pending.timestamp) ||
          pending.timestamp <= 0 || !Array.isArray(pending.messages) || pending.messages.length !== devices.length) {
        throw new Error('Invalid Signal outbox record');
      }
    }
    return { remoteIdentity: record.subarray(0, KEY_BYTES), devices, pending };
}

export async function migrateOutgoingSession(state: SignalSessionState, directory: string, localAccount: string,
  destination: string): Promise<void> {
  if (state.migratedOutgoing.includes(destination)) return;
  const legacy = new EncryptedPreKey(directory, localAccount + '.' + destination.replace(':', '-'), 'outgoing-session');
  const bytes = await legacy.read();
  try {
    if (bytes) {
      const previous = readLegacySession(bytes, destination);
      const base64 = new util.Base64Helper();
      const identity = base64.encodeToStringSync(previous.remoteIdentity);
      // Preserve any newer inbound ratchet already saved for the same device.
      const known = state.sessions.filter((peer: SignalPeerSession) => peer.sender === destination);
      if (known.every((peer: SignalPeerSession) => peer.identity === identity)) {
        for (const device of previous.devices) {
          if (known.some((peer: SignalPeerSession) => peer.device === device.deviceId)) continue;
          state.sessions.push({ sender: destination, device: device.deviceId, identity,
            record: base64.encodeToStringSync(device.record) });
        }
      }
      if (previous.pending && !state.outbox.some((envelope: OutgoingEnvelope) => envelope.destination === destination)) {
        state.outbox.push(previous.pending);
      }
    }
    state.migratedOutgoing.push(destination);
  } finally { bytes?.fill(0); }
}

export class OutgoingSessions {
  private store: SignalSessionStore;
  private directory: string;
  private localAccount: string;
  private destination: string;
  private uploadFile: string;

  constructor(directory: string, localAccount: string, destination: string) {
    this.destination = sessionDestination(destination);
    this.directory = directory;
    this.localAccount = localAccount;
    this.store = new SignalSessionStore(directory, localAccount, 'aci');
    this.uploadFile = directory + '/signal.upload.' + localAccount.toLowerCase() + '.' + this.destination.replace(':', '-') + '.enc';
  }

  async restore(): Promise<number> {
    const state = await this.store.read();
    if (state.migratedOutgoing.includes(this.destination)) {
      return state.sessions.filter((peer: SignalPeerSession) => peer.sender === this.destination).length;
    }
    return this.store.update(async (current: SignalSessionState) => {
      await migrateOutgoingSession(current, this.directory, this.localAccount, this.destination);
      return current.sessions.filter((peer: SignalPeerSession) => peer.sender === this.destination).length;
    });
  }

  async establish(localRegistrationId: number, bundle: RemotePreKeyBundle): Promise<number> {
    const base64 = new util.Base64Helper();
    const decode = (value: string): Uint8Array => base64.decodeSync(value + '='.repeat((4 - value.length % 4) % 4));
    const identity = new LocalIdentity('aci');
    const remoteIdentity = decode(bundle.identityKey);
    const devices: SignalPeerSession[] = [];
    try {
      for (const device of bundle.devices) {
        const input: OutgoingSessionBundle = {
          destination: this.destination, deviceId: device.deviceId, localRegistrationId,
          localDestination: this.localAccount, localDeviceId: 1,
          remoteRegistrationId: device.registrationId, remoteIdentity,
          signedKeyId: device.signedPreKey.keyId, signedKey: decode(device.signedPreKey.publicKey),
          signedSignature: decode(device.signedPreKey.signature),
          kyberKeyId: device.pqPreKey.keyId, kyberKey: decode(device.pqPreKey.publicKey),
          kyberSignature: decode(device.pqPreKey.signature), oneTimeKeyId: device.preKey?.keyId,
          oneTimeKey: device.preKey ? decode(device.preKey.publicKey) : undefined
        };
        const record = await identity.establishOutgoingSession(input);
        try {
          if (native.sessionRegistrationId(record) !== device.registrationId) throw new Error('Unexpected Signal session identity');
          devices.push({ sender: this.destination, device: device.deviceId, identity: base64.encodeToStringSync(remoteIdentity),
            record: base64.encodeToStringSync(record) });
        } finally { record.fill(0); }
      }
      return await this.store.update(async (state: SignalSessionState) => {
        await migrateOutgoingSession(state, this.directory, this.localAccount, this.destination);
        const current = state.sessions.filter((peer: SignalPeerSession) => peer.sender === this.destination).length;
        if (current) return current;
        state.sessions.push(...devices);
        return devices.length;
      });
    } finally {
      remoteIdentity.fill(0);
    }
  }

  async pendingMessage(): Promise<OutgoingEnvelope | null> {
    const state = await this.store.read();
    return state.outbox.find((envelope: OutgoingEnvelope) => envelope.destination === this.destination) ?? null;
  }

  async pendingAttachment(): Promise<SignalAttachmentDraft | null> {
    const state = await this.store.read();
    return state.attachmentDrafts.find(draft => draft.destination === this.destination) ?? null;
  }

  async discardPendingAttachment(expectedId?: string): Promise<void> {
    await this.store.update(async (state: SignalSessionState) => {
      const index = state.attachmentDrafts.findIndex(draft => draft.destination === this.destination);
      if (index < 0) return;
      if (expectedId !== undefined && state.attachmentDrafts[index].id !== expectedId) return;
      if (fs.accessSync(this.uploadFile)) fs.unlinkSync(this.uploadFile);
      state.attachmentDrafts.splice(index, 1);
    });
  }

  async stageAttachment(uri: string, name: string, contentType: string, flags?: number): Promise<SignalAttachmentDraft> {
    const source = fs.openSync(uri, fs.OpenMode.READ_ONLY);
    try { return await this.stageAttachmentFromDescriptor(source.fd, name, contentType, flags, false); }
    finally { fs.closeSync(source); }
  }

  // Borrowed descriptor: recording can remain anonymous from its first byte.
  // The caller retains ownership and closes it after the encrypted transaction.
  async stageAttachmentFromDescriptor(sourceDescriptor: number, name: string, contentType: string,
    flags?: number, rewind: boolean = true): Promise<SignalAttachmentDraft> {
    if (flags !== undefined && (!Number.isSafeInteger(flags) || flags < 0 || flags > 0xffffffff)) {
      throw new Error('Invalid Signal attachment flags');
    }
    return this.store.update(async (state: SignalSessionState) => {
      if (!state.sessions.some(peer => peer.sender === this.destination)) throw new Error('Open an encrypted recipient session first');
      if (state.outbox.some(envelope => envelope.destination === this.destination) ||
          state.attachmentDrafts.some(draft => draft.destination === this.destination)) {
        throw new Error('Retry the pending Signal message first');
      }
      const temporary = this.uploadFile + '.tmp';
      try {
        // Fresh content-provider streams need not support seeking. Recorded
        // descriptors are seekable and must be rewound after AVRecorder stops.
        if (rewind) fs.lseek(sourceDescriptor, 0);
        const size = fs.statSync(sourceDescriptor).size;
        const staged = fs.openSync(temporary, fs.OpenMode.WRITE_ONLY | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
        let draft: SignalAttachmentDraft;
        try {
          const sealed = await sealSignalAttachment(sourceDescriptor, staged.fd, size);
          fs.fsyncSync(staged.fd);
          const id = new util.Base64Helper().encodeToStringSync((await crypto.createRandom().generateRandom(12)).data);
          draft = { destination: this.destination, id, size, name: signalAttachmentName(name), contentType, flags,
            key: sealed.key, digest: sealed.digest, uploadPath: '', remoteId: '', cdn: 0 };
        } finally { fs.closeSync(staged); }
        fs.renameSync(temporary, this.uploadFile);
        state.attachmentDrafts.push(draft);
        return draft;
      } finally {
        if (fs.accessSync(temporary)) fs.unlinkSync(temporary);
      }
    });
  }

  async bindAttachmentUpload(id: string, upload: SignalAttachmentUpload, previousPath: string = ''): Promise<SignalAttachmentDraft> {
    return this.store.update(async (state: SignalSessionState) => {
      const draft = state.attachmentDrafts.find(row => row.destination === this.destination && row.id === id);
      if (!draft) throw new Error('The pending Signal file changed');
      if (draft.waveformPending) throw new Error('Audio waveform generation is pending');
      if (draft.uploadPath !== previousPath) return draft;
      draft.uploadPath = upload.path;
      draft.remoteId = upload.remoteId;
      draft.cdn = upload.cdn;
      return draft;
    });
  }

  async withStagedAttachment(draft: SignalAttachmentDraft,
    upload: (source: SignalAttachmentUploadSource) => Promise<void>): Promise<void> {
    if (draft.destination !== this.destination) throw new Error('The staged Signal file belongs to another recipient');
    const file = fs.openSync(this.uploadFile, fs.OpenMode.READ_ONLY);
    try {
      const length = fs.statSync(file.fd).size;
      if (length <= 0 || length > MAX_ATTACHMENT_CIPHERTEXT_BYTES) throw new Error('Invalid staged Signal file');
      const digest = crypto.createMd('SHA256');
      for (let offset = 0; offset < length; offset += ATTACHMENT_CHUNK_BYTES) {
        const buffer = new ArrayBuffer(Math.min(ATTACHMENT_CHUNK_BYTES, length - offset));
        readAttachmentChunk(file.fd, buffer);
        await digest.update({ data: new Uint8Array(buffer) });
      }
      if (new util.Base64Helper().encodeToStringSync((await digest.digest()).data) !== draft.digest) {
        throw new Error('The staged Signal file was damaged');
      }
      await upload({ length, read: (offset: number, count: number): ArrayBuffer => {
        if (!Number.isInteger(offset) || !Number.isInteger(count) || offset < 0 || count <= 0 ||
            count > ATTACHMENT_CHUNK_BYTES || offset + count > length) throw new Error('Invalid staged Signal file range');
        if (fs.lseek(file.fd, offset) !== offset) throw new Error('Could not seek the staged Signal file');
        const buffer = new ArrayBuffer(count);
        readAttachmentChunk(file.fd, buffer);
        return buffer;
      } });
    } finally { fs.closeSync(file); }
  }

  async queueText(localRegistrationId: number, text: string): Promise<OutgoingEnvelope> {
    return this.queueMessage(localRegistrationId, text);
  }

  async prepareAudioWaveform(id: string,
    generate: (draft: SignalAttachmentDraft) => Promise<AudioWaveformRecord>): Promise<SignalAttachmentDraft> {
    const draft = await this.store.update(async (state: SignalSessionState) => {
      const current = state.attachmentDrafts.find(row => row.destination === this.destination && row.id === id);
      if (!current) throw new Error('The pending Signal file changed');
      if (!current.contentType.toLowerCase().startsWith('audio/')) return current;
      if (current.audioWaveform?.length && current.audioDurationSeconds !== undefined && !current.waveformPending) return current;
      current.waveformPending = true;
      return current;
    });
    if (!draft.waveformPending) return draft;
    const waveform = await generate(draft);
    if (waveform.bars.length !== 100 || !Number.isSafeInteger(waveform.durationUs) || waveform.durationUs <= 0) {
      throw new Error('Invalid generated audio waveform');
    }
    return this.store.update(async (state: SignalSessionState) => {
      const current = state.attachmentDrafts.find(row => row.destination === this.destination && row.id === id);
      if (!current || current.digest !== draft.digest) throw new Error('The pending Signal file changed');
      current.audioWaveform = Array.from(waveform.bars);
      current.audioDurationSeconds = waveform.durationUs / 1000000;
      current.waveformPending = false;
      return current;
    });
  }

  async queueAttachment(localRegistrationId: number, draftId: string, caption: string = ''): Promise<OutgoingEnvelope> {
    return this.queueMessage(localRegistrationId, caption, draftId);
  }

  private async queueMessage(localRegistrationId: number, text: string, draftId?: string): Promise<OutgoingEnvelope> {
    return this.store.update(async (state: SignalSessionState) => {
      await migrateOutgoingSession(state, this.directory, this.localAccount, this.destination);
      const devices = state.sessions.filter((peer: SignalPeerSession) => peer.sender === this.destination);
      if (!devices.length) throw new Error('Open an encrypted recipient session first');
      if (state.outbox.some((envelope: OutgoingEnvelope) => envelope.destination === this.destination)) {
        throw new Error('Retry the pending Signal message first');
      }
      const draftIndex = state.attachmentDrafts.findIndex(row => row.destination === this.destination);
      const draft = draftIndex < 0 ? undefined : state.attachmentDrafts[draftIndex];
      if (draftId && draft?.waveformPending) throw new Error('Audio waveform generation is pending');
      if (draftId && (!draft || draft.id !== draftId || !draft.remoteId || !draft.uploadPath)) {
        throw new Error('The pending Signal file has no completed upload');
      }
      if (!draftId && draft) throw new Error('Retry the pending Signal file first');
      const timestamp = Date.now();
      const plaintext = messageContent(text, timestamp, draft, PORTABLE_WAVEFORMS_ENABLED);
      const identity = new LocalIdentity('aci');
      const base64 = new util.Base64Helper();
      const pending: OutgoingEnvelope = { destination: this.destination, timestamp, messages: [], online: false, urgent: true };
      try {
        for (const device of devices) {
          const context: OutgoingSessionState = { destination: this.destination, localRegistrationId, deviceId: device.device,
            localDestination: this.localAccount, localDeviceId: 1,
            remoteIdentity: base64.decodeSync(device.identity), record: base64.decodeSync(device.record) };
          try {
            const encrypted = await identity.encryptOutgoingMessage(context, plaintext);
            try {
              if (encrypted.type !== 2 && encrypted.type !== 3) throw new Error('Unsupported Signal encrypted message type');
              pending.messages.push({ type: encrypted.type === 2 ? 1 : 3, destinationDeviceId: device.device,
                destinationRegistrationId: native.sessionRegistrationId(encrypted.record),
                content: base64.encodeToStringSync(encrypted.ciphertext) });
              device.record = base64.encodeToStringSync(encrypted.record);
            } finally { encrypted.record.fill(0); }
          } finally { context.record.fill(0); }
        }
        // Commit the advanced ratchet and exact envelope together before uploading.
        state.outbox.push(pending);
        // Keep the actual sent body in the same encrypted transaction as its
        // advanced ratchet/envelope. A lost acknowledgement must not lose or
        // duplicate the conversation row when the exact ciphertext is retried.
        state.sentMessages = state.sentMessages ?? [];
        state.sentMessages.push({ destination: this.destination, timestamp, text, status: 'pending',
          attachments: draft ? [{ remoteId: draft.remoteId, cdn: draft.cdn, contentType: draft.contentType,
            name: draft.name, size: draft.size, key: draft.key, digest: draft.digest, flags: draft.flags,
            audioWaveform: draft.audioWaveform, audioDurationSeconds: draft.audioDurationSeconds }] : undefined });
        if (draft) state.attachmentDrafts.splice(draftIndex, 1);
        return pending;
      } finally { plaintext.fill(0); }
    });
  }

  async acknowledge(timestamp: number): Promise<void> {
    await this.store.update(async (state: SignalSessionState) => {
      const pending = state.outbox.findIndex((envelope: OutgoingEnvelope) => envelope.destination === this.destination);
      if (pending < 0 || state.outbox[pending].timestamp !== timestamp) throw new Error('The pending Signal message changed');
      if (fs.accessSync(this.uploadFile)) fs.unlinkSync(this.uploadFile);
      state.outbox.splice(pending, 1);
      const message = state.sentMessages?.find(row => row.destination === this.destination && row.timestamp === timestamp);
      if (message) message.status = 'sent';
    });
  }
}
