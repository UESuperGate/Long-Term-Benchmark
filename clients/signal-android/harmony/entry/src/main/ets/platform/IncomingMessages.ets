import util from '@ohos.util';
import { IncomingSessionState } from 'libsignalprobe.so';
import { IdentityNamespace, LocalIdentity } from './LocalIdentity';
import { migrateOutgoingSession, sessionDestination } from './OutgoingSessions';
import { IncomingEnvelope } from './RegistrationTransport';
import { signalAttachmentName, SignalAttachmentPointer } from './SignalAttachment';
import { ReceivedText, SignalPeerSession, SignalSessionState, SignalSessionStore } from './SignalSessionStore';

const UNUSED_PRE_KEY = 0xffffffff;
const PROFILE_KEY_UPDATE = 4;
const PROFILE_KEY_LENGTH = 32;

export interface DecodedSignalContent {
  kind: 'text' | 'receipt' | 'typing' | 'profile-key';
  text: string;
  action: number;
  timestamps: number[];
  profileKey?: Uint8Array;
  attachments?: SignalAttachmentPointer[];
}

class ContentReader {
  private offset: number = 0;
  private data: Uint8Array;

  constructor(data: Uint8Array) { this.data = data; }

  done(): boolean { return this.offset === this.data.length; }

  varint(): number {
    let value = 0;
    for (let factor = 1; factor <= 2 ** 49 && this.offset < this.data.length; factor *= 128) {
      const byte = this.data[this.offset++];
      value += (byte & 0x7f) * factor;
      if (!Number.isSafeInteger(value)) break;
      if (byte < 128) return value;
    }
    throw new Error('Invalid Signal message field');
  }

  private take(length: number): Uint8Array {
    if (length > this.data.length - this.offset) throw new Error('Incomplete Signal message field');
    const field = this.data.subarray(this.offset, this.offset + length);
    this.offset += length;
    return field;
  }

  bytes(): Uint8Array { return this.take(this.varint()); }
  float32(): number {
    const bytes = this.take(4);
    return new DataView(bytes.buffer, bytes.byteOffset, 4).getFloat32(0, true);
  }

  positiveFixed64(): string {
    const bytes = this.take(8);
    if (bytes[7] >= 128) throw new Error('Invalid legacy Signal attachment identifier');
    const digits: number[] = [0];
    for (let index = bytes.length - 1; index >= 0; index--) {
      let carry = bytes[index];
      for (let digit = 0; digit < digits.length; digit++) {
        const value = digits[digit] * 256 + carry;
        digits[digit] = value % 10;
        carry = Math.floor(value / 10);
      }
      while (carry) {
        digits.push(carry % 10);
        carry = Math.floor(carry / 10);
      }
    }
    return digits.reverse().join('');
  }

  skip(wire: number): void {
    if (wire === 0) this.varint();
    else if (wire === 1) this.take(8);
    else if (wire === 2) this.bytes();
    else if (wire === 5) this.take(4);
    else throw new Error('Unsupported Signal message field');
  }
}

function readAttachment(data: ContentReader, portableAudio: boolean): SignalAttachmentPointer {
  const utf8 = util.TextDecoder.create('utf-8', { fatal: true });
  let remoteId = '';
  let cdn = 0;
  let name = '';
  let contentType = '';
  let size: number | undefined;
  let key: Uint8Array | undefined;
  let digest: Uint8Array | undefined;
  let audioWaveform: number[] | undefined;
  let audioDurationSeconds: number | undefined;
  let attachmentFlags: number | undefined;
  while (!data.done()) {
    const tag = data.varint();
    if (tag === 0x09) remoteId = data.positiveFixed64();
    else if (tag === 0x12) contentType = utf8.decodeToString(data.bytes());
    else if (tag === 0x1a) key = data.bytes();
    else if (tag === 0x20) size = data.varint();
    else if (tag === 0x32) digest = data.bytes();
    else if (tag === 0x3a) name = utf8.decodeToString(data.bytes());
    else if (tag === 0x40) {
      attachmentFlags = data.varint();
      if (attachmentFlags > 0xffffffff) throw new Error('Invalid Signal attachment flags');
    }
    else if (tag === 0x70) cdn = data.varint();
    else if (tag === 0x7a) remoteId = utf8.decodeToString(data.bytes());
    else if (tag === 170 && portableAudio) {
      const waveform = data.bytes();
      if (waveform.length > 100) throw new Error('Oversized audio waveform');
      audioWaveform = Array.from(waveform);
    }
    else if (tag === 181 && portableAudio) {
      audioDurationSeconds = data.float32();
      if (!Number.isFinite(audioDurationSeconds) || audioDurationSeconds < 0) throw new Error('Invalid audio duration');
    }
    else data.skip(tag & 7);
  }
  if (!/^[A-Za-z0-9_-]{1,256}$/.test(remoteId) || remoteId === '0' || !key || key.length !== 64 ||
      !digest || digest.length !== 32 || (size !== undefined && size > 0xffffffff) || cdn > 0xffffffff) {
    throw new Error('Invalid Signal attachment pointer');
  }
  const base64 = new util.Base64Helper();
  const pointer: SignalAttachmentPointer = { remoteId, cdn, contentType: contentType || 'application/octet-stream',
    name: signalAttachmentName(name), size,
    key: base64.encodeToStringSync(key), digest: base64.encodeToStringSync(digest) };
  if (audioWaveform !== undefined) pointer.audioWaveform = audioWaveform;
  if (attachmentFlags !== undefined) pointer.flags = attachmentFlags;
  if (audioDurationSeconds !== undefined) pointer.audioDurationSeconds = audioDurationSeconds;
  return pointer;
}

function readDataMessage(data: ContentReader, expectedTimestamp: number, portableAudio: boolean): DecodedSignalContent {
  let body: Uint8Array | null = null;
  let profileKey: Uint8Array | undefined;
  let flags = 0;
  let timestamp: number = 0;
  let requiredVersion = 0;
  let hasOtherContent = false;
  const attachments: SignalAttachmentPointer[] = [];
  while (!data.done()) {
    const tag = data.varint();
    if (tag === 0x0a) body = data.bytes();
    else if (tag === 0x12) attachments.push(readAttachment(new ContentReader(data.bytes()), portableAudio));
    else if (tag === 0x20) flags = data.varint();
    else if (tag === 0x32) profileKey = data.bytes();
    else if (tag === 0x38) timestamp = data.varint();
    else if (tag === 0x60) requiredVersion = data.varint();
    else {
      // The original profile-key job may include the expiration timer version.
      if (tag !== 0xb8) hasOtherContent = true;
      data.skip(tag & 7);
    }
  }
  if (timestamp !== expectedTimestamp || timestamp <= 0) throw new Error('Invalid Signal data message timestamp');
  if (flags === PROFILE_KEY_UPDATE) {
    if (!profileKey || profileKey.length !== PROFILE_KEY_LENGTH) throw new Error('Invalid Signal profile key');
    if (body?.length || attachments.length || hasOtherContent || requiredVersion !== 0) {
      throw new Error('Invalid direct Signal profile key update');
    }
    return { kind: 'profile-key', text: '', action: PROFILE_KEY_UPDATE, timestamps: [], profileKey };
  }
  if (!body?.length && !attachments.length) throw new Error('Signal data message has no text or attachments');
  const decoded: DecodedSignalContent = {
    kind: 'text', text: body ? util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(body) : '',
    action: 0, timestamps: [] };
  if (profileKey?.length === PROFILE_KEY_LENGTH) decoded.profileKey = profileKey;
  if (attachments.length) decoded.attachments = attachments;
  return decoded;
}

function readReceipt(data: ContentReader): DecodedSignalContent {
  let type = 0;
  const timestamps: number[] = [];
  while (!data.done()) {
    const tag = data.varint();
    if (tag === 0x08) type = data.varint();
    else if (tag === 0x10) timestamps.push(data.varint());
    else if (tag === 0x12) {
      const packed = new ContentReader(data.bytes());
      while (!packed.done()) timestamps.push(packed.varint());
    } else data.skip(tag & 7);
  }
  if (type > 2 || !timestamps.length || timestamps.some((timestamp: number) => timestamp <= 0)) {
    throw new Error('Invalid Signal receipt');
  }
  return { kind: 'receipt', text: '', action: type, timestamps };
}

function readTyping(data: ContentReader, expectedTimestamp: number): DecodedSignalContent {
  let timestamp = 0;
  let action = 0;
  while (!data.done()) {
    const tag = data.varint();
    if (tag === 0x08) timestamp = data.varint();
    else if (tag === 0x10) action = data.varint();
    else if (tag === 0x1a) {
      if (data.bytes().length) throw new Error('Group typing messages are not supported');
    } else data.skip(tag & 7);
  }
  if (timestamp !== expectedTimestamp || action > 1) throw new Error('Invalid Signal typing event');
  return { kind: 'typing', text: '', action, timestamps: [] };
}

export function readContent(padded: Uint8Array, expectedTimestamp: number, portableAudio: boolean = false): DecodedSignalContent {
  let end = padded.length - 1;
  while (end > 0 && padded[end] === 0) end--;
  if (padded[end] !== 0x80) throw new Error('Invalid Signal message padding');
  const content = new ContentReader(padded.subarray(0, end));
  let decoded: DecodedSignalContent | null = null;
  while (!content.done()) {
    const tag = content.varint();
    if (tag === 0x0a || tag === 0x2a || tag === 0x32) {
      if (decoded) throw new Error('Multiple Signal content types in one envelope');
      const payload = new ContentReader(content.bytes());
      if (tag === 0x0a) decoded = readDataMessage(payload, expectedTimestamp, portableAudio);
      else if (tag === 0x2a) decoded = readReceipt(payload);
      else decoded = readTyping(payload, expectedTimestamp);
    } else content.skip(tag & 7);
  }
  if (!decoded) throw new Error('Unsupported Signal content type');
  return decoded;
}

export class IncomingMessages {
  private store: SignalSessionStore;
  private identity: LocalIdentity;
  private directory: string;
  private account: string;
  private namespace: IdentityNamespace;
  private portableAudio: boolean;
  private localDestination?: string;

  constructor(directory: string, account: string, namespace: IdentityNamespace, portableAudio: boolean = false,
    localServiceId?: string) {
    this.portableAudio = portableAudio;
    this.directory = directory;
    this.account = account.toLowerCase();
    this.namespace = namespace;
    this.localDestination = namespace === 'aci' ? this.account : localServiceId;
    this.identity = new LocalIdentity(namespace);
    this.store = new SignalSessionStore(directory, account, namespace);
  }

  async latest(): Promise<ReceivedText | null> {
    const state = await this.store.read();
    return state.messages[state.messages.length - 1] ?? null;
  }

  async accept(envelope: IncomingEnvelope, registrationId: number): Promise<ReceivedText | null> {
    const sender = sessionDestination(envelope.sourceUuid);
    return this.store.update(async (state: SignalSessionState) => {
      const delivered = state.messages.find((message: ReceivedText) => message.id === envelope.id);
      if (delivered) return delivered;
      if (state.events.some(event => event.id === envelope.id)) return null;
      if (envelope.type === 5) {
        // SERVER_DELIVERY_RECEIPT is a server envelope, not encrypted Content.
        // Android IncomingMessageObserver processes it before message decryption.
        if (envelope.destinationUuid !== this.localDestination || envelope.content !== '' ||
          !Number.isInteger(envelope.sourceDevice) || envelope.sourceDevice < 0 || envelope.sourceDevice > 127 ||
          !Number.isSafeInteger(envelope.timestamp) || envelope.timestamp <= 0) {
          throw new Error('Invalid Signal server delivery receipt');
        }
        state.events.push({ id: envelope.id, sender, timestamp: envelope.timestamp,
          kind: 'receipt', action: 0, timestamps: [envelope.timestamp] });
        return null;
      }
      if (this.namespace === 'aci') await migrateOutgoingSession(state, this.directory, this.account, sender);
      const index = state.sessions.findIndex((session: SignalPeerSession) =>
        session.sender === sender && session.device === envelope.sourceDevice);
      const prior = index >= 0 ? state.sessions[index] : null;
      const base64 = new util.Base64Helper();
      const input: IncomingSessionState = {
        destination: sender, deviceId: envelope.sourceDevice, type: envelope.type,
        localRegistrationId: registrationId,
        localDestination: this.localDestination, localDeviceId: 1,
        remoteIdentity: prior ? base64.decodeSync(prior.identity) : undefined,
        record: prior ? base64.decodeSync(prior.record) : undefined,
        usedEc: state.consumedEc, usedKyber: state.consumedKyber, usedLastResort: state.usedLastResort ?? []
      };
      let stage = 'decrypting the Signal message';
      try {
        const decrypted = await this.identity.decryptIncomingMessage(this.directory, input, base64.decodeSync(envelope.content));
        try {
          stage = 'decoding Signal content';
          const decoded = readContent(decrypted.plaintext, envelope.timestamp, this.portableAudio);
          const peer: SignalPeerSession = { sender, device: envelope.sourceDevice,
            identity: base64.encodeToStringSync(decrypted.remoteIdentity), record: base64.encodeToStringSync(decrypted.record) };
          if (index >= 0) state.sessions[index] = peer;
          else state.sessions.push(peer);
          if (decrypted.consumedEc !== UNUSED_PRE_KEY) state.consumedEc.push(decrypted.consumedEc);
          if (decrypted.consumedKyber !== UNUSED_PRE_KEY) state.consumedKyber.push(decrypted.consumedKyber);
          if (decrypted.consumedLastResort) {
            state.usedLastResort = state.usedLastResort ?? [];
            state.usedLastResort.push(decrypted.consumedLastResort);
          }
          if (decoded.profileKey) {
            const key = base64.encodeToStringSync(decoded.profileKey);
            const profile = state.profiles.find(entry => entry.sender === sender);
            if (!profile) state.profiles.push({ sender, key, timestamp: envelope.timestamp });
            else if (envelope.timestamp >= profile.timestamp) {
              profile.key = key;
              profile.timestamp = envelope.timestamp;
            }
          }
          if (decoded.kind !== 'text') {
            state.events.push({ id: envelope.id, sender, timestamp: envelope.timestamp,
              kind: decoded.kind, action: decoded.action, timestamps: decoded.timestamps });
            return null;
          }
          const received: ReceivedText = { id: envelope.id, sender, text: decoded.text, timestamp: envelope.timestamp,
            attachments: decoded.attachments };
          state.messages.push(received);
          return received;
        } finally {
          decrypted.record.fill(0);
          decrypted.plaintext.fill(0);
        }
      } catch (error) {
        throw new Error(`Error ${stage}. ${(error as Error).message}`);
      } finally { input.record?.fill(0); }
    });
  }
}
