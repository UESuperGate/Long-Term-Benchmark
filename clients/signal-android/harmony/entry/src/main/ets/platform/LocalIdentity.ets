import asset from '@ohos.security.asset';
import { BusinessError } from '@ohos.base';
import util from '@ohos.util';
import crypto from '@ohos.security.cryptoFramework';
import native, { DecryptedSessionMessage, EncryptedSessionMessage, IncomingSessionState, OutgoingSessionBundle,
  OutgoingSessionState, SignedPreKeyInfo } from 'libsignalprobe.so';
import { EncryptedPreKey } from './EncryptedPreKey';
import { OneTimePreKeys, PublicOneTimeBatch } from './OneTimePreKeys';
import { REGISTRATION_PRE_KEY_ID_LIMIT } from './ProtocolProfile';

const ASSET_NOT_FOUND = 24000002;
export type IdentityNamespace = 'aci' | 'pni';

export interface PublicSignedPreKey {
  id: number;
  publicKey: string;
  signature: string;
}

async function randomPreKeyId(): Promise<number> {
  const random = crypto.createRandom();
  let id = 0;
  while (id === 0 || id >= REGISTRATION_PRE_KEY_ID_LIMIT) {
    const bytes = (await random.generateRandom(REGISTRATION_PRE_KEY_ID_LIMIT === 0xffffff ? 3 : 4)).data;
    try {
      id = bytes.length === 3 ? (bytes[0] << 16) | (bytes[1] << 8) | bytes[2] :
        new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength).getUint32(0, true) & 0x7fffffff;
    } finally { bytes.fill(0); }
  }
  return id;
}

function encodePreKey(info: SignedPreKeyInfo): PublicSignedPreKey {
  const base64 = new util.Base64Helper();
  return { id: info.id, publicKey: base64.encodeToStringSync(info.publicKey),
    signature: base64.encodeToStringSync(info.signature) };
}

function keyQuery(namespace: IdentityNamespace, signedPreKey: boolean = false): asset.AssetMap {
  const attributes: asset.AssetMap = new Map();
  const prefix = signedPreKey ? 'signal.signed-pre-key.' : 'signal.identity.';
  attributes.set(asset.Tag.ALIAS, new util.TextEncoder().encodeInto(prefix + namespace + '.v1'));
  return attributes;
}

export class LocalIdentity {
  private static pending: Map<IdentityNamespace, Promise<string>> = new Map();
  private static preKeyPending: Map<IdentityNamespace, Promise<PublicSignedPreKey>> = new Map();
  private static kyberPending: Map<IdentityNamespace, Promise<PublicSignedPreKey>> = new Map();
  private static oneTimePending: Map<IdentityNamespace, Promise<PublicOneTimeBatch>> = new Map();
  private namespace: IdentityNamespace;

  constructor(namespace: IdentityNamespace) {
    this.namespace = namespace;
  }

  private async storedSecret(signedPreKey: boolean = false): Promise<Uint8Array | null> {
    const query = keyQuery(this.namespace, signedPreKey);
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    let rows: asset.AssetMap[];
    try {
      rows = await asset.query(query);
    } catch (error) {
      if ((error as BusinessError).code === ASSET_NOT_FOUND) return null;
      throw error as Error;
    }
    if (rows.length === 0) return null;
    if (rows.length !== 1) throw new Error('Invalid Signal key store');
    const secret = rows[0].get(asset.Tag.SECRET) as Uint8Array;
    if (!secret || secret.length === 0) throw new Error('Signal key material is missing');
    return secret;
  }

  async publicKey(): Promise<string> {
    const secret = await this.storedSecret();
    if (!secret) return '';
    try {
      return new util.Base64Helper().encodeToStringSync(native.identityPublicKey(secret));
    } finally {
      secret.fill(0);
    }
  }

  async establishOutgoingSession(bundle: OutgoingSessionBundle): Promise<Uint8Array> {
    const secret = await this.storedSecret();
    if (!secret) throw new Error('The local Signal identity is missing');
    try { return native.establishOutgoingSession(secret, bundle); }
    finally { secret.fill(0); }
  }

  async encryptOutgoingMessage(session: OutgoingSessionState, plaintext: Uint8Array): Promise<EncryptedSessionMessage> {
    const secret = await this.storedSecret();
    if (!secret) throw new Error('The local Signal identity is missing');
    try { return native.encryptOutgoingMessage(secret, session, plaintext); }
    finally { secret.fill(0); }
  }

  async decryptIncomingMessage(directory: string, session: IncomingSessionState, ciphertext: Uint8Array): Promise<DecryptedSessionMessage> {
    const secret = await this.storedSecret();
    if (!secret) throw new Error('The local Signal identity is missing');
    try {
      if (session.type === 3) {
        session.signedKey = await this.storedSecret(true) ?? undefined;
        session.lastResortKey = await new EncryptedPreKey(directory, this.namespace).read() ?? undefined;
        if (!session.signedKey || !session.lastResortKey) throw new Error('Signal registration pre-keys are missing');
        const oneTime = new OneTimePreKeys(directory, this.namespace);
        session.ecBatch = await oneTime.privateBatch(false) ?? undefined;
        session.kyberBatch = await oneTime.privateBatch(true) ?? undefined;
      }
      return native.decryptIncomingMessage(secret, session, ciphertext);
    } finally {
      session.ecBatch?.fill(0);
      session.kyberBatch?.fill(0);
      session.signedKey?.fill(0);
      session.lastResortKey?.fill(0);
      secret.fill(0);
    }
  }

  async initialize(): Promise<string> {
    const existing = LocalIdentity.pending.get(this.namespace);
    if (existing) return existing;
    const pending = this.createIfAbsent();
    LocalIdentity.pending.set(this.namespace, pending);
    try { return await pending; }
    finally { LocalIdentity.pending.delete(this.namespace); }
  }

  private async createIfAbsent(): Promise<string> {
    const existing = await this.publicKey();
    if (existing) return existing;
    const secret: Uint8Array = native.generateIdentity();
    try {
      const key = new util.Base64Helper().encodeToStringSync(native.identityPublicKey(secret));
      const attributes = keyQuery(this.namespace);
      attributes.set(asset.Tag.SECRET, secret);
      attributes.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      await asset.add(attributes);
      return key;
    } finally {
      secret.fill(0);
    }
  }

  async storedSignedPreKey(): Promise<PublicSignedPreKey | null> {
    const record = await this.storedSecret(true);
    if (!record) return null;
    try {
      const identity = await this.storedSecret();
      if (!identity) throw new Error('Cannot restore a signed pre-key without its identity');
      try { return this.publicPreKey(identity, record); }
      finally { identity.fill(0); }
    } finally { record.fill(0); }
  }

  async initializeSignedPreKey(): Promise<PublicSignedPreKey> {
    const existing = LocalIdentity.preKeyPending.get(this.namespace);
    if (existing) return existing;
    const pending = this.createPreKeyIfAbsent();
    LocalIdentity.preKeyPending.set(this.namespace, pending);
    try { return await pending; }
    finally { LocalIdentity.preKeyPending.delete(this.namespace); }
  }

  private publicPreKey(identity: Uint8Array, record: Uint8Array): PublicSignedPreKey {
    const info: SignedPreKeyInfo = native.signedPreKeyInfo(identity, record);
    return encodePreKey(info);
  }

  private async createPreKeyIfAbsent(): Promise<PublicSignedPreKey> {
    const existing = await this.storedSignedPreKey();
    if (existing) return existing;
    const identity = await this.storedSecret();
    if (!identity) throw new Error('Create the Signal identity before preparing its signed pre-key');
    let record: Uint8Array | null = null;
    try {
      const generated: Uint8Array = native.generateSignedPreKey(identity, await randomPreKeyId());
      record = generated;
      const publicRecord = this.publicPreKey(identity, generated);
      const attributes = keyQuery(this.namespace, true);
      attributes.set(asset.Tag.SECRET, generated);
      attributes.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      await asset.add(attributes);
      return publicRecord;
    } finally {
      record?.fill(0);
      identity.fill(0);
    }
  }

  async storedKyberPreKey(directory: string): Promise<PublicSignedPreKey | null> {
    const record = await new EncryptedPreKey(directory, this.namespace).read();
    if (!record) return null;
    try {
      const identity = await this.storedSecret();
      if (!identity) throw new Error('Cannot restore a Kyber pre-key without its identity');
      try {
        const info: SignedPreKeyInfo = native.kyberPreKeyInfo(identity, record);
        return encodePreKey(info);
      } finally { identity.fill(0); }
    } finally { record.fill(0); }
  }

  async initializeKyberPreKey(directory: string): Promise<PublicSignedPreKey> {
    const existing = LocalIdentity.kyberPending.get(this.namespace);
    if (existing) return existing;
    const pending = this.createKyberPreKeyIfAbsent(directory);
    LocalIdentity.kyberPending.set(this.namespace, pending);
    try { return await pending; }
    finally { LocalIdentity.kyberPending.delete(this.namespace); }
  }

  private async createKyberPreKeyIfAbsent(directory: string): Promise<PublicSignedPreKey> {
    const existing = await this.storedKyberPreKey(directory);
    if (existing) return existing;
    const identity = await this.storedSecret();
    if (!identity) throw new Error('Create the Signal identity before preparing its Kyber pre-key');
    let record: Uint8Array | null = null;
    try {
      const generated: Uint8Array = native.generateKyberPreKey(identity, await randomPreKeyId());
      record = generated;
      const info: SignedPreKeyInfo = native.kyberPreKeyInfo(identity, generated);
      await new EncryptedPreKey(directory, this.namespace).write(generated);
      return encodePreKey(info);
    } finally {
      record?.fill(0);
      identity.fill(0);
    }
  }

  async storedOneTimePreKeys(directory: string): Promise<PublicOneTimeBatch | null> {
    const identity = await this.storedSecret();
    if (!identity) return null;
    try { return await new OneTimePreKeys(directory, this.namespace).read(identity); }
    finally { identity.fill(0); }
  }

  async refillOneTimePreKeys(directory: string, ecAvailable: number, kyberAvailable: number,
    publish: (batch: PublicOneTimeBatch) => Promise<void>): Promise<boolean> {
    const identity = await this.storedSecret();
    if (!identity) throw new Error('The Signal identity is unavailable');
    try {
      const lastResort = await this.initializeKyberPreKey(directory);
      const storage = new OneTimePreKeys(directory, this.namespace);
      const ec = await storage.stageRefill(identity, false, ecAvailable, lastResort.id);
      const kyber = await storage.stageRefill(identity, true, kyberAvailable, lastResort.id);
      if (!ec && !kyber) return false;
      await publish({ ec: ec?.keys ?? [], kyber: kyber?.keys ?? [] });
      if (ec) await storage.acknowledgeRefill(false, ec.index);
      if (kyber) await storage.acknowledgeRefill(true, kyber.index);
      return true;
    } finally { identity.fill(0); }
  }

  async initializeOneTimePreKeys(directory: string): Promise<PublicOneTimeBatch> {
    const existing = LocalIdentity.oneTimePending.get(this.namespace);
    if (existing) return existing;
    const pending = this.createOneTimePreKeysIfAbsent(directory);
    LocalIdentity.oneTimePending.set(this.namespace, pending);
    try { return await pending; }
    finally { LocalIdentity.oneTimePending.delete(this.namespace); }
  }

  private async createOneTimePreKeysIfAbsent(directory: string): Promise<PublicOneTimeBatch> {
    const lastResort = await this.initializeKyberPreKey(directory);
    const identity = await this.storedSecret();
    if (!identity) throw new Error('Create the Signal identity before preparing one-time pre-keys');
    try {
      return await new OneTimePreKeys(directory, this.namespace).initialize(identity, await randomPreKeyId(), lastResort.id);
    } finally { identity.fill(0); }
  }
}
