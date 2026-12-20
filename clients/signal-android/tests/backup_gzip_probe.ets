import util from '@ohos.util';
import { BackupGzip } from '../platform/BackupGzip';

export interface BackupGzipProbeResult {
  encoded: string;
  compressedBytes: number;
  borrowedOutputCleared: boolean;
  borrowedInputPreserved: boolean;
}

// Native platform component only: the caller supplies the public upstream
// canonical protobuf. Arbitrary packet boundaries test streaming, not the
// release-specific privacy block schedule or a full database exporter.
export async function probeBackupGzip(canonical: Uint8Array): Promise<BackupGzipProbeResult> {
  const before = canonical.slice();
  const retained: Uint8Array[] = [];
  const copies: Uint8Array[] = [];
  const encoder = await BackupGzip.create(async (bytes: Uint8Array): Promise<void> => {
    retained.push(bytes);
    copies.push(bytes.slice());
  }, 16);
  try {
    await encoder.write(canonical.subarray(0, 17));
    await encoder.fullFlush();
    await encoder.write(canonical.subarray(17, 93));
    await encoder.fullFlush();
    await encoder.write(canonical.subarray(93));
    await encoder.finish();
  } catch (error) {
    try { await encoder.abort(); } catch (_) { /* Preserve the operation failure. */ }
    throw error as Error;
  }
  const count = copies.reduce((total: number, part: Uint8Array): number => total + part.length, 0);
  const encoded = new Uint8Array(count);
  let offset = 0;
  for (const part of copies) { encoded.set(part, offset); offset += part.length; part.fill(0); }
  try {
    return { encoded: new util.Base64Helper().encodeToStringSync(encoded), compressedBytes: encoder.compressedBytes,
      borrowedOutputCleared: retained.length > 0 && retained.every(part => part.every(byte => byte === 0)),
      borrowedInputPreserved: before.length === canonical.length && before.every((byte: number, index: number) => byte === canonical[index]) };
  } finally { encoded.fill(0); before.fill(0); }
}
