import fs from '@ohos.file.fs';
import crypto from '@ohos.security.cryptoFramework';
import asset from '@ohos.security.asset';
import util from '@ohos.util';
import { BusinessError } from '@ohos.base';

const IV_LENGTH = 12;
const TAG_LENGTH = 16;
export type PreKeyStoragePurpose = 'kyber-pre-key' | 'one-time-ec-pre-keys' | 'one-time-kyber-pre-keys' |
  'refill-ec-pre-keys' | 'refill-kyber-pre-keys' | 'outgoing-session' | 'incoming-messages' | 'sender-certificates';

export class EncryptedPreKey {
  private path: string;
  private alias: Uint8Array;
  private maxBytes: number;
  private replaceable: boolean;

  constructor(directory: string, namespace: string, purpose: PreKeyStoragePurpose = 'kyber-pre-key') {
    if (!directory) throw new Error('Signal storage directory is missing');
    const name = 'signal.' + purpose + '.' + namespace + '.v1';
    this.path = directory + '/' + name + '.enc';
    this.alias = new util.TextEncoder().encodeInto(name);
    const session = purpose === 'outgoing-session' || purpose === 'incoming-messages';
    this.replaceable = session || purpose === 'refill-ec-pre-keys' || purpose === 'refill-kyber-pre-keys' ||
      purpose === 'sender-certificates';
    // Two accepted 4096-byte certificates expand to >10 KiB in JSON/base64.
    // Keep their record budget distinct from a single small pre-key record.
    this.maxBytes = purpose === 'sender-certificates' ? 16384 :
      purpose === 'one-time-kyber-pre-keys' || purpose === 'refill-kyber-pre-keys' ||
      session ? 1024 * 1024 : 8192;
  }

  private attributes(): asset.AssetMap {
    const result: asset.AssetMap = new Map();
    result.set(asset.Tag.ALIAS, this.alias);
    return result;
  }

  private async wrappingKey(create: boolean): Promise<crypto.SymKey> {
    const query = this.attributes();
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    let rows: asset.AssetMap[] = [];
    try { rows = await asset.query(query); }
    catch (error) {
      if ((error as BusinessError).code !== 24000002) throw error as Error;
    }
    if (rows.length > 1) throw new Error('Invalid Signal wrapping key store');
    if (rows.length === 0 && !create) throw new Error('Signal wrapping key is missing');
    const bytes: Uint8Array = rows.length === 1 ? rows[0].get(asset.Tag.SECRET) as Uint8Array :
      (await crypto.createRandom().generateRandom(32)).data;
    if (!bytes) throw new Error('Signal wrapping key is missing');
    try {
      if (bytes.length !== 32) throw new Error('Invalid Signal wrapping key');
      if (rows.length === 0) {
        const attributes = this.attributes();
        attributes.set(asset.Tag.SECRET, bytes);
        attributes.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
        await asset.add(attributes);
      }
      return await crypto.createSymKeyGenerator('AES256').convertKey({ data: bytes });
    } finally { bytes.fill(0); }
  }

  // As in the shared clients' credential storage, bind the record to its storage alias.
  private params(iv: Uint8Array, tag: Uint8Array): crypto.GcmParamsSpec {
    return { algName: 'GcmParamsSpec', iv: { data: iv }, aad: { data: this.alias }, authTag: { data: tag } };
  }

  async read(): Promise<Uint8Array | null> {
    if (!fs.accessSync(this.path)) return null;
    const file = fs.openSync(this.path, fs.OpenMode.READ_ONLY);
    let bytes: Uint8Array;
    try {
      const size = fs.statSync(file.fd).size;
      if (size <= IV_LENGTH + TAG_LENGTH || size > IV_LENGTH + TAG_LENGTH + this.maxBytes) {
        throw new Error('Invalid encrypted Signal pre-key length');
      }
      bytes = new Uint8Array(size);
      if (fs.readSync(file.fd, bytes.buffer) !== size) throw new Error('Incomplete Signal pre-key');
    } finally { fs.closeSync(file); }
    const cipher = crypto.createCipher('AES256|GCM');
    const key = await this.wrappingKey(false);
    try {
      await cipher.init(crypto.CryptoMode.DECRYPT_MODE, key,
        this.params(bytes.slice(0, IV_LENGTH), bytes.slice(-TAG_LENGTH)));
      return (await cipher.doFinal({ data: bytes.slice(IV_LENGTH, -TAG_LENGTH) })).data;
    } finally { key.clearMem(); }
  }

  async write(record: Uint8Array, replace: boolean = false): Promise<void> {
    if (record.length === 0 || record.length > this.maxBytes) throw new Error('Invalid Signal pre-key length');
    const exists = fs.accessSync(this.path);
    if (replace && (!this.replaceable || !exists)) throw new Error('Signal session record is missing');
    if (exists && !replace) throw new Error('Signal pre-key already exists');
    const iv = (await crypto.createRandom().generateRandom(IV_LENGTH)).data;
    const cipher = crypto.createCipher('AES256|GCM');
    const key = await this.wrappingKey(!replace);
    try {
      await cipher.init(crypto.CryptoMode.ENCRYPT_MODE, key, this.params(iv, new Uint8Array(TAG_LENGTH)));
      const encrypted = (await cipher.doFinal({ data: record })).data;
      if (encrypted.length !== record.length + TAG_LENGTH) throw new Error('Invalid Signal encrypted pre-key');
      const bytes = new Uint8Array(IV_LENGTH + encrypted.length);
      bytes.set(iv);
      bytes.set(encrypted, IV_LENGTH);
      const temporary = this.path + '.tmp';
      const file = fs.openSync(temporary, fs.OpenMode.WRITE_ONLY | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try {
        let offset = 0;
        while (offset < bytes.length) {
          const count = fs.writeSync(file.fd, bytes.slice(offset).buffer);
          if (count <= 0) throw new Error('Incomplete Signal pre-key write');
          offset += count;
        }
        fs.fsyncSync(file.fd);
      } finally { fs.closeSync(file); }
      fs.renameSync(temporary, this.path);
    } finally { key.clearMem(); }
  }
}
