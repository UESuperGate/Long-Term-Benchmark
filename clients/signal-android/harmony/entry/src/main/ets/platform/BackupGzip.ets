import zlib from '@ohos.zlib';

const MAX_INPUT_BYTES = 1024 * 1024;

// Real OS zlib, with bounded buffers and explicit FULL_FLUSH. The backup
// version's block schedule/padding and authenticated encryption are separate.
export class BackupGzip {
  private zip: zlib.Zip;
  private stream: zlib.ZStream = {};
  private consume: (bytes: Uint8Array) => Promise<void>;
  private outputBytes: number;
  private initialized: boolean = false;
  private active: Promise<void> | null = null;
  private stopped: boolean = false;
  private finished: boolean = false;
  private bytesSinceFlush: number = 0;
  compressedBytes: number = 0;

  private constructor(zip: zlib.Zip, consume: (bytes: Uint8Array) => Promise<void>, outputBytes: number) {
    this.zip = zip; this.consume = consume; this.outputBytes = outputBytes;
  }

  static async create(consume: (bytes: Uint8Array) => Promise<void>, outputBytes: number = 64 * 1024): Promise<BackupGzip> {
    if (!Number.isSafeInteger(outputBytes) || outputBytes < 8 || outputBytes > MAX_INPUT_BYTES) {
      throw new Error('Invalid backup compression buffer size');
    }
    const encoder = new BackupGzip(await zlib.createZip(), consume, outputBytes);
    const status = await encoder.zip.deflateInit2(encoder.stream, -1, 8, 31, 8, 0);
    if (status !== 0) throw new Error('Could not initialize backup gzip');
    encoder.initialized = true;
    return encoder;
  }

  private async release(): Promise<void> {
    if (!this.initialized) return;
    this.initialized = false;
    await this.zip.deflateEnd(this.stream);
  }

  private exclusive(operation: () => Promise<void>): Promise<void> {
    if (this.stopped || this.finished || this.active !== null) {
      return Promise.reject(new Error('Backup gzip is closed or busy'));
    }
    const pending = (async (): Promise<void> => {
      try { await operation(); }
      catch (error) {
        this.stopped = true;
        try { await this.release(); } catch (_) {
          // Preserve the actual operation failure.
        }
        throw error as Error;
      } finally { this.active = null; }
    })();
    this.active = pending;
    return pending;
  }

  private async pump(input: Uint8Array, flush: zlib.CompressFlushMode): Promise<void> {
    let offset = 0;
    while (true) {
      if (this.stopped) throw new Error('Backup compression cancelled');
      const block = input.slice(offset);
      const output = new Uint8Array(this.outputBytes);
      let status = 0;
      let remaining = block.length;
      let available = output.length;
      let snapshot: zlib.ZStream | null = null;
      try {
        // Both buffers are freshly allocated ordinary ArrayBuffers. ArkTS
        // requires their nominal type rather than TS's ArrayBufferLike union.
        this.stream.nextIn = block.buffer as ArrayBuffer;
        this.stream.availableIn = block.length;
        this.stream.nextOut = output.buffer as ArrayBuffer;
        this.stream.availableOut = output.length;
        status = await this.zip.deflate(this.stream, flush);
        // This API returns status separately; it does not mutate the caller's
        // ZStream object. Read the actual counters after every deflate call.
        snapshot = await this.zip.getZStream();
        remaining = snapshot.availableIn ?? -1;
        available = snapshot.availableOut ?? -1;
        this.stream.availableIn = remaining;
        this.stream.availableOut = available;
        this.stream.totalIn = snapshot.totalIn;
        this.stream.totalOut = snapshot.totalOut;
        this.stream.adler = snapshot.adler;
        this.stream.dataType = snapshot.dataType;
        if (remaining < 0 || remaining > block.length || available < 0 || available > output.length ||
          (status !== 0 && status !== 1 && status !== -5)) {
          throw new Error('Invalid native backup compression result');
        }
        const produced = output.length - available;
        const consumed = block.length - remaining;
        offset += consumed;
        if (produced > 0) {
          await this.consume(output.subarray(0, produced));
          this.compressedBytes += produced;
          if (!Number.isSafeInteger(this.compressedBytes)) throw new Error('Backup compressed length overflow');
        }
        if (this.stopped) throw new Error('Backup compression cancelled');
        if (status === 1) {
          if (flush !== zlib.CompressFlushMode.FINISH || offset !== input.length) {
            throw new Error('Unexpected end of backup gzip stream');
          }
          return;
        }
        // A full output buffer is not evidence that FULL_FLUSH completed:
        // drain until a real deflate call underfills the output buffer.
        if (offset === input.length && available > 0 && flush !== zlib.CompressFlushMode.FINISH) return;
        if (consumed === 0 && produced === 0) throw new Error('Backup compression made no progress');
      } finally {
        block.fill(0); output.fill(0);
        if (snapshot !== null) {
          if (snapshot.nextIn !== undefined) new Uint8Array(snapshot.nextIn).fill(0);
          if (snapshot.nextOut !== undefined) new Uint8Array(snapshot.nextOut).fill(0);
        }
      }
    }
  }

  write(bytes: Uint8Array): Promise<void> {
    if (bytes.length > MAX_INPUT_BYTES) return Promise.reject(new Error('Split backup compression input into bounded chunks'));
    return this.exclusive(async (): Promise<void> => {
      if (bytes.length === 0) return;
      const length = bytes.length;
      const owned = bytes.slice();
      try { await this.pump(owned, zlib.CompressFlushMode.NO_FLUSH); }
      finally { owned.fill(0); }
      this.bytesSinceFlush += length;
    });
  }

  fullFlush(): Promise<void> {
    return this.exclusive(async (): Promise<void> => {
      if (this.bytesSinceFlush === 0) return;
      await this.pump(new Uint8Array(0), zlib.CompressFlushMode.FULL_FLUSH);
      this.bytesSinceFlush = 0;
    });
  }

  finish(): Promise<void> {
    return this.exclusive(async (): Promise<void> => {
      await this.pump(new Uint8Array(0), zlib.CompressFlushMode.FINISH);
      this.finished = true;
      await this.release();
    });
  }

  async abort(): Promise<void> {
    this.stopped = true;
    const pending = this.active;
    if (pending !== null) {
      try { await pending; } catch (_) {
        // Cancellation already rejects the owner.
      }
    }
    await this.release();
  }
}
