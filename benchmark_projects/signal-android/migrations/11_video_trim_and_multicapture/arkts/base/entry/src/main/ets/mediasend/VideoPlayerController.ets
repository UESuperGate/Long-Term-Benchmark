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
}

/** v8.30.3 VideoPlayer: lacks setTruePlaybackPosition and VideoPlayerCommand bus. */
export class VideoPlayer {
  uri: string | null = null;
  isPlaying: boolean = false;
  playbackPositionMs: number = 0;
  clippedStartUs: number | null = null;
  clippedEndUs: number | null = null;

  load(uri: string): void {
    this.uri = uri;
    this.playbackPositionMs = 0;
    this.clippedStartUs = null;
    this.clippedEndUs = null;
    this.isPlaying = false;
  }

  clip(fromUs: number, toUs: number, playWhenReady: boolean): void {
    this.clippedStartUs = fromUs;
    this.clippedEndUs = toUs;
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

  onTrimUpdated(data: VideoTrimData, editingComplete: boolean): void {
    this.pause();
    if (editingComplete && data.isDurationEdited) {
      this.clip(data.startTimeUs, data.endTimeUs, false);
    } else {
      this.removeClip(false);
    }
    this.playbackPositionMs = Math.floor((editingComplete ? data.startTimeUs : data.endTimeUs) / 1000);
  }
}
