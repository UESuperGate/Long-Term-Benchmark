// Ported from org.thoughtcrime.securesms.{registration, pin, verify, lock, qr, linkdevice, devicelist, safety, megaphone} + qr/lib
// Source boundary: Signal Android v7.40.2 (556bcda58ae6).

export interface PinValidationOutcome {
  valid: boolean;
  reason: string;
}

export function validateSignalPin(pin: string, alphanumeric: boolean = false): PinValidationOutcome {
  const clean = pin.trim();
  if (clean.length < 4) {
    return { valid: false, reason: 'PIN must be at least 4 characters' };
  }
  if (!alphanumeric && !/^\d+$/.test(clean)) {
    return { valid: false, reason: 'Numeric PIN can only contain digits' };
  }
  return { valid: true, reason: '' };
}

export function formatSafetyNumberChunks(digits60: string): string {
  const clean = digits60.replace(/\D+/g, '');
  if (clean.length !== 60) {
    throw new Error('Safety number must be 60 digits');
  }
  const chunks: string[] = [];
  for (let i = 0; i < 60; i += 5) {
    chunks.push(clean.slice(i, i + 5));
  }
  return chunks.join(' ');
}

export interface LinkedDeviceProvisionUri {
  uuid: string;
  publicKey: string;
}

export function parseLinkedDeviceUri(uri: string): LinkedDeviceProvisionUri | null {
  const clean = uri.trim();
  if (!clean.startsWith('sgnl://linkdevice?')) {
    return null;
  }
  const query = clean.slice('sgnl://linkdevice?'.length);
  let uuid = '';
  let publicKey = '';
  query.split('&').forEach((part: string) => {
    const idx = part.indexOf('=');
    if (idx > 0) {
      const k = part.slice(0, idx);
      const v = decodeURIComponent(part.slice(idx + 1));
      if (k === 'uuid') uuid = v;
      if (k === 'pub_key') publicKey = v;
    }
  });
  return uuid && publicKey ? { uuid, publicKey } : null;
}

export interface LinkedDeviceEntry {
  deviceId: number;
  name: string;
  createdAtMs: number;
  lastSeenMs: number;
}

export function sortDevicesByLastSeen(devices: LinkedDeviceEntry[]): LinkedDeviceEntry[] {
  return devices.slice().sort((a: LinkedDeviceEntry, b: LinkedDeviceEntry) => b.lastSeenMs - a.lastSeenMs);
}
