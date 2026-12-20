import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import fs from '@ohos.file.fs';

const IV_BYTES = 16;
const MAC_BYTES = 32;
const KEY_BYTES = 64;
export const MAX_ATTACHMENT_CIPHERTEXT_BYTES = 100 * 1024 * 1024;
export const ATTACHMENT_CHUNK_BYTES = 1024 * 1024;
export const MAX_ATTACHMENT_TEXT_PREVIEW_BYTES = 64 * 1024;
export const MAX_ATTACHMENT_IMAGE_PREVIEW_BYTES = 12 * 1024 * 1024;

export interface SignalAttachmentPointer {
  flags?: number;
  audioWaveform?: number[];
  audioDurationSeconds?: number;
  remoteId: string;
  cdn: number;
  contentType: string;
  name: string;
  size?: number;
  key: string;
  digest: string;
}

export type SignalAttachmentPreviewKind = 'text' | 'image' | 'none';

export function signalAttachmentPreviewKind(pointer: SignalAttachmentPointer): SignalAttachmentPreviewKind {
  const type = pointer.contentType.toLowerCase().split(';')[0].trim();
  if (pointer.size !== undefined && (!Number.isSafeInteger(pointer.size) || pointer.size < 0)) return 'none';
  if (type === 'text/plain' && (pointer.size ?? 0) <= MAX_ATTACHMENT_TEXT_PREVIEW_BYTES) return 'text';
  if (['image/jpeg', 'image/png', 'image/gif', 'image/webp'].includes(type) &&
    (pointer.size ?? 0) <= MAX_ATTACHMENT_IMAGE_PREVIEW_BYTES) return 'image';
  return 'none';
}

export function signalAttachmentImageMatches(contentType: string, bytes: Uint8Array): boolean {
  const type = contentType.toLowerCase().split(';')[0].trim();
  if (type === 'image/jpeg') return bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff;
  if (type === 'image/png') return matches(bytes.subarray(0, 8), new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10]));
  if (type === 'image/gif') return bytes[0] === 71 && bytes[1] === 73 && bytes[2] === 70 && bytes[3] === 56 &&
    (bytes[4] === 55 || bytes[4] === 57) && bytes[5] === 97;
  if (type === 'image/webp') return bytes[0] === 82 && bytes[1] === 73 && bytes[2] === 70 && bytes[3] === 70 &&
    bytes[8] === 87 && bytes[9] === 69 && bytes[10] === 66 && bytes[11] === 80;
  return false;
}

export interface SealedSignalAttachment {
  key: string;
  digest: string;
}

export interface SignalAttachmentUploadSource {
  length: number;
  read: (offset: number, length: number) => ArrayBuffer;
}

export interface VerifiedSignalAttachment {
  size: number;
  readTo: (write: (plain: Uint8Array) => void) => Promise<void>;
}

export interface SignalAttachmentDraft {
  flags?: number;
  waveformPending?: boolean;
  audioWaveform?: number[];
  audioDurationSeconds?: number;
  destination: string;
  id: string;
  name: string;
  contentType: string;
  size: number;
  key: string;
  digest: string;
  uploadPath: string;
  remoteId: string;
  cdn: number;
}

export function signalAttachmentName(name: string): string {
  const safe = name.replace(/[\\/:*?"<>|\u0000-\u001f\u007f]/g, '_').trim().slice(0, 120);
  return safe && safe !== '.' && safe !== '..' ? safe : 'attachment';
}

function matches(left: Uint8Array, right: Uint8Array): boolean {
  if (left.length !== right.length) return false;
  let difference = 0;
  for (let index = 0; index < left.length; index++) difference |= left[index] ^ right[index];
  return difference === 0;
}

export function readAttachmentChunk(fd: number, buffer: ArrayBuffer): void {
  let count = fs.readSync(fd, buffer);
  while (count < buffer.byteLength) {
    if (count <= 0) throw new Error('Incomplete Signal attachment read');
    const remainder = new ArrayBuffer(buffer.byteLength - count);
    try {
      const read = fs.readSync(fd, remainder);
      if (read <= 0) throw new Error('Incomplete Signal attachment read');
      new Uint8Array(buffer).set(new Uint8Array(remainder, 0, read), count);
      count += read;
    } finally { new Uint8Array(remainder).fill(0); }
  }
}

export function writeAttachmentChunk(fd: number, data: Uint8Array): void {
  let offset = 0;
  while (offset < data.length) {
    const start = data.byteOffset + offset;
    const buffer = start === 0 && data.length === data.buffer.byteLength ? data.buffer :
      data.buffer.slice(start, data.byteOffset + data.length);
    const written = fs.writeSync(fd, buffer);
    if (written <= 0) throw new Error('Could not stage the complete encrypted file');
    offset += written;
  }
}

export async function sealSignalAttachment(source: number, target: number, size: number): Promise<SealedSignalAttachment> {
  // Match the pinned Android PaddingInputStream buckets before CBC padding.
  const paddedSize = Math.max(541, Math.floor(Math.pow(1.05, Math.ceil(Math.log(size) / Math.log(1.05)))));
  if (!Number.isSafeInteger(size) || size < 0 ||
      IV_BYTES + (Math.floor(paddedSize / 16) + 1) * 16 + MAC_BYTES > MAX_ATTACHMENT_CIPHERTEXT_BYTES) {
    throw new Error('Signal attachment exceeds upload limit');
  }
  const key = (await crypto.createRandom().generateRandom(KEY_BYTES)).data;
  try {
    const iv = (await crypto.createRandom().generateRandom(IV_BYTES)).data;
    const generator = crypto.createSymKeyGenerator('AES256');
    const encryptionKey = await generator.convertKey({ data: key.subarray(0, 32) });
    try {
      const authenticationKey = await generator.convertKey({ data: key.subarray(32) });
      try {
        const cipher = crypto.createCipher('AES256|CBC|PKCS7');
        const params: crypto.IvParamsSpec = { algName: 'IvParamsSpec', iv: { data: iv } };
        await cipher.init(crypto.CryptoMode.ENCRYPT_MODE, encryptionKey, params);
        const mac = crypto.createMac('SHA256');
        await mac.init(authenticationKey);
        const sha256 = crypto.createMd('SHA256');
        writeAttachmentChunk(target, iv);
        await mac.update({ data: iv });
        await sha256.update({ data: iv });
        for (let offset = 0; offset < paddedSize; offset += ATTACHMENT_CHUNK_BYTES) {
          const length = Math.min(paddedSize - offset, ATTACHMENT_CHUNK_BYTES);
          const dataLength = Math.min(length, Math.max(0, size - offset));
          const input = new ArrayBuffer(dataLength);
          const data = new Uint8Array(input);
          const padded = dataLength === length ? data : new Uint8Array(length);
          try {
            if (dataLength) readAttachmentChunk(source, input);
            if (padded !== data) padded.set(data);
            const final = offset + length === paddedSize;
            const encrypted = final ? await cipher.doFinal({ data: padded }) : await cipher.update({ data: padded });
            writeAttachmentChunk(target, encrypted.data);
            await mac.update(encrypted);
            await sha256.update(encrypted);
          } finally {
            padded.fill(0);
            if (padded !== data) data.fill(0);
          }
        }
        const tag = await mac.doFinal();
        writeAttachmentChunk(target, tag.data);
        await sha256.update(tag);
        const base64 = new util.Base64Helper();
        return { key: base64.encodeToStringSync(key), digest: base64.encodeToStringSync((await sha256.digest()).data) };
      } finally { authenticationKey.clearMem(); }
    } finally { encryptionKey.clearMem(); }
  } finally { key.fill(0); }
}

function readCiphertext(fd: number, length: number): Uint8Array {
  const buffer = new ArrayBuffer(length);
  readAttachmentChunk(fd, buffer);
  return new Uint8Array(buffer);
}

function seekAttachment(fd: number, offset: number): void {
  if (fs.lseek(fd, offset) !== offset) throw new Error('Could not seek the Signal attachment');
}

async function decryptAttachment(fd: number, macOffset: number, size: number, key: Uint8Array,
  write: (data: Uint8Array) => void): Promise<void> {
  seekAttachment(fd, 0);
  const iv = readCiphertext(fd, IV_BYTES);
  const encryptionKey = await crypto.createSymKeyGenerator('AES256').convertKey({ data: key.subarray(0, 32) });
  try {
    const cipher = crypto.createCipher('AES256|CBC|PKCS7');
    const params: crypto.IvParamsSpec = { algName: 'IvParamsSpec', iv: { data: iv } };
    await cipher.init(crypto.CryptoMode.DECRYPT_MODE, encryptionKey, params);
    let remaining = size;
    for (let offset = IV_BYTES; offset < macOffset; offset += ATTACHMENT_CHUNK_BYTES) {
      const length = Math.min(ATTACHMENT_CHUNK_BYTES, macOffset - offset);
      const ciphertext = readCiphertext(fd, length);
      const decrypted = offset + length === macOffset ? await cipher.doFinal({ data: ciphertext }) :
        await cipher.update({ data: ciphertext });
      const plain = decrypted?.data;
      if (!plain?.length) continue;
      try {
        const count = Math.min(remaining, plain.length);
        if (count > 0) write(plain.subarray(0, count));
        remaining -= count;
      } finally { plain.fill(0); }
    }
    if (remaining !== 0) throw new Error('Incomplete Signal attachment plaintext');
  } finally { encryptionKey.clearMem(); }
}

async function verifyAttachment(fd: number, pointer: SignalAttachmentPointer, key: Uint8Array): Promise<VerifiedSignalAttachment> {
  const length = fs.statSync(fd).size;
  const macOffset = length - MAC_BYTES;
  if (length > MAX_ATTACHMENT_CIPHERTEXT_BYTES || macOffset <= IV_BYTES || (macOffset - IV_BYTES) % IV_BYTES !== 0) {
    throw new Error('Invalid Signal attachment length');
  }
  seekAttachment(fd, 0);
  const sha256 = crypto.createMd('SHA256');
  const authenticationKey = await crypto.createSymKeyGenerator('AES256').convertKey({ data: key.subarray(32) });
  try {
    const mac = crypto.createMac('SHA256');
    await mac.init(authenticationKey);
    for (let offset = 0; offset < macOffset; offset += ATTACHMENT_CHUNK_BYTES) {
      const data = readCiphertext(fd, Math.min(ATTACHMENT_CHUNK_BYTES, macOffset - offset));
      await sha256.update({ data });
      await mac.update({ data });
    }
    const tag = readCiphertext(fd, MAC_BYTES);
    await sha256.update({ data: tag });
    const digest = new util.Base64Helper().decodeSync(pointer.digest);
    if (!matches((await sha256.digest()).data, digest)) throw new Error('Signal attachment digest mismatch');
    if (!matches((await mac.doFinal()).data, tag)) throw new Error('Signal attachment authentication failed');
  } finally { authenticationKey.clearMem(); }

  // CBC's last plaintext block can be verified with the preceding ciphertext as its IV.
  // Check the declared length before opening the system export destination.
  seekAttachment(fd, macOffset - IV_BYTES * 2);
  const iv = readCiphertext(fd, IV_BYTES);
  const last = readCiphertext(fd, IV_BYTES);
  const encryptionKey = await crypto.createSymKeyGenerator('AES256').convertKey({ data: key.subarray(0, 32) });
  let available: number;
  try {
    const cipher = crypto.createCipher('AES256|CBC|PKCS7');
    const params: crypto.IvParamsSpec = { algName: 'IvParamsSpec', iv: { data: iv } };
    await cipher.init(crypto.CryptoMode.DECRYPT_MODE, encryptionKey, params);
    const tail = (await cipher.doFinal({ data: last }))?.data;
    available = macOffset - IV_BYTES * 2 + (tail?.length ?? 0);
    tail?.fill(0);
  } finally { encryptionKey.clearMem(); }
  const size = pointer.size ?? available;
  if (!Number.isSafeInteger(size) || size < 0 || size > available) throw new Error('Invalid Signal attachment size');
  return { size, readTo: (write: (data: Uint8Array) => void) => decryptAttachment(fd, macOffset, size, key, write) };
}

export async function withSignalAttachment(directory: string, account: string, pointer: SignalAttachmentPointer,
  download: (write: (chunk: ArrayBuffer) => void) => Promise<void>,
  use: (attachment: VerifiedSignalAttachment) => Promise<void>): Promise<void> {
  if (!/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(account) || !/^[A-Za-z0-9+/]{43}=$/.test(pointer.digest)) {
    throw new Error('Invalid Signal attachment cache identity');
  }
  const digest = pointer.digest.slice(0, -1).replace(/\+/g, '-').replace(/\//g, '_');
  const target = directory + '/signal.attachment.' + account.toLowerCase() + '.' + digest + '.enc';
  const key = new util.Base64Helper().decodeSync(pointer.key);
  let file: fs.File | undefined;
  try {
    if (key.length !== KEY_BYTES) throw new Error('Invalid Signal attachment key');
    let verified: VerifiedSignalAttachment | undefined;
    if (fs.accessSync(target)) {
      try {
        file = fs.openSync(target, fs.OpenMode.READ_ONLY);
        verified = await verifyAttachment(file.fd, pointer, key);
      } catch (error) {
        if (file) fs.closeSync(file);
        file = undefined;
        if (fs.accessSync(target)) fs.unlinkSync(target);
      }
    }
    if (verified) {
      await use(verified);
      return;
    }

    const suffix = new util.Base64Helper().encodeToStringSync((await crypto.createRandom().generateRandom(12)).data)
      .replace(/\+/g, '-').replace(/\//g, '_');
    const temporary = target + '.' + suffix + '.tmp';
    try {
      const writing = fs.openSync(temporary, fs.OpenMode.WRITE_ONLY | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try {
        let received = 0;
        await download((chunk: ArrayBuffer) => {
          received += chunk.byteLength;
          if (received > MAX_ATTACHMENT_CIPHERTEXT_BYTES) throw new Error('Signal attachment exceeds download limit');
          writeAttachmentChunk(writing.fd, new Uint8Array(chunk));
        });
        fs.fsyncSync(writing.fd);
      } finally { fs.closeSync(writing); }
      file = fs.openSync(temporary, fs.OpenMode.READ_ONLY);
      const validated = await verifyAttachment(file.fd, pointer, key);
      fs.renameSync(temporary, target);
      await use(validated);
    } finally {
      if (fs.accessSync(temporary)) fs.unlinkSync(temporary);
    }
  } finally {
    key.fill(0);
    if (file) fs.closeSync(file);
  }
}
