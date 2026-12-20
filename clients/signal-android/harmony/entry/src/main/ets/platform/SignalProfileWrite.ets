import util from '@ohos.util';
import { encryptSignalProfileField, encryptSignalProfileString, encryptSignalProfilePaymentAddress,
  withSignalProfileMetadata, SignalProfileKeyMetadata } from './SignalProfile';

// All retained fields are explicit so a text edit cannot silently reset the
// existing avatar, payment address, visible badges or number-sharing policy.
export interface SignalProfileUpdate {
  serializedName: string;
  about: string;
  aboutEmoji: string;
  phoneNumberSharing: boolean;
  paymentAddress: Uint8Array | null;
  avatar: boolean;
  sameAvatar: boolean;
  badgeIds: string[];
}

export interface SignalProfileWrite {
  version: string;
  name: string;
  about: string;
  aboutEmoji: string;
  paymentAddress: string | null;
  phoneNumberSharing: string;
  avatar: boolean;
  sameAvatar: boolean;
  commitment: string;
  badgeIds: string[];
}

// Matches SignalServiceProfileWrite / ProfileApi.setVersionedProfile in all
// three pinned Android versions. This builds the authenticated field payload;
// avatar bytes still require the separate original upload pipeline.
export async function prepareSignalProfileWrite(key: Uint8Array, aci: Uint8Array,
  update: SignalProfileUpdate): Promise<SignalProfileWrite> {
  const encrypted: Uint8Array[] = [];
  const base64 = new util.Base64Helper();
  const stringField = async (field: 'name' | 'about' | 'emoji', value: string): Promise<string> => {
    const bytes = await encryptSignalProfileString(key, field, value);
    encrypted.push(bytes);
    return base64.encodeToStringSync(bytes);
  };
  try {
    return await withSignalProfileMetadata(key, aci, async (metadata: SignalProfileKeyMetadata): Promise<SignalProfileWrite> => {
      const name = await stringField('name', update.serializedName);
      const about = await stringField('about', update.about);
      const aboutEmoji = await stringField('emoji', update.aboutEmoji);
      const number = await encryptSignalProfileField(key, 'phoneNumberSharing',
        Uint8Array.of(update.phoneNumberSharing ? 1 : 0));
      encrypted.push(number);
      let paymentAddress: string | null = null;
      if (update.paymentAddress !== null) {
        const bytes = await encryptSignalProfilePaymentAddress(key, update.paymentAddress);
        encrypted.push(bytes);
        paymentAddress = base64.encodeToStringSync(bytes);
      }
      const result: SignalProfileWrite = {
        version: metadata.version, name, about, aboutEmoji, paymentAddress,
        phoneNumberSharing: base64.encodeToStringSync(number),
        avatar: update.avatar, sameAvatar: update.sameAvatar,
        commitment: base64.encodeToStringSync(metadata.commitment), badgeIds: update.badgeIds.slice()
      };
      return result;
    });
  } finally { encrypted.forEach((bytes: Uint8Array) => bytes.fill(0)); }
}
