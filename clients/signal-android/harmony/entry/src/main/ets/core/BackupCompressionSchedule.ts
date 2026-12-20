// Source: Android v8.28.4/v8.30.0 archive/stream/{EncryptedBackupWriter,
// PaddedGzipOutputStream}. Earlier 30-digit local archives use a different format.
import { backupFrameLengthPrefix } from './BackupFrameStream';

export interface BackupCompressionOutput {
  compressedBytes: number;
  write(bytes: Uint8Array): Promise<void>;
  fullFlush(): Promise<void>;
  finish(): Promise<void>;
  // Raw zeros after the gzip footer, before AES finalization and the final MAC.
  appendPadding(count: number): Promise<void>;
}

export interface BackupCompressionSizing {
  // Bind these to the actual pinned SDK, including its random padding draw.
  flushInterval(position: number, estimatedTotal: number | null): number;
  paddingSize(largestChatBlock: number, compressedBytes: number): number;
}

export type BackupCompressionVersion = '8.28.4' | '8.30.0';
export type BackupCompressionFrameKind = 'account' | 'recipient' | 'chatItem' | 'other';

function size(value: number): number {
  if (!Number.isSafeInteger(value) || value < 0) throw new Error('Invalid backup stream length');
  return value;
}

export function legacyBackupPaddedSize(compressedBytes: number): number {
  size(compressedBytes);
  const padded = Math.max(541, Math.floor(Math.pow(1.05, Math.ceil(Math.log(compressedBytes) / Math.log(1.05)))));
  if (!Number.isSafeInteger(padded) || padded < compressedBytes) throw new Error('Backup padding size overflow');
  return padded;
}

export class BackupCompressionSchedule {
  uncompressedBytes: number = 0;
  compressedBytesBeforePadding: number = 0;
  paddingBytes: number = 0;
  private version: BackupCompressionVersion;
  private output: BackupCompressionOutput;
  private sizing: BackupCompressionSizing | null;
  private estimate: number | null;
  private chatStart: number = -1;
  private blockStart: number = 0;
  private blockLimit: number = 0;
  private largestClosedBlock: number = 0;
  private headerWritten: boolean = false;
  private busy: boolean = false;
  private failed: boolean = false;
  private finished: boolean = false;

  constructor(version: BackupCompressionVersion, output: BackupCompressionOutput,
    sizing: BackupCompressionSizing | null, estimatedTotal: number | null = null) {
    if (version !== '8.28.4' && version !== '8.30.0') throw new Error('Unsupported backup compression version');
    if (version === '8.30.0' && sizing === null) throw new Error('The release SDK backup sizing is required');
    if (estimatedTotal !== null) size(estimatedTotal);
    this.version = version; this.output = output; this.sizing = sizing; this.estimate = estimatedTotal;
  }

  get largestBlockBytes(): number {
    return this.chatStart === -1 ? this.largestClosedBlock :
      Math.max(this.largestClosedBlock, this.uncompressedBytes - this.blockStart);
  }

  private interval(): number {
    if (this.sizing === null) throw new Error('The release SDK backup sizing is required');
    const value = size(this.sizing.flushInterval(this.uncompressedBytes - this.chatStart, this.estimate));
    if (value === 0) throw new Error('Invalid native backup flush interval');
    return value;
  }

  private async operation(action: () => Promise<void>): Promise<void> {
    if (this.failed || this.finished || this.busy) throw new Error('Backup compression schedule is closed or busy');
    this.busy = true;
    try { await action(); }
    catch (error) { this.failed = true; throw error as Error; }
    finally { this.busy = false; }
  }

  private async endBlock(): Promise<void> {
    const blockBytes = this.uncompressedBytes - this.blockStart;
    if (blockBytes > 0) await this.output.fullFlush();
    if (this.chatStart !== -1) {
      this.largestClosedBlock = Math.max(this.largestClosedBlock, blockBytes);
      this.blockLimit = this.interval();
    }
    this.blockStart = this.uncompressedBytes;
  }

  private async beginChatItems(): Promise<void> {
    if (this.chatStart !== -1) return;
    await this.endBlock();
    this.chatStart = this.uncompressedBytes;
    this.blockLimit = this.interval();
  }

  private async writeBytes(bytes: Uint8Array): Promise<void> {
    let offset = 0;
    while (offset < bytes.length) {
      const room = this.chatStart === -1 ? bytes.length - offset :
        Math.max(1, this.blockLimit - (this.uncompressedBytes - this.blockStart));
      const count = Math.min(bytes.length - offset, room, 1024 * 1024);
      await this.output.write(bytes.subarray(offset, offset + count));
      this.uncompressedBytes = size(this.uncompressedBytes + count);
      offset += count;
      if (this.chatStart !== -1 && this.uncompressedBytes - this.blockStart >= this.blockLimit) {
        // The limit grows with the region, so reaching the old limit alone
        // does not mean the current block should be flushed.
        this.blockLimit = this.interval();
        if (this.uncompressedBytes - this.blockStart >= this.blockLimit) await this.endBlock();
      }
    }
  }

  private async writeDelimited(bytes: Uint8Array): Promise<void> {
    await this.writeBytes(backupFrameLengthPrefix(bytes.length));
    await this.writeBytes(bytes);
  }

  writeHeader(bytes: Uint8Array): Promise<void> {
    return this.operation(async (): Promise<void> => {
      if (this.headerWritten) throw new Error('The backup header was already written');
      await this.writeDelimited(bytes);
      if (this.version === '8.30.0') await this.endBlock();
      this.headerWritten = true;
    });
  }

  writeFrame(bytes: Uint8Array, kind: BackupCompressionFrameKind): Promise<void> {
    return this.operation(async (): Promise<void> => {
      if (!this.headerWritten) throw new Error('Write the backup header first');
      if (this.version === '8.30.0' && kind === 'chatItem') await this.beginChatItems();
      await this.writeDelimited(bytes);
      if (this.version === '8.30.0' && (kind === 'account' || kind === 'recipient')) await this.endBlock();
    });
  }

  async finish(): Promise<void> {
    if (this.finished) return;
    await this.operation(async (): Promise<void> => {
      if (!this.headerWritten) throw new Error('The backup header is missing');
      await this.output.finish();
      this.compressedBytesBeforePadding = size(this.output.compressedBytes);
      if (this.version === '8.30.0') {
        if (this.sizing === null) throw new Error('The release SDK backup sizing is required');
        this.paddingBytes = size(this.sizing.paddingSize(this.largestBlockBytes, this.compressedBytesBeforePadding));
      } else this.paddingBytes = legacyBackupPaddedSize(this.compressedBytesBeforePadding) - this.compressedBytesBeforePadding;
      await this.output.appendPadding(this.paddingBytes);
      this.finished = true;
    });
  }
}
