import native, { PreKeyInfo, SignedPreKeyInfo } from 'libsignalprobe.so';
import util from '@ohos.util';
import { EncryptedPreKey } from './EncryptedPreKey';

const BATCH_SIZE = 100;
const PRE_KEY_ID_LIMIT = 0xffffff;
const MINIMUM_SERVER_KEYS = 10;
const MAX_REFILL_BATCHES = 8;
const REFILL_FORMAT = 2;
const REFILL_HEADER_BYTES = 14;
const REFILL_ARCHIVE_AGE_MS = 90 * 24 * 60 * 60 * 1000;

export interface PublicOneTimeKey {
  id: number;
  publicKey: string;
  signature: string;
}

export interface PublicOneTimeBatch {
  ec: PublicOneTimeKey[];
  kyber: PublicOneTimeKey[];
}

export interface PendingOneTimeRefill {
  index: number;
  keys: PublicOneTimeKey[];
}

interface RefillHeader {
  payloadOffset: number;
  statusOffset: number;
  pending: boolean;
  generation: number;
  createdAt: number;
}

export class OneTimePreKeys {
  private ec: EncryptedPreKey;
  private kyber: EncryptedPreKey;
  private directory: string;
  private namespace: string;

  constructor(directory: string, namespace: string) {
    this.directory = directory;
    this.namespace = namespace;
    this.ec = new EncryptedPreKey(directory, namespace, 'one-time-ec-pre-keys');
    this.kyber = new EncryptedPreKey(directory, namespace, 'one-time-kyber-pre-keys');
  }

  async read(identity: Uint8Array): Promise<PublicOneTimeBatch | null> {
    const ec = await this.readBatch(identity, false);
    const kyber = await this.readBatch(identity, true);
    return ec && kyber ? { ec, kyber } : null;
  }

  async privateBatch(pq: boolean): Promise<Uint8Array | null> {
    const initial = await (pq ? this.kyber : this.ec).read();
    if (!initial) return null;
    const records: Uint8Array[] = [];
    try {
      records.push(initial);
      for (let index = 0; index < MAX_REFILL_BATCHES; index++) {
        const record = await this.refillStorage(pq, index).read();
        if (!record) break;
        try {
          const header = this.refillHeader(record, index);
          records.push(record.subarray(header.payloadOffset));
        } catch (error) {
          record.fill(0);
          throw error as Error;
        }
      }
      const combined = new Uint8Array(records.reduce((sum, record) => sum + record.length, 0));
      let offset = 0;
      for (const record of records) {
        combined.set(record, offset);
        offset += record.length;
      }
      return combined;
    } finally {
      for (const record of records) record.fill(0);
    }
  }

  private refillStorage(pq: boolean, index: number): EncryptedPreKey {
    return new EncryptedPreKey(this.directory, this.namespace + '.' + index,
      pq ? 'refill-kyber-pre-keys' : 'refill-ec-pre-keys');
  }

  private refillHeader(record: Uint8Array, index: number): RefillHeader {
    if (record.length >= 4 && (record[0] === 0 || record[0] === 1)) {
      return { payloadOffset: 1, statusOffset: 0, pending: record[0] === 0, generation: index + 1, createdAt: 0 };
    }
    if (record.length >= REFILL_HEADER_BYTES + 3 && record[0] === REFILL_FORMAT &&
        (record[1] === 0 || record[1] === 1)) {
      const view = new DataView(record.buffer, record.byteOffset, record.length);
      const generation = view.getUint32(2);
      const createdAt = view.getFloat64(6);
      if (generation > 0 && Number.isSafeInteger(createdAt) && createdAt > 0) {
        return { payloadOffset: REFILL_HEADER_BYTES, statusOffset: 1, pending: record[1] === 0, generation, createdAt };
      }
    }
    throw new Error('Invalid Signal pre-key refill record');
  }

  async stageRefill(identity: Uint8Array, pq: boolean, available: number, lastResortId: number, now = Date.now()):
    Promise<PendingOneTimeRefill | null> {
    const initial = await this.readBatch(identity, pq);
    if (!initial) throw new Error('Prepare initial Signal one-time pre-keys before refilling');
    let lastId = initial[initial.length - 1].id;
    let lastGeneration = 0;
    let previousGeneration = 0;
    let freeIndex = -1;
    let expiredIndex = -1;
    let oldestGeneration = Number.MAX_SAFE_INTEGER;
    const used = new Set<number>(initial.map((key: PublicOneTimeKey): number => key.id));
    for (let index = 0; index < MAX_REFILL_BATCHES; index++) {
      const storage = this.refillStorage(pq, index);
      const record = await storage.read();
      if (!record) {
        if (freeIndex < 0) freeIndex = index;
        continue;
      }
      try {
        const header = this.refillHeader(record, index);
        const keys = await this.publicKeys(identity, record.subarray(header.payloadOffset), pq);
        if (header.pending) return { index, keys };
        if (header.generation > lastGeneration) {
          previousGeneration = lastGeneration;
          lastGeneration = header.generation;
          lastId = keys[keys.length - 1].id;
        } else if (header.generation > previousGeneration) {
          previousGeneration = header.generation;
        }
        if (header.createdAt > 0 && now - header.createdAt > REFILL_ARCHIVE_AGE_MS &&
            header.generation < oldestGeneration) {
          expiredIndex = index;
          oldestGeneration = header.generation;
        }
        for (const key of keys) used.add(key.id);
      } finally { record.fill(0); }
    }
    if (available >= MINIMUM_SERVER_KEYS) return null;
    if (!Number.isSafeInteger(now) || now <= 0) throw new Error('Signal refill requires a valid device time');
    // Reuse only at capacity. Other batches, including the two newest, remain available for delayed ciphertext.
    const index = freeIndex >= 0 ? freeIndex : expiredIndex;
    if (index < 0 || (freeIndex < 0 && oldestGeneration >= previousGeneration) || lastGeneration >= 0xffffffff) {
      throw new Error('Signal pre-key retention requires maintenance');
    }
    let firstId = (lastId + 1) % PRE_KEY_ID_LIMIT;
    for (let offset = 0; offset < BATCH_SIZE; offset++) {
      if (pq && (firstId + offset) % PRE_KEY_ID_LIMIT === lastResortId) {
        firstId = (lastResortId + 1) % PRE_KEY_ID_LIMIT;
        break;
      }
    }
    for (let offset = 0; offset < BATCH_SIZE; offset++) {
      if (used.has((firstId + offset) % PRE_KEY_ID_LIMIT)) throw new Error('Signal pre-key ID space overlapped');
    }
    const keys = await this.createBatch(identity, pq, firstId, this.refillStorage(pq, index),
      lastGeneration + 1, now, freeIndex < 0);
    return { index, keys };
  }

  async acknowledgeRefill(pq: boolean, index: number): Promise<void> {
    const storage = this.refillStorage(pq, index);
    const record = await storage.read();
    if (!record) throw new Error('Signal pre-key refill is missing');
    try {
      const header = this.refillHeader(record, index);
      if (header.pending) {
        record[header.statusOffset] = 1;
        await storage.write(record, true);
      }
    } finally { record.fill(0); }
  }

  async initialize(identity: Uint8Array, ecStart: number, lastResortId: number): Promise<PublicOneTimeBatch> {
    const ec = await this.readBatch(identity, false) ?? await this.createBatch(identity, false, ecStart, this.ec);
    const kyber = await this.readBatch(identity, true) ??
      await this.createBatch(identity, true, (lastResortId + 1) % PRE_KEY_ID_LIMIT, this.kyber);
    return { ec, kyber };
  }

  private async readBatch(identity: Uint8Array, pq: boolean): Promise<PublicOneTimeKey[] | null> {
    const bytes = await (pq ? this.kyber : this.ec).read();
    if (!bytes) return null;
    try { return await this.publicKeys(identity, bytes, pq); }
    finally { bytes.fill(0); }
  }

  private async publicKeys(identity: Uint8Array, bytes: Uint8Array, pq: boolean): Promise<PublicOneTimeKey[]> {
    const base64 = new util.Base64Helper();
    const keys: PublicOneTimeKey[] = [];
    let startId = 0;
    let offset = 0;
    while (offset < bytes.length && keys.length < BATCH_SIZE) {
      if (offset + 2 > bytes.length) throw new Error('Incomplete Signal pre-key length');
      const length = (bytes[offset] << 8) | bytes[offset + 1];
      offset += 2;
      if (!length || offset + length > bytes.length) throw new Error('Incomplete Signal pre-key record');
      const record = bytes.subarray(offset, offset + length);
      const info: PreKeyInfo = pq ? native.kyberPreKeyInfo(identity, record) : native.oneTimePreKeyInfo(record);
      if (keys.length === 0) startId = info.id;
      if (info.id !== (startId + keys.length) % PRE_KEY_ID_LIMIT) throw new Error('Invalid Signal pre-key sequence');
      const signature = pq ? base64.encodeToStringSync((info as SignedPreKeyInfo).signature) : '';
      keys.push({ id: info.id, publicKey: base64.encodeToStringSync(info.publicKey), signature });
      offset += length;
      // Verification is real libsignal work. Return to the event loop between
      // small groups so a complete batch cannot trip Harmony's UI watchdog.
      if (keys.length % 4 === 0) await this.yieldToEventLoop();
    }
    if (offset !== bytes.length || keys.length !== BATCH_SIZE) throw new Error('Invalid Signal pre-key batch');
    return keys;
  }

  private async createBatch(identity: Uint8Array, pq: boolean, firstId: number,
    storage: EncryptedPreKey, generation: number = 0, createdAt: number = 0, replace: boolean = false):
    Promise<PublicOneTimeKey[]> {
    const payloadOffset = generation > 0 ? REFILL_HEADER_BYTES : 0;
    const capacity = BATCH_SIZE * (2 + (pq ? 8192 : 256)) + payloadOffset;
    const bytes = new Uint8Array(capacity);
    try {
      if (generation > 0) {
        bytes[0] = REFILL_FORMAT;
        const view = new DataView(bytes.buffer);
        view.setUint32(2, generation);
        view.setFloat64(6, createdAt);
      }
      let offset = payloadOffset;
      for (let index = 0; index < BATCH_SIZE; index++) {
        const id = (firstId + index) % PRE_KEY_ID_LIMIT;
        const record: Uint8Array = pq ? native.generateKyberPreKey(identity, id) : native.generateOneTimePreKey(id);
        try {
          if (offset + 2 + record.length > bytes.length || record.length > 8192) {
            throw new Error('Invalid generated Signal pre-key length');
          }
          bytes[offset] = record.length >> 8;
          bytes[offset + 1] = record.length & 0xff;
          bytes.set(record, offset + 2);
          offset += 2 + record.length;
        } finally { record.fill(0); }
        if ((index + 1) % 4 === 0) await this.yieldToEventLoop();
      }
      const encoded = bytes.subarray(0, offset);
      const keys = await this.publicKeys(identity, encoded.subarray(payloadOffset), pq);
      await storage.write(encoded, replace);
      return keys;
    } finally { bytes.fill(0); }
  }

  private async yieldToEventLoop(): Promise<void> {
    await new Promise<void>((resolve: () => void) => { setTimeout(resolve, 0); });
  }
}
