// Signal v8.30.0 Backup.proto FilePointer / LocatorInfo transit attachments.
// This is the attachment converter, not the encrypted backup container format.
import util from '@ohos.util';
import { SignalAttachmentPointer } from './SignalAttachment';

class BackupReader {
  position: number = 0;
  private bytes: Uint8Array;
  constructor(bytes: Uint8Array) { this.bytes = bytes; }
  done(): boolean { return this.position === this.bytes.length; }
  varint(): number {
    let value = 0;
    let factor = 1;
    for (let i = 0; i < 10; i++) {
      if (this.position >= this.bytes.length) throw new Error('Truncated attachment backup');
      const byte = this.bytes[this.position++];
      value += (byte % 128) * factor;
      if (!Number.isSafeInteger(value)) throw new Error('Attachment backup integer exceeds precision');
      if (byte < 128) return value;
      factor *= 128;
    }
    throw new Error('Invalid attachment backup varint');
  }
  take(length: number): Uint8Array {
    if (length < 0 || length > this.bytes.length - this.position) throw new Error('Truncated attachment backup field');
    const result = this.bytes.slice(this.position, this.position + length);
    this.position += length;
    return result;
  }
  data(): Uint8Array { return this.take(this.varint()); }
  skip(wire: number): void {
    if (wire === 0) this.varint();
    else if (wire === 1) this.take(8);
    else if (wire === 2) this.data();
    else if (wire === 5) this.take(4);
    else throw new Error('Unsupported attachment backup wire type');
  }
}

function varint(output: number[], value: number): void {
  if (!Number.isSafeInteger(value) || value < 0) throw new Error('Invalid attachment backup integer');
  while (value >= 128) { output.push(value % 128 + 128); value = Math.floor(value / 128); }
  output.push(value);
}

function dataField(output: number[], field: number, bytes: Uint8Array): void {
  varint(output, field * 8 + 2); varint(output, bytes.length);
  for (const byte of bytes) output.push(byte);
}

function textBytes(value: string): Uint8Array {
  return value.length ? new util.TextEncoder().encodeInto(value) : new Uint8Array();
}

function textValue(bytes: Uint8Array): string {
  return util.TextDecoder.create('utf-8', {fatal: true}).decodeToString(bytes);
}

export function exportAttachmentPointer(pointer: SignalAttachmentPointer, portableWaveforms: boolean = false): Uint8Array {
  const base64 = new util.Base64Helper();
  const key = base64.decodeSync(pointer.key);
  const digest = base64.decodeSync(pointer.digest);
  try {
    if (key.length !== 64 || digest.length !== 32 || !pointer.remoteId ||
        !Number.isInteger(pointer.cdn) || pointer.cdn < 0 || pointer.cdn > 0xffffffff) throw new Error('Invalid backup transit locator');
    const locator: number[] = [];
    dataField(locator, 1, key);
    if (pointer.size !== undefined) {
      if (pointer.size > 0xffffffff) throw new Error('Backup attachment size exceeds uint32');
      varint(locator, 24); varint(locator, pointer.size);
    }
    dataField(locator, 4, textBytes(pointer.remoteId));
    varint(locator, 40); varint(locator, pointer.cdn);
    dataField(locator, 11, digest);
    const output: number[] = [];
    dataField(output, 4, textBytes(pointer.contentType));
    if (pointer.name.length) dataField(output, 7, textBytes(pointer.name));
    dataField(output, 13, Uint8Array.from(locator));
    if (portableWaveforms && pointer.audioWaveform !== undefined) {
      if (pointer.audioWaveform.length > 100 || !pointer.audioWaveform.every((v: number) => Number.isInteger(v) && v >= 0 && v <= 255)) {
        throw new Error('Invalid backup audio waveform');
      }
      dataField(output, 14, Uint8Array.from(pointer.audioWaveform));
    }
    if (portableWaveforms && pointer.audioDurationSeconds !== undefined) {
      if (!Number.isFinite(pointer.audioDurationSeconds) || pointer.audioDurationSeconds < 0) throw new Error('Invalid backup audio duration');
      const bytes = new ArrayBuffer(4);
      new DataView(bytes).setFloat32(0, pointer.audioDurationSeconds, true);
      if (!Number.isFinite(new DataView(bytes).getFloat32(0, true))) throw new Error('Backup audio duration exceeds float range');
      varint(output, 125);
      for (const byte of new Uint8Array(bytes)) output.push(byte);
    }
    return Uint8Array.from(output);
  } finally { key.fill(0); digest.fill(0); }
}

export function restoreAttachmentPointer(bytes: Uint8Array, portableWaveforms: boolean = false): SignalAttachmentPointer {
  const reader = new BackupReader(bytes);
  const pointer: SignalAttachmentPointer = {remoteId: '', cdn: 0, contentType: '', name: '', key: '', digest: ''};
  let locator: Uint8Array | null = null;
  while (!reader.done()) {
    const tag = reader.varint();
    if (tag < 8) throw new Error('Invalid attachment backup field');
    if (tag === 34) pointer.contentType = textValue(reader.data());
    else if (tag === 58) pointer.name = textValue(reader.data());
    else if (tag === 106) locator = reader.data();
    else if (tag === 114 && portableWaveforms) {
      const bars = reader.data();
      if (bars.length > 100) throw new Error('Oversized backup audio waveform');
      pointer.audioWaveform = Array.from(bars);
    } else if (tag === 125 && portableWaveforms) {
      const value = reader.take(4);
      pointer.audioDurationSeconds = new DataView(value.buffer, value.byteOffset, 4).getFloat32(0, true);
    } else reader.skip(tag % 8);
  }
  if (locator === null) throw new Error('Attachment backup has no locator');
  const base64 = new util.Base64Helper();
  const info = new BackupReader(locator);
  let keyLength = 0;
  let digestLength = 0;
  let hasCdn = false;
  while (!info.done()) {
    const tag = info.varint();
    if (tag < 8) throw new Error('Invalid backup locator field');
    if (tag === 10 || tag === 90) {
      const value = info.data();
      try {
        if (tag === 10) { keyLength = value.length; pointer.key = base64.encodeToStringSync(value); }
        else { digestLength = value.length; pointer.digest = base64.encodeToStringSync(value); }
      } finally { value.fill(0); }
    } else if (tag === 24) pointer.size = info.varint();
    else if (tag === 34) pointer.remoteId = textValue(info.data());
    else if (tag === 40) { pointer.cdn = info.varint(); hasCdn = true; }
    else if (tag === 82) throw new Error('Archive-tier backup locator requires archive restore');
    else info.skip(tag % 8);
  }
  locator.fill(0);
  if (keyLength !== 64 || digestLength !== 32 || !pointer.remoteId || !hasCdn || pointer.cdn > 0xffffffff ||
      (pointer.size !== undefined && pointer.size > 0xffffffff)) throw new Error('Invalid backup transit locator');
  return pointer;
}

export interface TransitMessageAttachment {
  pointer: SignalAttachmentPointer;
  clientUuid?: number[];
}

// Backup.MessageAttachment.flag is an enum, whereas the service pointer's
// flags are bits (GIF is 8 there, but 3 in the backup). Android prioritizes
// voice, then GIF, then borderless when multiple legacy flags are present.
export function exportTransitMessageAttachment(attachment: TransitMessageAttachment,
  portableWaveforms: boolean = false): Uint8Array {
  const flags = attachment.pointer.flags ?? 0;
  if (!Number.isSafeInteger(flags) || flags < 0 || flags > 0xffffffff) throw new Error('Invalid attachment flags');
  const flag = (flags & 1) !== 0 ? 1 : (flags & 8) !== 0 ? 3 : (flags & 2) !== 0 ? 2 : 0;
  const output: number[] = [];
  dataField(output, 1, exportAttachmentPointer(attachment.pointer, portableWaveforms));
  if (flag !== 0) { varint(output, 16); varint(output, flag); }
  // This converter retains encryptedDigest; Android only sets wasDownloaded
  // when a verified plaintextHash is available. A ciphertext cache is not it.
  if (attachment.clientUuid !== undefined) {
    if (attachment.clientUuid.length !== 16 || !attachment.clientUuid.every((byte: number) =>
      Number.isInteger(byte) && byte >= 0 && byte <= 255)) throw new Error('Invalid backup attachment client UUID');
    dataField(output, 4, Uint8Array.from(attachment.clientUuid));
  }
  return Uint8Array.from(output);
}

export function restoreTransitMessageAttachment(bytes: Uint8Array,
  portableWaveforms: boolean = false): TransitMessageAttachment {
  const reader = new BackupReader(bytes);
  let pointer: SignalAttachmentPointer | null = null;
  let flag = 0;
  let downloaded = false;
  let clientUuid: number[] | undefined = undefined;
  while (!reader.done()) {
    const tag = reader.varint();
    if (tag < 8) throw new Error('Invalid backup message attachment field');
    if (tag === 10) pointer = restoreAttachmentPointer(reader.data(), portableWaveforms);
    else if (tag === 16) flag = reader.varint();
    else if (tag === 24) downloaded = reader.varint() !== 0;
    else if (tag === 34) {
      const uuid = reader.data();
      if (uuid.length !== 16) throw new Error('Invalid backup attachment client UUID');
      clientUuid = Array.from(uuid);
    } else reader.skip(tag % 8);
  }
  if (!pointer) throw new Error('Backup message attachment has no pointer');
  if (flag > 3) throw new Error('Unsupported backup attachment flag');
  if (downloaded) throw new Error('Downloaded backup attachment requires verified plaintext-hash restore');
  pointer.flags = flag === 3 ? 8 : flag;
  return { pointer, clientUuid };
}
