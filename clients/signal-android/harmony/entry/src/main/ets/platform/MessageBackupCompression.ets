import native from 'libsignalprobe.so';
import { BackupCompressionOutput, BackupCompressionSchedule, BackupCompressionSizing } from '../core/BackupCompressionSchedule';
import { BACKUP_ARCHIVE_COMPRESSION_VERSION } from './BackupProfile';
import { BackupGzip } from './BackupGzip';

class NativeBackupSizing implements BackupCompressionSizing {
  flushInterval(position: number, estimatedTotal: number | null): number {
    return native.messageBackupFlushInterval(position, estimatedTotal);
  }
  paddingSize(largestChatBlock: number, compressedBytes: number): number {
    return native.messageBackupPaddingSize(largestChatBlock, compressedBytes);
  }
}

class BackupGzipOutput implements BackupCompressionOutput {
  private encoder: BackupGzip;
  private consume: (bytes: Uint8Array) => Promise<void>;
  constructor(encoder: BackupGzip, consume: (bytes: Uint8Array) => Promise<void>) {
    this.encoder = encoder; this.consume = consume;
  }
  get compressedBytes(): number { return this.encoder.compressedBytes; }
  write(bytes: Uint8Array): Promise<void> { return this.encoder.write(bytes); }
  fullFlush(): Promise<void> { return this.encoder.fullFlush(); }
  finish(): Promise<void> { return this.encoder.finish(); }
  async appendPadding(count: number): Promise<void> {
    const zeros = new Uint8Array(Math.min(count, 1024 * 1024));
    let remaining = count;
    while (remaining > 0) {
      const bytes = Math.min(remaining, zeros.length);
      await this.consume(zeros.subarray(0, bytes));
      remaining -= bytes;
    }
  }
}

// Caller owns the encrypted output and must finalize AES/MAC only after
// schedule.finish(). This is the compression layer, not a database exporter.
export class MessageBackupCompressor {
  schedule: BackupCompressionSchedule;
  private encoder: BackupGzip;
  private constructor(schedule: BackupCompressionSchedule, encoder: BackupGzip) {
    this.schedule = schedule; this.encoder = encoder;
  }
  static async create(consume: (bytes: Uint8Array) => Promise<void>,
    estimatedTotal: number | null = null): Promise<MessageBackupCompressor> {
    const version = BACKUP_ARCHIVE_COMPRESSION_VERSION;
    if (version === '') throw new Error('The earlier 30-digit local backup uses a separate format');
    if (estimatedTotal !== null && (!Number.isSafeInteger(estimatedTotal) || estimatedTotal < 0)) {
      throw new Error('Invalid backup size estimate');
    }
    const encoder = await BackupGzip.create(consume);
    const output = new BackupGzipOutput(encoder, consume);
    return new MessageBackupCompressor(new BackupCompressionSchedule(version, output,
      version === '8.30.0' ? new NativeBackupSizing() : null, estimatedTotal), encoder);
  }
  abort(): Promise<void> { return this.encoder.abort(); }
}
