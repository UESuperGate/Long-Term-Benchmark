// Length framing from the pinned Android EncryptedBackupReader/Writer.
// Authentication and semantic validation belong to libsignal, before import.
export const MAX_BACKUP_FRAME_BYTES = 25 * 1024 * 1024;

export function backupFrameLengthPrefix(length: number): Uint8Array {
  if (!Number.isSafeInteger(length) || length < 0 || length > MAX_BACKUP_FRAME_BYTES) {
    throw new Error('Backup frame exceeds the supported limit');
  }
  const bytes: number[] = [];
  while (length >= 128) { bytes.push(length % 128 + 128); length = Math.floor(length / 128); }
  bytes.push(length);
  return Uint8Array.from(bytes);
}

// The consumer owns bytes only until its promise settles. Copy decoded data
// that must outlive that call; raw plaintext frame buffers are then cleared.
export class BackupFrameStream {
  private frame: Uint8Array | null = null;
  private position: number = 0;
  private length: number = 0;
  private prefixBytes: number = 0;
  private factor: number = 1;
  private frames: number = 0;
  private active: boolean = false;
  private ended: boolean = false;
  private failed: boolean = false;
  private consume: (header: boolean, bytes: Uint8Array) => Promise<void>;

  constructor(consume: (header: boolean, bytes: Uint8Array) => Promise<void>) { this.consume = consume; }

  private async emit(): Promise<void> {
    const bytes = this.frame;
    if (bytes === null) throw new Error('No complete backup frame');
    try { await this.consume(this.frames === 0, bytes); ++this.frames; }
    finally { bytes.fill(0); this.frame = null; this.position = 0; }
  }

  async push(chunk: Uint8Array): Promise<void> {
    if (this.active) throw new Error('Wait for the previous backup chunk');
    if (this.ended || this.failed) throw new Error('The backup frame stream is closed');
    this.active = true;
    try {
      let offset = 0;
      while (offset < chunk.length) {
        if (this.frame === null) {
          const byte = chunk[offset++];
          this.length += (byte % 128) * this.factor;
          ++this.prefixBytes;
          if (this.length > MAX_BACKUP_FRAME_BYTES || this.prefixBytes > 5) {
            throw new Error('Backup frame exceeds the supported limit');
          }
          if (byte >= 128) { this.factor *= 128; continue; }
          this.frame = new Uint8Array(this.length);
          this.length = 0; this.factor = 1; this.prefixBytes = 0;
          if (this.frame.length === 0) await this.emit();
        } else {
          const count = Math.min(chunk.length - offset, this.frame.length - this.position);
          this.frame.set(chunk.subarray(offset, offset + count), this.position);
          offset += count; this.position += count;
          if (this.position === this.frame.length) await this.emit();
        }
      }
    } catch (error) {
      this.failed = true;
      if (this.frame !== null) this.frame.fill(0);
      this.frame = null;
      throw error as Error;
    } finally { this.active = false; }
  }

  finish(): number {
    if (this.active) throw new Error('Wait for the previous backup chunk');
    if (this.failed) throw new Error('The backup frame stream failed');
    if (this.ended) return this.frames;
    this.ended = true;
    if (this.frame !== null || this.prefixBytes !== 0) {
      if (this.frame !== null) this.frame.fill(0);
      this.frame = null; this.failed = true;
      throw new Error('Truncated validated backup frame stream');
    }
    return this.frames;
  }
}
