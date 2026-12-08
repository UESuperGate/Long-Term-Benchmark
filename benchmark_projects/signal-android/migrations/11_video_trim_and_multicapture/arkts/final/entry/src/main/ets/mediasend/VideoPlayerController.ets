import { AppDependencies } from '../dependencies/AppDependencies';

export class VideoTrimData {
  isDurationEdited: boolean;
  totalInputDurationUs: number;
  startTimeUs: number;
  endTimeUs: number;
  isMuted: boolean;

  constructor(
    isDurationEdited: boolean = false,
    totalInputDurationUs: number = 0,
    startTimeUs: number = 0,
    endTimeUs: number = 0,
    isMuted: boolean = false
  ) {
    this.isDurationEdited = isDurationEdited;
    this.totalInputDurationUs = totalInputDurationUs;
    this.startTimeUs = startTimeUs;
    this.endTimeUs = endTimeUs;
    this.isMuted = isMuted;
  }

  get durationUs(): number {
    return Math.max(0, this.endTimeUs - this.startTimeUs);
  }

  copyWith(
    isDurationEdited: boolean = this.isDurationEdited,
    totalInputDurationUs: number = this.totalInputDurationUs,
    startTimeUs: number = this.startTimeUs,
    endTimeUs: number = this.endTimeUs,
    isMuted: boolean = this.isMuted
  ): VideoTrimData {
    return new VideoTrimData(isDurationEdited, totalInputDurationUs, startTimeUs, endTimeUs, isMuted);
  }
}

export function formatDurationAsClock(durationUs: number): string {
  const totalSec = Math.max(0, Math.floor(durationUs / 1000000));
  const hours = Math.floor(totalSec / 3600);
  const minutes = Math.floor((totalSec % 3600) / 60);
  const seconds = totalSec % 60;
  const pad2 = (n: number): string => (n < 10 ? `0${n}` : `${n}`);
  if (hours > 0) {
    return `${hours}:${pad2(minutes)}:${pad2(seconds)}`;
  }
  return `${minutes}:${pad2(seconds)}`;
}

export function formatBytesUnitString(bytes: number): string {
  if (bytes >= 1000000) {
    return `${(bytes / 1000000.0).toFixed(1)} MB`;
  }
  if (bytes >= 1000) {
    return `${Math.round(bytes / 1000.0)} KB`;
  }
  return `${bytes} B`;
}

export class VideoEditorCommand {
  type: string;
  positionUs: number;

  constructor(type: string, positionUs: number) {
    this.type = type;
    this.positionUs = positionUs;
  }
}

export class VideoEditorViewModel {
  sendCommand(uri: string, command: VideoEditorCommand, player: VideoPlayer): void {
    AppDependencies.platformUi.emitPlayerCommand(uri, command.type, command.positionUs);
    if (player.uri === uri) {
      player.pause();
      player.setTruePlaybackPosition(Math.floor(command.positionUs / 1000));
    }
  }
}

/** v8.32.0 VideoPlayer with setTruePlaybackPosition and clip looping. */
export class VideoPlayer {
  uri: string | null = null;
  isPlaying: boolean = false;
  private playerPositionMs: number = 0;
  clippedStartUs: number | null = null;
  clippedEndUs: number | null = null;

  get truePlaybackPositionMs(): number {
    const base = this.clippedStartUs !== null ? Math.round(this.clippedStartUs / 1000.0) : 0;
    return base + this.playerPositionMs;
  }

  load(uri: string): void {
    if (this.uri === uri) {
      return;
    }
    this.uri = uri;
    this.playerPositionMs = 0;
    this.clippedStartUs = null;
    this.clippedEndUs = null;
    this.isPlaying = false;
  }

  clip(fromUs: number, toUs: number, playWhenReady: boolean): void {
    const startChanged = this.clippedStartUs !== fromUs || this.clippedEndUs !== toUs;
    this.clippedStartUs = fromUs;
    this.clippedEndUs = toUs;
    if (startChanged) {
      this.playerPositionMs = 0;
    }
    this.isPlaying = playWhenReady;
  }

  removeClip(playWhenReady: boolean): void {
    this.clippedStartUs = null;
    this.clippedEndUs = null;
    this.isPlaying = playWhenReady;
  }

  pause(): void {
    this.isPlaying = false;
  }

  setPlaybackPosition(positionMs: number): void {
    this.playerPositionMs = Math.max(0, positionMs);
  }

  setTruePlaybackPosition(positionMs: number): void {
    const clipOffsetMs = this.clippedStartUs !== null ? Math.round(this.clippedStartUs / 1000.0) : 0;
    this.setPlaybackPosition(Math.max(0, positionMs - clipOffsetMs));
  }

  onTrimUpdated(data: VideoTrimData, editingComplete: boolean): void {
    this.pause();
    if (!editingComplete) {
      this.removeClip(false);
      this.setTruePlaybackPosition(Math.floor(data.endTimeUs / 1000));
    } else {
      if (data.isDurationEdited) {
        this.clip(data.startTimeUs, data.endTimeUs, false);
      } else {
        this.removeClip(false);
      }
      this.setTruePlaybackPosition(Math.floor(data.startTimeUs / 1000));
    }
  }

  loopTick(deltaMs: number): number {
    this.isPlaying = true;
    const startMs = this.clippedStartUs !== null ? Math.floor(this.clippedStartUs / 1000) : 0;
    const endMs = this.clippedEndUs !== null ? Math.floor(this.clippedEndUs / 1000) : null;
    if (endMs !== null && endMs > startMs) {
      const span = endMs - startMs;
      this.playerPositionMs = (this.playerPositionMs + deltaMs) % span;
    } else {
      this.playerPositionMs += deltaMs;
    }
    return this.truePlaybackPositionMs * 1000;
  }
}
