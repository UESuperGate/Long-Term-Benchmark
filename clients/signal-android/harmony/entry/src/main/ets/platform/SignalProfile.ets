import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import native from 'libsignalprobe.so';
import { profileFieldPadding, profileUnpaddedLength, profileJavaUtf8Input, SignalProfileField,
  profilePaymentContent, profilePaymentPlaintext } from '../core/ProfileEncoding';

export interface SignalProfileKeyMetadata {
  version: string;
  commitment: Uint8Array;
  accessKey: Uint8Array;
}

function profileKey(key: Uint8Array): void {
  if (key.length !== 32) throw new Error('Invalid Signal profile key');
}

export async function withSignalProfileMetadata<T>(key: Uint8Array, aci: Uint8Array,
  consume: (value: SignalProfileKeyMetadata) => Promise<T>): Promise<T> {
  profileKey(key);
  if (aci.length !== 16) throw new Error('Invalid Signal profile account');
  const value: SignalProfileKeyMetadata = native.deriveProfileKeyMetadata(key, aci);
  try {
    if (!/^[0-9a-f]{64}$/.test(value.version) || value.commitment.length !== 97 || value.accessKey.length !== 16) {
      throw new Error('Invalid native Signal profile metadata');
    }
    return await consume(value);
  } finally { value.commitment.fill(0); value.accessKey.fill(0); }
}

function gcmParameters(iv: Uint8Array, tag: Uint8Array): crypto.GcmParamsSpec {
  return { algName: 'GcmParamsSpec', iv: { data: iv }, aad: { data: new Uint8Array(0) }, authTag: { data: tag } };
}

export async function encryptSignalProfileField(key: Uint8Array, field: SignalProfileField,
  input: Uint8Array): Promise<Uint8Array> {
  profileKey(key);
  const plain = new Uint8Array(profileFieldPadding(field, input.length));
  plain.set(input);
  let nonce: Uint8Array | null = null;
  let converted: crypto.SymKey | null = null;
  try {
    nonce = (await crypto.createRandom().generateRandom(12)).data;
    converted = await crypto.createSymKeyGenerator('AES256').convertKey({ data: key });
    const cipher = crypto.createCipher('AES256|GCM');
    await cipher.init(crypto.CryptoMode.ENCRYPT_MODE, converted, gcmParameters(nonce, new Uint8Array(16)));
    const encrypted = (await cipher.doFinal({ data: plain })).data;
    try {
      if (encrypted.length !== plain.length + 16) throw new Error('Invalid platform profile encryption output');
      const result = new Uint8Array(12 + encrypted.length);
      result.set(nonce); result.set(encrypted, 12);
      return result;
    } finally { encrypted.fill(0); }
  } finally { plain.fill(0); if (nonce !== null) nonce.fill(0); if (converted !== null) converted.clearMem(); }
}

// Authentication must succeed before any plaintext or decoded profile string
// reaches callers. Internal NULs (given/family separator) are preserved.
export async function decryptSignalProfileField(key: Uint8Array, input: Uint8Array): Promise<Uint8Array> {
  profileKey(key);
  if (input.length < 29 || input.length > 582) throw new Error('Invalid encrypted Signal profile field length');
  const converted = await crypto.createSymKeyGenerator('AES256').convertKey({ data: key });
  const nonce = input.slice(0, 12), tag = input.slice(-16), encrypted = input.slice(12, -16);
  try {
    const cipher = crypto.createCipher('AES256|GCM');
    await cipher.init(crypto.CryptoMode.DECRYPT_MODE, converted, gcmParameters(nonce, tag));
    return (await cipher.doFinal({ data: encrypted })).data;
  } finally { nonce.fill(0); tag.fill(0); encrypted.fill(0); converted.clearMem(); }
}

export async function encryptSignalProfileString(key: Uint8Array, field: SignalProfileField,
  text: string): Promise<Uint8Array> {
  const normalized = profileJavaUtf8Input(text);
  const input = normalized.length ? new util.TextEncoder().encodeInto(normalized) : new Uint8Array(0);
  try { return await encryptSignalProfileField(key, field, input); }
  finally { input.fill(0); }
}

export async function decryptSignalProfileString(key: Uint8Array, bytes: Uint8Array): Promise<string> {
  const plain = await decryptSignalProfileField(key, bytes);
  try {
    return util.TextDecoder.create('utf-8', { fatal: false }).decodeToString(plain.subarray(0, profileUnpaddedLength(plain)));
  } finally { plain.fill(0); }
}

// ProfileCipher.decryptBoolean returns Optional.empty for a missing field and
// tests the first authenticated byte for nonzero. Missing is not false: callers
// must preserve their stored policy when an older service omits this field.
export async function decryptSignalProfileBoolean(key: Uint8Array,
  bytes: Uint8Array | null): Promise<boolean | null> {
  if (bytes === null) return null;
  const plain = await decryptSignalProfileField(key, bytes);
  try {
    if (!plain.length) throw new Error('Invalid Signal profile boolean');
    return plain[0] !== 0;
  } finally { plain.fill(0); }
}

export async function encryptSignalProfilePaymentAddress(key: Uint8Array, input: Uint8Array): Promise<Uint8Array> {
  const content = profilePaymentContent(input);
  try { return await encryptSignalProfileField(key, 'paymentAddress', content); }
  finally { content.fill(0); }
}

export async function decryptSignalProfilePaymentAddress(key: Uint8Array, input: Uint8Array): Promise<Uint8Array> {
  const plain = await decryptSignalProfileField(key, input);
  try { return profilePaymentPlaintext(plain); }
  finally { plain.fill(0); }
}
