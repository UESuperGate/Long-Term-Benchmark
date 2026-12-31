export enum VideoCodecMode {
  SOFTWARE = 1,
  HARDWARE = 2,
  SURFACE = 0
}

export interface OnPreparedListener {
  onPrepared(): void;
}

export interface OnCompletionListener {
  onCompletion(): void;
}

export interface OnBufferingUpdateListener {
  onBufferingUpdate(percent: number): void;
}

export interface OnSeekCompleteListener {
  onSeekComplete(): void;
}

export interface OnVideoSizeChangedListener {
  onVideoSizeChanged(width: number, height: number, sarNum: number, sarDen: number): void;
}

export interface OnErrorListener {
  onError(what: number, extra: number): void;
}

export interface OnInfoListener {
  onInfo(what: number, extra: number): void;
}

export class IjkMediaPlayer {
  static readonly OPT_CATEGORY_FORMAT: string = '1';
  static readonly OPT_CATEGORY_PLAYER: string = '4';
  private static instance: IjkMediaPlayer | null = null;

  constructor(_context?: Object) {}

  static getInstance(): IjkMediaPlayer {
    if (IjkMediaPlayer.instance === null) {
      IjkMediaPlayer.instance = new IjkMediaPlayer();
    }
    return IjkMediaPlayer.instance;
  }

  setContext(_context: Object, _id?: string): void {}
  native_setup(_arg?: Object): void {}
  setDataSource(_url: string, _headers?: Record<string, string>): void {}
  setOption(_category: string | number, _name: string, _value: string | number): void {}
  setOptionLong(_category: string | number, _name: string, _value: string | number): void {}
  prepareAsync(): void {}
  start(): void {}
  pause(): void {}
  stop(): void {}
  reset(): void {}
  release(_arg?: Object): void {}
  seekTo(_msec: number | string): void {}
  setVolume(_left: string, _right: string): void {}
  setSpeed(_speed: string): void {}
  getSpeed(): number { return 1.0; }
  setLoopCount(_loop: number | boolean): void {}
  setVideoVisible(_visible: boolean): void {}
  setRefreshRateAdaptation(_enabled: boolean): void {}
  getCurrentPosition(): number { return 0; }
  getDuration(): number { return 0; }
  getVideoWidth(): number { return 0; }
  getVideoHeight(): number { return 0; }
  getVideoSarNum(): number { return 1; }
  getVideoSarDen(): number { return 1; }
  getVideoDecoder(): number { return 1; }
  getVideoOutputFramesPerSecond(): number { return 0; }
  getVideoDecodeFramesPerSecond(): number { return 0; }
  getDropFrameRate(): number { return 0; }
  getVideoCachedBytes(): number { return 0; }
  getAudioCachedBytes(): number { return 0; }
  getVideoCachedDuration(): number { return 0; }
  getAudioCachedDuration(): number { return 0; }
  getPlaybackStats(): string { return '{}'; }
  setMessageListener(_listener?: Object): void {}
  setOnPreparedListener(_listener: OnPreparedListener | null): void {}
  setOnCompletionListener(_listener: OnCompletionListener | null): void {}
  setOnBufferingUpdateListener(_listener: OnBufferingUpdateListener | null): void {}
  setOnSeekCompleteListener(_listener: OnSeekCompleteListener | null): void {}
  setOnVideoSizeChangedListener(_listener: OnVideoSizeChangedListener | null): void {}
  setOnErrorListener(_listener: OnErrorListener | null): void {}
  setOnInfoListener(_listener: OnInfoListener | null): void {}
  tdStreamCreate(_totalSize: number, _onReadHead: (offset: number, urgent: boolean) => void): number { return 0; }
  tdStreamUpdate(_id: number, _path: string, _totalSize: number, _ranges: number[] | Int32Array): void {}
  tdStreamClose(_id: number): void {}
}
