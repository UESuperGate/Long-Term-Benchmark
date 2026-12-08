/* Fixture-backed implementations of sdk leaves for ArkTS. Do not change this file. */
import {
  BackgroundExecutor,
  BlobStore,
  Cancellable,
  EnvironmentConfig,
  MainScheduler,
  MediaDecoder,
  PlatformUi,
  ThumbnailCallback,
  UploadService,
  VideoFixtureInfo,
  WallClock
} from '../../sdk/Sdk';

export class EffectLog {
  rows: Record<string, Object | null>[] = [];

  emit(row: Record<string, Object | null>): void {
    this.rows.push(row);
  }

  emitNamed(name: string, fields?: Record<string, Object | null>): void {
    const out: Record<string, Object | null> = { 'name': name };
    if (fields !== undefined) {
      const keys = Object.keys(fields);
      for (let i = 0; i < keys.length; i++) {
        const k = keys[i];
        out[k] = fields[k];
      }
    }
    this.rows.push(out);
  }

  clear(): void {
    this.rows = [];
  }
}

class ClockTask {
  time: number;
  seq: number;
  block: () => void;
  cancelled: boolean = false;

  constructor(time: number, seq: number, block: () => void) {
    this.time = time;
    this.seq = seq;
    this.block = block;
  }
}

class TaskCancellable implements Cancellable {
  private task: ClockTask;
  constructor(task: ClockTask) { this.task = task; }
  cancel(): void { this.task.cancelled = true; }
}

class NoopCancellable implements Cancellable {
  cancel(): void {}
}

class DecodeCancellable implements Cancellable {
  private onCancel: () => void;
  constructor(onCancel: () => void) { this.onCancel = onCancel; }
  cancel(): void { this.onCancel(); }
}

export class FixtureClock implements MainScheduler, WallClock {
  now: number = 1000000;
  private seq: number = 0;
  private tasks: ClockTask[] = [];

  currentTimeMillis(): number {
    return this.now;
  }

  post(block: () => void): void {
    this.postDelayed(0, block);
  }

  postDelayed(delayMs: number, block: () => void): Cancellable {
    this.seq += 1;
    const task = new ClockTask(this.now + delayMs, this.seq, block);
    this.tasks.push(task);
    return new TaskCancellable(task);
  }

  advance(ms: number): void {
    const target = this.now + ms;
    while (true) {
      let bestIdx = -1;
      for (let i = 0; i < this.tasks.length; i++) {
        const t = this.tasks[i];
        if (t.cancelled || t.time > target) {
          continue;
        }
        if (bestIdx < 0) {
          bestIdx = i;
        } else {
          const cur = this.tasks[bestIdx];
          if (t.time < cur.time || (t.time === cur.time && t.seq < cur.seq)) {
            bestIdx = i;
          }
        }
      }
      if (bestIdx < 0) {
        break;
      }
      const next = this.tasks.splice(bestIdx, 1)[0];
      if (next.time > this.now) {
        this.now = next.time;
      }
      next.block();
    }
    this.now = target;
    this.tasks = this.tasks.filter((t: ClockTask) => !t.cancelled);
  }

  drainDue(): void {
    while (true) {
      let bestIdx = -1;
      for (let i = 0; i < this.tasks.length; i++) {
        const t = this.tasks[i];
        if (t.cancelled || t.time > this.now) {
          continue;
        }
        if (bestIdx < 0) {
          bestIdx = i;
        } else {
          const cur = this.tasks[bestIdx];
          if (t.time < cur.time || (t.time === cur.time && t.seq < cur.seq)) {
            bestIdx = i;
          }
        }
      }
      if (bestIdx < 0) {
        break;
      }
      const next = this.tasks.splice(bestIdx, 1)[0];
      next.block();
    }
    this.tasks = this.tasks.filter((t: ClockTask) => !t.cancelled);
  }
}

export class FixtureExecutor implements BackgroundExecutor {
  private queue: (() => void)[] = [];

  execute(block: () => void): void {
    this.queue.push(block);
  }

  drain(): boolean {
    if (this.queue.length === 0) {
      return false;
    }
    while (this.queue.length > 0) {
      const fn = this.queue.shift();
      if (fn !== undefined) {
        fn();
      }
    }
    return true;
  }
}

export class FixtureBlobStore implements BlobStore {
  private files: Map<string, string> = new Map<string, string>();
  private log: EffectLog;

  constructor(given: Record<string, Object>, log: EffectLog) {
    this.log = log;
    const rawBlobs = given['blobs'];
    if (rawBlobs !== undefined && rawBlobs !== null && typeof rawBlobs === 'object') {
      const blobs = rawBlobs as Record<string, Object>;
      const keys = Object.keys(blobs);
      for (let i = 0; i < keys.length; i++) {
        const k = keys[i];
        this.files.set(k, String(blobs[k]));
      }
    }
  }

  write(uri: string, data: string): string {
    this.files.set(uri, data);
    this.log.emit({ 'name': 'blobWrite', 'path': uri });
    return uri;
  }

  exists(path: string | null): boolean {
    return path !== null && this.files.has(path);
  }

  delete(path: string): void {
    if (this.files.delete(path)) {
      this.log.emit({ 'name': 'blobDelete', 'path': path });
    }
  }
}

function readNum(obj: Record<string, Object>, key: string, fallback: number): number {
  const v = obj[key];
  return typeof v === 'number' ? v : fallback;
}

function readBool(obj: Record<string, Object>, key: string, fallback: boolean): boolean {
  const v = obj[key];
  return typeof v === 'boolean' ? v : fallback;
}

function readStr(obj: Record<string, Object>, key: string, fallback: string): string {
  const v = obj[key];
  return typeof v === 'string' ? v : fallback;
}

export class FixtureMediaDecoder implements MediaDecoder {
  private videos: Map<string, VideoFixtureInfo> = new Map<string, VideoFixtureInfo>();
  private scheduler: MainScheduler;
  private log: EffectLog;

  constructor(given: Record<string, Object>, scheduler: MainScheduler, log: EffectLog) {
    this.scheduler = scheduler;
    this.log = log;
    const rawVideos = given['videos'];
    if (rawVideos !== undefined && rawVideos !== null && typeof rawVideos === 'object') {
      const vids = rawVideos as Record<string, Object>;
      const keys = Object.keys(vids);
      for (let i = 0; i < keys.length; i++) {
        const uri = keys[i];
        const v = vids[uri] as Record<string, Object>;
        this.videos.set(
          uri,
          new VideoFixtureInfo(
            uri,
            readNum(v, 'durationUs', 10000000),
            readNum(v, 'sizeBytes', 4000000),
            readBool(v, 'transcodeRequired', true),
            readNum(v, 'transcodeDurationMs', 1500),
            readBool(v, 'workerStalled', false),
            readBool(v, 'unblocksOnForceRelease', true),
            readBool(v, 'workerWedgedOnForceRelease', false),
            readBool(v, 'failEncoding', false),
            readStr(v, 'decoderName', 'OMX.qcom.video.decoder.avc'),
            readNum(v, 'decodeDelayMs', 0)
          )
        );
      }
    }
  }

  inspectVideo(uri: string): VideoFixtureInfo | null {
    const found = this.videos.get(uri);
    return found !== undefined ? found : null;
  }

  extractThumbnails(uri: string, count: number, resolutionPx: number, callback: ThumbnailCallback): Cancellable {
    const info = this.inspectVideo(uri);
    if (info === null) {
      callback.onFailed();
      return new NoopCancellable();
    }
    this.log.emit({ 'name': 'thumbnailDecode', 'uri': uri, 'count': count });
    let cancelled = false;
    const emitAll = (): void => {
      if (cancelled) {
        return;
      }
      callback.onDurationKnown(info.durationUs);
      for (let i = 0; i < count; i++) {
        if (cancelled) {
          break;
        }
        callback.onThumbnail(i, `frame:${uri}:${i}:${resolutionPx}`);
      }
      if (!cancelled) {
        callback.onComplete();
      }
    };
    if (info.decodeDelayMs > 0) {
      const handle = this.scheduler.postDelayed(info.decodeDelayMs, emitAll);
      return new DecodeCancellable((): void => {
        cancelled = true;
        handle.cancel();
      });
    }
    emitAll();
    return new DecodeCancellable((): void => {
      cancelled = true;
    });
  }
}

export class FixtureUploadService implements UploadService {
  private active: Set<string> = new Set<string>();
  private log: EffectLog;

  constructor(log: EffectLog) {
    this.log = log;
  }

  preUpload(uri: string, recipientId: number | null): string {
    this.active.add(uri);
    this.log.emit({ 'name': 'preUploadStart', 'uri': uri });
    return `att:${uri}`;
  }

  cancelUpload(uri: string): void {
    if (this.active.delete(uri)) {
      this.log.emit({ 'name': 'preUploadCancel', 'uri': uri });
    }
  }

  updateCaptions(captions: Map<string, string | null>): void {}

  updateDisplayOrder(urisInOrder: string[]): void {}

  deleteAbandonedAttachments(): void {
    this.log.emit({ 'name': 'deleteAbandonedAttachments' });
  }

  commitSend(items: Record<string, Object | null>[], message: string | null, isViewOnce: boolean): void {
    this.log.emit({
      'name': 'sendCommitted',
      'items': items,
      'message': message,
      'isViewOnce': isViewOnce
    });
  }
}

export class FixturePlatformUi implements PlatformUi {
  private log: EffectLog;

  constructor(log: EffectLog) {
    this.log = log;
  }

  showSnackbar(message: string, args: Object[]): void {
    this.log.emit({ 'name': 'snackbar', 'message': message, 'args': args });
  }

  showToast(message: string): void {
    this.log.emit({ 'name': 'toast', 'message': message });
  }

  emitPlayerCommand(uri: string, type: string, positionUs: number): void {
    this.log.emit({ 'name': 'playerCommand', 'uri': uri, 'type': type, 'positionUs': positionUs });
  }

  closeScreen(): void {
    this.log.emit({ 'name': 'closeScreen' });
  }

  recordEffect(name: string, fields?: Record<string, Object | null>): void {
    this.log.emitNamed(name, fields);
  }
}

export class FixtureEnvironmentConfig implements EnvironmentConfig {
  isCameraFirst: boolean;
  maxSelection: number;
  recipientId: number | null;
  isPreUploadEnabled: boolean;
  isMetered: boolean;
  initialQuality: string;
  videoTranscodeAvailable: boolean;
  standardMaxDurationSec: number;
  highMaxDurationSec: number;

  constructor(given: Record<string, Object>) {
    this.isCameraFirst = readBool(given, 'isCameraFirst', false);
    this.maxSelection = readNum(given, 'maxSelection', 32);
    const rec = given['recipientId'];
    this.recipientId = typeof rec === 'number' ? rec : null;
    this.isPreUploadEnabled = readBool(given, 'isPreUploadEnabled', false);
    this.isMetered = readBool(given, 'isMetered', false);
    this.initialQuality = readStr(given, 'sentMediaQuality', 'STANDARD');
    this.videoTranscodeAvailable = readBool(given, 'videoTranscodeAvailable', true);
    this.standardMaxDurationSec = readNum(given, 'standardMaxDurationSec', 900);
    this.highMaxDurationSec = readNum(given, 'highMaxDurationSec', 360);
  }
}
