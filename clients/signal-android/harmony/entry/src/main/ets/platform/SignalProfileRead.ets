import util from '@ohos.util';
import { decryptSignalProfileString, decryptSignalProfileBoolean,
  decryptSignalProfilePaymentAddress } from './SignalProfile';

export interface SignalProfileBadge {
  id: string;
  category?: string;
  name?: string;
  description?: string;
  sprites6?: string[];
  expiration?: number | null;
  visible?: boolean;
  duration?: number;
}

// Wire names follow the pinned SignalServiceProfile. Nullable fields stay
// nullable; reading a profile must not fabricate values for a later full PUT.
export interface SignalServiceProfile {
  uuid?: string | null;
  identityKey?: string | null;
  name?: string | null;
  about?: string | null;
  aboutEmoji?: string | null;
  paymentAddress?: string | null;
  phoneNumberSharing?: string | null;
  avatar?: string | null;
  badges?: SignalProfileBadge[] | null;
  unidentifiedAccess?: string | null;
  unrestrictedUnidentifiedAccess?: boolean;
  credential?: string | null;
}

export interface DecryptedSignalProfile {
  serializedName: string | null;
  about: string | null;
  aboutEmoji: string | null;
  phoneNumberSharing: boolean | null;
  paymentAddress: Uint8Array | null;
  avatar: string | null;
  badges: SignalProfileBadge[] | null;
}

function fieldBytes(value: string): Uint8Array {
  // Reject malformed JSON/base64 before the platform's permissive decoder.
  // Ciphertext is bounded by ProfileCipher's largest retained field.
  if (typeof value !== 'string' || !value.length || value.length > 776 ||
      !/^[A-Za-z0-9+/]+={0,2}$/.test(value) || value.length % 4 === 1) {
    throw new Error('Invalid encrypted Signal profile field');
  }
  return new util.Base64Helper().decodeSync(value);
}

async function stringField(key: Uint8Array, value: string | null | undefined): Promise<string | null> {
  if (value === null || value === undefined) return null;
  const bytes = fieldBytes(value);
  try { return await decryptSignalProfileString(key, bytes); }
  finally { bytes.fill(0); }
}

// Do not publish a partially decrypted profile. A bad GCM tag in any field
// aborts the entire read. Payment bytes are borrowed for this consumer only.
export async function withDecryptedSignalProfile<T>(key: Uint8Array, wire: SignalServiceProfile,
  consume: (profile: DecryptedSignalProfile) => Promise<T>): Promise<T> {
  let numberBytes: Uint8Array | null = null;
  let paymentBytes: Uint8Array | null = null;
  let payment: Uint8Array | null = null;
  try {
    const name = await stringField(key, wire.name);
    const about = await stringField(key, wire.about);
    const emoji = await stringField(key, wire.aboutEmoji);
    if (wire.phoneNumberSharing !== null && wire.phoneNumberSharing !== undefined) {
      numberBytes = fieldBytes(wire.phoneNumberSharing);
    }
    const sharing = await decryptSignalProfileBoolean(key, numberBytes);
    if (wire.paymentAddress !== null && wire.paymentAddress !== undefined) {
      paymentBytes = fieldBytes(wire.paymentAddress);
      payment = await decryptSignalProfilePaymentAddress(key, paymentBytes);
    }
    if (wire.avatar !== null && wire.avatar !== undefined && typeof wire.avatar !== 'string') {
      throw new Error('Invalid Signal profile avatar reference');
    }
    const result: DecryptedSignalProfile = {
      serializedName: name, about, aboutEmoji: emoji, phoneNumberSharing: sharing,
      paymentAddress: payment, avatar: wire.avatar ?? null, badges: wire.badges ?? null
    };
    return await consume(result);
  } finally {
    if (numberBytes !== null) numberBytes.fill(0);
    if (paymentBytes !== null) paymentBytes.fill(0);
    if (payment !== null) payment.fill(0);
  }
}
