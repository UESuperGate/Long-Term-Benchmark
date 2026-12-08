import { AppDependencies } from '../dependencies/AppDependencies';
import { Cancellable } from '../sdk/Sdk';

export class EncodingException extends Error {
  decoderName: string | null;

  constructor(message: string, decoderName: string | null = null) {
    super(message);
    this.name = 'EncodingException';
    this.decoderName = decoderName;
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

/** v8.30.3 MediaConverter: no watchdog, cancelation signal, or TranscodeAbortedException. */
export class MediaConverter {
  snapshot: TranscodeStateSnapshot = new TranscodeStateSnapshot();
  private pendingTask: Cancellable | null = null;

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

    if (info.workerStalled) {
      return;
    }

    if (info.failEncoding) {
      this.pendingTask = AppDependencies.mainScheduler.postDelayed(info.transcodeDurationMs, (): void => {
        AppDependencies.platformUi.recordEffect('transcodeFailed', { 'uri': uri });
        AppDependencies.platformUi.recordEffect('tempFileDeleted', { 'uri': uri });
        this.snapshot = new TranscodeStateSnapshot('failed', null, false, false, 0, uri);
        onError(new EncodingException('Encoding failed', info.decoderName));
      });
      return;
    }

    this.pendingTask = AppDependencies.mainScheduler.postDelayed(info.transcodeDurationMs, (): void => {
      AppDependencies.platformUi.recordEffect('transcodeComplete', { 'uri': uri });
      this.snapshot = new TranscodeStateSnapshot('succeeded', null, false, false, 100, uri);
      onComplete();
    });
  }

  abortRequested(): void {
    // v8.30.3 has no cancelation signal or watchdog abort.
  }
}
