// Android archive/stream/EncryptedBackupWriter (AGPL-3.0-only).
import crypto from '@ohos.security.cryptoFramework';
import { backupFrameLengthPrefix } from '../core/BackupFrameStream';
import { BackupCompressionSchedule } from '../core/BackupCompressionSchedule';
import { MessageBackupCompressor } from './MessageBackupCompression';
import { withMessageBackupKeys, MessageBackupKeyMaterial } from './MessageBackupCrypto';
import { BACKUP_ARCHIVE_COMPRESSION_VERSION } from './BackupProfile';

export interface MessageBackupExportSummary {
  encryptedBytes: number;
  uncompressedBytes: number;
  compressedBytes: number;
  paddingBytes: number;
}

// The sink borrows output only until its promise settles. The caller must
// discard its partial destination on failure and publish it only after success.
// The producer supplies real encoded BackupInfo/Frame messages; DB mapping is
// a separate layer and must not be replaced by an empty synthetic archive.
export async function exportSignalMessageBackup(key: Uint8Array, aci: Uint8Array,
  token: Uint8Array | null, metadata: Uint8Array | null,
  consume: (bytes: Uint8Array) => Promise<void>,
  produce: (writer: BackupCompressionSchedule) => Promise<void>,
  estimatedTotal: number | null = null): Promise<MessageBackupExportSummary> {
  if (BACKUP_ARCHIVE_COMPRESSION_VERSION === '') throw new Error('This release uses the earlier local backup format');
  if (estimatedTotal !== null && (!Number.isSafeInteger(estimatedTotal) || estimatedTotal < 0)) {
    throw new Error('Invalid backup size estimate');
  }
  if ((token === null) !== (metadata === null)) throw new Error('Backup token and metadata must be paired');
  if (metadata !== null && metadata.length === 0) throw new Error('Backup metadata is empty');
  const prefix = metadata === null ? null : backupFrameLengthPrefix(metadata.length);
  return withMessageBackupKeys(key, aci, token, async (material: MessageBackupKeyMaterial): Promise<MessageBackupExportSummary> => {
    const generator = crypto.createSymKeyGenerator('AES256');
    const aes = await generator.convertKey({ data: material.aesKey });
    try {
      const hmac = await generator.convertKey({ data: material.hmacKey });
      try {
        const iv = (await crypto.createRandom().generateRandom(16)).data;
        const cipher = crypto.createCipher('AES256|CBC|PKCS7');
        const params: crypto.IvParamsSpec = { algName: 'IvParamsSpec', iv: { data: iv } };
        const mac = crypto.createMac('SHA256');
        let count = 0;
        const output = async (bytes: Uint8Array): Promise<void> => {
          try {
            await consume(bytes);
            count += bytes.length;
            if (!Number.isSafeInteger(count)) throw new Error('Backup output size overflow');
          } finally { bytes.fill(0); }
        };
        try {
          await cipher.init(crypto.CryptoMode.ENCRYPT_MODE, aes, params);
          await mac.init(hmac);
          if (metadata !== null && prefix !== null) {
            await output(new Uint8Array([83, 66, 65, 67, 75, 85, 80, 1]));
            await output(prefix);
            await output(metadata.slice());
          }
          await mac.update({ data: iv });
          await output(iv);
          const compressor = await MessageBackupCompressor.create(async (plain: Uint8Array): Promise<void> => {
            // CBC may buffer a short gzip packet without producing a block.
            // The platform runtime then returns null despite the API typing.
            const encrypted: crypto.DataBlob | null = await cipher.update({ data: plain });
            if (encrypted !== null) {
              try { if (encrypted.data.length > 0) { await mac.update(encrypted); await output(encrypted.data); } }
              finally { encrypted.data.fill(0); }
            }
          }, estimatedTotal);
          try {
            await produce(compressor.schedule);
            await compressor.schedule.finish();
            const last = await cipher.doFinal(null);
            try { await mac.update(last); await output(last.data); }
            finally { last.data.fill(0); }
            const tag = await mac.doFinal();
            await output(tag.data);
            return { encryptedBytes: count, uncompressedBytes: compressor.schedule.uncompressedBytes,
              compressedBytes: compressor.schedule.compressedBytesBeforePadding,
              paddingBytes: compressor.schedule.paddingBytes };
          } catch (error) {
            try { await compressor.abort(); } catch (_) {
              // Keep the original export failure.
            }
            throw error as Error;
          }
        } finally { iv.fill(0); if (prefix !== null) prefix.fill(0); }
      } finally { hmac.clearMem(); }
    } finally { aes.clearMem(); }
  });
}
