import http from '@ohos.net.http';
import util from '@ohos.util';
import fs from '@ohos.file.fs';
import connection from '@ohos.net.connection';
import { VoiceEnvelope, VoiceJournal, VoiceMessage, VoiceTransport } from '../core/VoiceOutbox';
import { VoiceDraftStore, VoicePreview } from './VoiceDraftStore';
import { DeviceIdentityVault } from './IdentityVault';

// A controlled HTTPS object receiver must deduplicate PUT by clientId and
// acknowledge both ID and ciphertext digest. Attachment keys stay on device.
export const VOICE_GATEWAY_ORIGIN: string = '';

interface VoiceReceipt {
  clientId: string;
  digest: string;
}

export async function uploadVoice(origin: string, note: VoiceEnvelope, bytes: ArrayBuffer): Promise<void> {
  if (!/^https:\/\/[^\s/?#@]+$/.test(origin)) throw new Error('Invalid voice gateway origin');
  const request = http.createHttp();
  try {
    const headers: Record<string, string> = {
      'Content-Type': 'application/octet-stream', 'Idempotency-Key': note.clientId,
      'X-Attachment-Digest': note.digest, 'X-Voice-Duration-Ms': note.durationMs.toString(),
      'X-Voice-Waveform': JSON.stringify(note.waveform)
    };
    const response = await request.request(origin + '/voice/' + encodeURIComponent(note.conversation) +
      '/' + encodeURIComponent(note.clientId), {
      method: http.RequestMethod.PUT, header: headers, extraData: bytes, usingCache: false,
      expectDataType: http.HttpDataType.STRING, connectTimeout: 10000, readTimeout: 30000
    });
    if (response.responseCode < 200 || response.responseCode >= 300 || typeof response.result !== 'string') {
      throw new Error('Voice delivery failed. Retry when connected.');
    }
    const receipt = JSON.parse(response.result) as VoiceReceipt;
    if (receipt.clientId !== note.clientId || receipt.digest !== note.digest) throw new Error('Invalid voice receipt');
  } finally { request.destroy(); }
}

export async function voiceScope(contact: string): Promise<string> {
  const owner = (await new DeviceIdentityVault().read()).owner;
  return owner ? owner + '~' + contact : contact;
}

function publish(path: string, content: string): void {
  const temp = path + '.tmp';
  const file = fs.openSync(temp, fs.OpenMode.WRITE_ONLY | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
  try {
    const bytes = new util.TextEncoder().encodeInto(content);
    if (fs.writeSync(file.fd, bytes.buffer) !== bytes.byteLength) throw new Error('Incomplete voice metadata');
    fs.fsyncSync(file.fd);
  } finally { fs.closeSync(file); }
  fs.renameSync(temp, path);
}

// Metadata never contains the attachment key. The original encrypted recording
// is shared with the local receiver and its pointer stays in the device vault.
export class VoiceHistory implements VoiceJournal, VoiceTransport {
  private directory: string;
  private scope: string;
  private index: string;
  constructor(directory: string, scope: string) {
    this.directory = directory;
    this.scope = scope;
    this.index = directory + '/voice-history-' + encodeURIComponent(scope) + '.json';
  }

  read(): VoiceMessage[] {
    if (!fs.accessSync(this.index)) return [];
    const rows = JSON.parse(fs.readTextSync(this.index)) as VoiceMessage[];
    for (const row of rows) {
      if (row.envelope.conversation !== this.scope || !/^[a-f0-9-]{36}$/.test(row.envelope.clientId)) {
        throw new Error('Invalid voice history');
      }
    }
    return rows;
  }

  write(rows: VoiceMessage[]): void {
    publish(this.index, JSON.stringify(rows));
  }

  async preview(note: VoiceEnvelope): Promise<VoicePreview> {
    const vault = new VoiceDraftStore(this.directory, this.scope);
    const value = await vault.archived(note.clientId);
    if (!value || value.namespace !== note.clientId || note.conversation !== this.scope ||
      value.attachment.digest !== note.digest || vault.path(value) !== note.path) {
      throw new Error('Voice attachment unavailable');
    }
    return value;
  }

  async deliver(note: VoiceEnvelope): Promise<string> {
    const receipt = this.directory + '/voice-received-' + note.clientId;
    const data = JSON.stringify(note);
    if (fs.accessSync(receipt)) {
      if (fs.readTextSync(receipt) !== data) throw new Error('Conflicting voice receipt');
      return note.clientId;
    }
    if (!await connection.hasDefaultNet()) throw new Error('Offline. Reconnect and retry this voice note.');
    const value = await this.preview(note);
    const file = await new VoiceDraftStore(this.directory, this.scope).open(value);
    fs.closeSync(file);
    if (VOICE_GATEWAY_ORIGIN) {
      const encrypted = fs.openSync(note.path, fs.OpenMode.READ_ONLY);
      try {
        const size = fs.statSync(encrypted.fd).size;
        if (size < 1 || size > 100 * 1024 * 1024) throw new Error('Unsupported voice attachment size');
        const bytes = new ArrayBuffer(size);
        const output = new Uint8Array(bytes);
        let offset = 0;
        while (offset < size) {
          const part = new ArrayBuffer(Math.min(size - offset, 1024 * 1024));
          const count = fs.readSync(encrypted.fd, part);
          if (count <= 0) throw new Error('Incomplete voice attachment');
          output.set(new Uint8Array(part, 0, count), offset);
          offset += count;
        }
        await uploadVoice(VOICE_GATEWAY_ORIGIN, note, bytes);
      } finally { fs.closeSync(encrypted); }
    }
    publish(receipt, data);
    return note.clientId;
  }
}
