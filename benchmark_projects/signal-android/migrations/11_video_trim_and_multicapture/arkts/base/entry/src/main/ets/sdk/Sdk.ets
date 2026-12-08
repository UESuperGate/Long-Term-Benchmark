/* Platform leaves of the Signal video trim & multi-capture slice. Do not change this file. */

export interface Cancellable {
  cancel(): void;
}

export interface MainScheduler {
  post(block: () => void): void;
  postDelayed(delayMs: number, block: () => void): Cancellable;
}

export interface BackgroundExecutor {
  execute(block: () => void): void;
}

export interface WallClock {
  currentTimeMillis(): number;
}

export interface BlobStore {
  write(uri: string, data: string): string;
  exists(path: string | null): boolean;
  delete(path: string): void;
}

export class VideoFixtureInfo {
  uri: string;
  durationUs: number;
  sizeBytes: number;
  transcodeRequired: boolean;
  transcodeDurationMs: number;
  workerStalled: boolean;
  unblocksOnForceRelease: boolean;
  workerWedgedOnForceRelease: boolean;
  failEncoding: boolean;
  decoderName: string;
  decodeDelayMs: number;

  constructor(
    uri: string,
    durationUs: number,
    sizeBytes: number,
    transcodeRequired: boolean,
    transcodeDurationMs: number,
    workerStalled: boolean,
    unblocksOnForceRelease: boolean,
    workerWedgedOnForceRelease: boolean,
    failEncoding: boolean,
    decoderName: string,
    decodeDelayMs: number
  ) {
    this.uri = uri;
    this.durationUs = durationUs;
    this.sizeBytes = sizeBytes;
    this.transcodeRequired = transcodeRequired;
    this.transcodeDurationMs = transcodeDurationMs;
    this.workerStalled = workerStalled;
    this.unblocksOnForceRelease = unblocksOnForceRelease;
    this.workerWedgedOnForceRelease = workerWedgedOnForceRelease;
    this.failEncoding = failEncoding;
    this.decoderName = decoderName;
    this.decodeDelayMs = decodeDelayMs;
  }
}

export interface ThumbnailCallback {
  onDurationKnown(durationUs: number): void;
  onThumbnail(index: number, frameToken: string): void;
  onComplete(): void;
  onFailed(): void;
}

export interface MediaDecoder {
  inspectVideo(uri: string): VideoFixtureInfo | null;
  extractThumbnails(uri: string, count: number, resolutionPx: number, callback: ThumbnailCallback): Cancellable;
}

export interface UploadService {
  preUpload(uri: string, recipientId: number | null): string;
  cancelUpload(uri: string): void;
  updateCaptions(captions: Map<string, string | null>): void;
  updateDisplayOrder(urisInOrder: string[]): void;
  deleteAbandonedAttachments(): void;
  commitSend(items: Record<string, Object | null>[], message: string | null, isViewOnce: boolean): void;
}

export interface PlatformUi {
  showSnackbar(message: string, args: Object[]): void;
  showToast(message: string): void;
  emitPlayerCommand(uri: string, type: string, positionUs: number): void;
  closeScreen(): void;
  recordEffect(name: string, fields?: Record<string, Object | null>): void;
}

export interface EnvironmentConfig {
  isCameraFirst: boolean;
  maxSelection: number;
  recipientId: number | null;
  isPreUploadEnabled: boolean;
  isMetered: boolean;
  initialQuality: string;
  videoTranscodeAvailable: boolean;
  standardMaxDurationSec: number;
  highMaxDurationSec: number;
}
