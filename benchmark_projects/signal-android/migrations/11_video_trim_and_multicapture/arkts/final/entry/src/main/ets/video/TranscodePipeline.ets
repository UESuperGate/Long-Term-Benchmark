import { AppDependencies } from '../dependencies/AppDependencies';
import { Cancellable } from '../sdk/Sdk';

export interface TranscoderCancelationSignal {
  isCanceled(): boolean;
}

class SignalHolder implements TranscoderCancelationSignal {
  private fn: () => boolean;
  constructor(fn: () => boolean) { this.fn = fn; }
  isCanceled(): boolean { return this.fn(); }
}

export class EncodingException extends Error {
  decoderName: string | null;

  constructor(message: string, decoderName: string | null = null) {
    super(message);
    this.name = 'EncodingException';
    this.decoderName = decoderName;
  }
}

export class TranscodeAbortedException extends EncodingException {
  constructor(message: string) {
    super(message, null);
    this.name = 'TranscodeAbortedException';
  }
}

export class TranscodeStateSnapshot {
  status: string;
  abortReason: string | null;
  forceReleased: boolean;
  abandonedWorker: boolean;
  progressPercent: number;
  activeUri: string | null;

  constructor(
    status: string = 'idle',
    abortReason: string | null = null,
    forceReleased: boolean = false,
    abandonedWorker: boolean = false,
    progressPercent: number = 0,
    activeUri: string | null = null
  ) {
    this.status = status;
    this.abortReason = abortReason;
    this.forceReleased = forceReleased;
    this.abandonedWorker = abandonedWorker;
    this.progressPercent = progressPercent;
    this.activeUri = activeUri;
  }
}

export class VideoTrackConverter {
  private uri: string;
  private unblocksOnForceRelease: boolean;
  released: boolean = false;

  constructor(uri: string, unblocksOnForceRelease: boolean) {
    this.uri = uri;
    this.unblocksOnForceRelease = unblocksOnForceRelease;
  }

  forceRelease(): boolean {
    this.released = true;
    AppDependencies.platformUi.recordEffect('transcodeForceRelease', { 'uri': this.uri });
    return this.unblocksOnForceRelease;
  }
}

/**
 * v8.32.0 MediaConverter with watchdog polling (1s), stall timeout (30s), abort grace (5s),
 * VideoTrackConverter.forceRelease, and TranscodeAbortedException.
 */
export class MediaConverter {
  static readonly WATCHDOG_POLL_MS: number = 1000;
  static readonly STALL_TIMEOUT_MS: number = 30000;
  static readonly ABORT_GRACE_MS: number = 5000;

  snapshot: TranscodeStateSnapshot = new TranscodeStateSnapshot();
  private cancelationSignal: TranscoderCancelationSignal | null = null;
  private watchdogTask: Cancellable | null = null;
  private workerTask: Cancellable | null = null;

  setCancelationSignal(signal: TranscoderCancelationSignal | null): void {
    this.cancelationSignal = signal;
  }

  convert(
    uri: string,
    onComplete: () => void,
    onError: (err: EncodingException) => void
  ): void {
    const info = AppDependencies.mediaDecoder.inspectVideo(uri);
    if (info === null) {
      this.snapshot = new TranscodeStateSnapshot('failed', null, false, false, 0, uri);
      onError(new EncodingException('Missing video source'));
      return;
    }

    AppDependencies.platformUi.recordEffect('transcodeStart', { 'uri': uri });
    this.snapshot = new TranscodeStateSnapshot('running', null, false, false, 0, uri);

    const clock = AppDependencies.clock;
    const startTime = clock.currentTimeMillis();
    let lastProgressTime = startTime;
    let abortReason: string | null = null;
    let cancelTime = 0;
    let forceReleaseTime = 0;
    let forceReleased = false;
    let finished = false;
    const videoConverter = new VideoTrackConverter(uri, info.unblocksOnForceRelease);

    const stopTasks = (): void => {
      finished = true;
      if (this.watchdogTask !== null) {
        this.watchdogTask.cancel();
      }
      if (this.workerTask !== null) {
        this.workerTask.cancel();
      }
    };

    const failWithAbort = (reason: string, abandoned: boolean): void => {
      stopTasks();
      AppDependencies.platformUi.recordEffect('transcodeAborted', { 'uri': uri, 'reason': reason });
      AppDependencies.platformUi.recordEffect('tempFileDeleted', { 'uri': uri });
      this.snapshot = new TranscodeStateSnapshot(
        'aborted',
        reason,
        forceReleased,
        abandoned,
        this.snapshot.progressPercent,
        uri
      );
      onError(new TranscodeAbortedException(`Transcode aborted: ${reason}`));
    };

    if (!info.workerStalled) {
      this.workerTask = AppDependencies.mainScheduler.postDelayed(info.transcodeDurationMs, (): void => {
        if (finished) {
          return;
        }
        lastProgressTime = clock.currentTimeMillis();
        if (abortReason !== null) {
          failWithAbort(abortReason, false);
        } else if (info.failEncoding) {
          stopTasks();
          AppDependencies.platformUi.recordEffect('transcodeFailed', { 'uri': uri });
          AppDependencies.platformUi.recordEffect('tempFileDeleted', { 'uri': uri });
          this.snapshot = new TranscodeStateSnapshot('failed', null, false, false, 0, uri);
          onError(new EncodingException('Encoding failed', info.decoderName));
        } else {
          stopTasks();
          AppDependencies.platformUi.recordEffect('transcodeComplete', { 'uri': uri });
          this.snapshot = new TranscodeStateSnapshot('succeeded', null, false, false, 100, uri);
          onComplete();
        }
      });
    }

    const schedulePoll = (): void => {
      if (finished) {
        return;
      }
      this.watchdogTask = AppDependencies.mainScheduler.postDelayed(MediaConverter.WATCHDOG_POLL_MS, (): void => {
        if (finished) {
          return;
        }
        const now = clock.currentTimeMillis();

        if (forceReleaseTime > 0) {
          if (now - forceReleaseTime > MediaConverter.ABORT_GRACE_MS) {
            failWithAbort(`${abortReason ?? 'stalled'} (worker abandoned)`, true);
            return;
          }
          schedulePoll();
          return;
        }

        if (cancelTime > 0) {
          if (!info.workerStalled && abortReason !== null) {
            failWithAbort(abortReason, false);
            return;
          }
          if (now - cancelTime > MediaConverter.ABORT_GRACE_MS) {
            forceReleaseTime = now;
            forceReleased = true;
            const unblocked = videoConverter.forceRelease();
            if (unblocked && !info.workerWedgedOnForceRelease) {
              failWithAbort(abortReason !== null ? abortReason : 'cancelled', false);
              return;
            }
          }
          schedulePoll();
          return;
        }

        const stallDuration = now - lastProgressTime;
        if (this.cancelationSignal !== null && this.cancelationSignal.isCanceled()) {
          abortReason = 'cancelled';
          cancelTime = now;
          if (!info.workerStalled) {
            failWithAbort('cancelled', false);
            return;
          }
        } else if (stallDuration > MediaConverter.STALL_TIMEOUT_MS) {
          abortReason = `no progress for ${stallDuration}ms`;
          forceReleaseTime = now;
          forceReleased = true;
          const unblocked = videoConverter.forceRelease();
          if (unblocked && !info.workerWedgedOnForceRelease) {
            failWithAbort(abortReason, false);
            return;
          }
        }

        schedulePoll();
      });
    };

    schedulePoll();
  }
}

export class StreamingTranscoder {
  private converter: MediaConverter = new MediaConverter();
  private cancelled: boolean = false;
  skippedSnapshot: TranscodeStateSnapshot | null = null;

  transcode(
    uri: string,
    onComplete: () => void,
    onError: (err: EncodingException) => void
  ): void {
    this.cancelled = false;
    this.skippedSnapshot = null;
    this.converter.setCancelationSignal(new SignalHolder((): boolean => this.cancelled));
    this.converter.convert(uri, onComplete, onError);
  }

  abort(): void {
    this.cancelled = true;
  }

  markSkipped(uri: string): void {
    this.skippedSnapshot = new TranscodeStateSnapshot('skipped', null, false, false, 0, uri);
  }

  get currentSnapshot(): TranscodeStateSnapshot {
    return this.skippedSnapshot !== null ? this.skippedSnapshot : this.converter.snapshot;
  }
}
