import fs from '@ohos.file.fs';
import util from '@ohos.util';
import native from 'libsignalprobe.so';
import { BackupFrameStream } from '../core/BackupFrameStream';
import { BackupCompressionFrameKind } from '../core/BackupCompressionSchedule';
import { exportSignalMessageBackup, MessageBackupExportSummary } from '../platform/MessageBackupExport';

export interface BackupExportProbeResult {
  encoded: string;
  summary: MessageBackupExportSummary;
  nativeAccepted: boolean;
  borrowedOutputCleared: boolean;
  borrowedInputPreserved: boolean;
}

// Public upstream fixture only. Its Frame oneof tags are 1=account,
// 2=recipient, 4=chatItem. This does not implement the product DB exporter.
export async function probeBackupExport(canonical: Uint8Array, path: string,
  key: Uint8Array, aci: Uint8Array): Promise<BackupExportProbeResult> {
  const original = canonical.slice();
  const retained: Uint8Array[] = [];
  const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
  try {
    const summary = await exportSignalMessageBackup(key, aci, null, null,
      async (bytes: Uint8Array): Promise<void> => {
        retained.push(bytes);
        let offset = 0;
        while (offset < bytes.length) {
          const part = bytes.slice(offset);
          try {
            const written = fs.writeSync(file.fd, part.buffer);
            if (written <= 0) throw new Error('Backup fixture write failed');
            offset += written;
          } finally { part.fill(0); }
        }
      }, async writer => {
        const stream = new BackupFrameStream(async (header: boolean, bytes: Uint8Array): Promise<void> => {
          if (header) await writer.writeHeader(bytes);
          else {
            const field = bytes.length === 0 ? 0 : Math.floor(bytes[0] / 8);
            const kind: BackupCompressionFrameKind = field === 1 ? 'account' :
              field === 2 ? 'recipient' : field === 4 ? 'chatItem' : 'other';
            await writer.writeFrame(bytes, kind);
          }
        });
        for (let offset = 0; offset < canonical.length; offset += 37) {
          await stream.push(canonical.subarray(offset, Math.min(offset + 37, canonical.length)));
        }
        stream.finish();
      });
    fs.fsyncSync(file.fd);
    const accepted: boolean = await native.validateMessageBackup(file.fd, key, aci, 1, null);
    fs.lseek(file.fd, 0);
    const bytes = new Uint8Array(summary.encryptedBytes);
    try {
      let offset = 0;
      while (offset < bytes.length) {
        const part = new Uint8Array(bytes.length - offset);
        try {
          const read = fs.readSync(file.fd, part.buffer);
          if (read <= 0) throw new Error('Backup fixture read failed');
          bytes.set(part.subarray(0, read), offset); offset += read;
        } finally { part.fill(0); }
      }
      return { encoded: new util.Base64Helper().encodeToStringSync(bytes), summary,
        nativeAccepted: accepted,
        borrowedOutputCleared: retained.length > 0 && retained.every(part => part.every(value => value === 0)),
        borrowedInputPreserved: original.every((value: number, index: number) => value === canonical[index]) };
    } finally { bytes.fill(0); }
  } finally {
    original.fill(0); fs.closeSync(file);
    if (fs.accessSync(path)) fs.unlinkSync(path);
  }
}
