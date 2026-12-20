import native from 'libsignalprobe.so';
import { BACKUP_FORWARD_SECRECY_SUPPORTED } from './BackupProfile';

export interface MessageBackupKeyMaterial {
  backupId: Uint8Array;
  aesKey: Uint8Array;
  hmacKey: Uint8Array;
}

function requireBackupInputs(key: Uint8Array, aci: Uint8Array, token: Uint8Array | null): void {
  if (key.length !== 32 || aci.length !== 16 || (token !== null && token.length !== 32)) {
    throw new Error('Invalid Signal backup key material');
  }
  if (token !== null && !BACKUP_FORWARD_SECRECY_SUPPORTED) {
    throw new Error('This Signal release does not support backup forward secrecy tokens');
  }
}

// Null is explicit legacy/local mode. Never infer it from a missing token
// or silently downgrade a backup that declares forward secrecy.
export async function withMessageBackupKeys<T>(key: Uint8Array, aci: Uint8Array, token: Uint8Array | null,
  consume: (material: MessageBackupKeyMaterial) => Promise<T>): Promise<T> {
  requireBackupInputs(key, aci, token);
  const material: MessageBackupKeyMaterial = BACKUP_FORWARD_SECRECY_SUPPORTED ?
    native.deriveMessageBackupKeys(key, aci, token) : native.deriveMessageBackupKeys(key, aci);
  try {
    if (material.backupId.length !== 16 || material.aesKey.length !== 32 || material.hmacKey.length !== 32) {
      throw new Error('Invalid native Signal backup derivation');
    }
    return await consume(material);
  } finally { material.backupId.fill(0); material.aesKey.fill(0); material.hmacKey.fill(0); }
}

export function validateSignalMessageBackup(descriptor: number, key: Uint8Array, aci: Uint8Array,
  token: Uint8Array | null, purpose: 0 | 1): Promise<boolean> {
  requireBackupInputs(key, aci, token);
  return BACKUP_FORWARD_SECRECY_SUPPORTED ? native.validateMessageBackup(descriptor, key, aci, purpose, token) :
    native.validateMessageBackup(descriptor, key, aci, purpose);
}
