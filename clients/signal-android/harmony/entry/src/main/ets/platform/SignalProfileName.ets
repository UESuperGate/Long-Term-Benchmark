import native, { NormalizedProfileName } from 'libsignal_profile_name.so';
import { SIGNAL_ANDROID_VERSION } from './ProtocolProfile';

// The native implementation is bound to the frozen 8.30 ProfileName and real
// OS ICU. Its 49-input Android differential is not a claim about every Unicode
// revision or other client release. Keep other versions explicitly pending.
export function normalizeSignalProfileName(givenName: string | null,
  familyName: string | null): NormalizedProfileName {
  if (SIGNAL_ANDROID_VERSION !== '8.30.0') {
    throw new Error('This profile name adapter requires its verified 8.30 source role');
  }
  const result: NormalizedProfileName = native.fromParts(givenName ?? '', familyName ?? '');
  return result;
}
