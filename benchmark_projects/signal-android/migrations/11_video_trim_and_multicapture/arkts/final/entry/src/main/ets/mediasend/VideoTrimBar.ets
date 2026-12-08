import { AppDependencies } from '../dependencies/AppDependencies';
import { Cancellable, ThumbnailCallback } from '../sdk/Sdk';
import { VideoTrimData, formatDurationAsClock } from './VideoPlayerController';

export enum TrimDragTarget {
  START = 'START',
  END = 'END',
  PLAYHEAD = 'PLAYHEAD'
}

export class VideoTrimBarPreview {
  durationUs: number | null;
  thumbnails: (string | null)[];
  playheadUs: number | null;

  constructor(
    durationUs: number | null = null,
    thumbnails: (string | null)[] = [],
    playheadUs: number | null = null
  ) {
    this.durationUs = durationUs;
    this.thumbnails = thumbnails;
    this.playheadUs = playheadUs;
  }
}

export class VideoTrimTooltipState {
  visible: boolean;
  handle: TrimDragTarget | null;
  formattedTime: string | null;
  trimmedDurationFormatted: string | null;
  handleCenterX: number | null;

  constructor(
    visible: boolean,
    handle: TrimDragTarget | null,
    formattedTime: string | null,
    trimmedDurationFormatted: string | null,
    handleCenterX: number | null
  ) {
    this.visible = visible;
    this.handle = handle;
    this.formattedTime = formattedTime;
    this.trimmedDurationFormatted = trimmedDurationFormatted;
    this.handleCenterX = handleCenterX;
  }
}

export class VideoTrimBarState {
  source: string | null;
  durationUs: number | null;
  startUs: number;
  endUs: number;
  playheadUs: number;
  maxRangeUs: number | null;
  thumbnails: (string | null)[];
  activeDrag: TrimDragTarget | null;
  pressedHandle: TrimDragTarget | null;
  lastPressedHandle: TrimDragTarget | null;

  constructor(
    source: string | null = null,
    durationUs: number | null = null,
    startUs: number = 0,
    endUs: number = 0,
    playheadUs: number = 0,
    maxRangeUs: number | null = null,
    thumbnails: (string | null)[] = [],
    activeDrag: TrimDragTarget | null = null,
    pressedHandle: TrimDragTarget | null = null,
    lastPressedHandle: TrimDragTarget | null = null
  ) {
    this.source = source;
    this.durationUs = durationUs;
    this.startUs = startUs;
    this.endUs = endUs;
    this.playheadUs = playheadUs;
    this.maxRangeUs = maxRangeUs;
    this.thumbnails = thumbnails;
    this.activeDrag = activeDrag;
    this.pressedHandle = pressedHandle;
    this.lastPressedHandle = lastPressedHandle;
  }

  get isTrimmed(): boolean {
    return this.durationUs !== null && (this.startUs > 0 || this.endUs < this.durationUs);
  }

  get isDragging(): boolean {
    return this.activeDrag !== null;
  }

  tooltipState(barWidthPx: number): VideoTrimTooltipState {
    const dur = this.durationUs;
    const trimmedFormatted = dur !== null ? formatDurationAsClock(Math.max(0, this.endUs - this.startUs)) : null;
    const activeHandle = this.pressedHandle;
    if (dur === null || activeHandle === null || activeHandle === TrimDragTarget.PLAYHEAD) {
      return new VideoTrimTooltipState(false, null, null, trimmedFormatted, null);
    }
    const positionUs = activeHandle === TrimDragTarget.START ? this.startUs : this.endUs;
    let centerX: number | null = null;
    if (barWidthPx > 0) {
      const geometry = new VideoTrimBarGeometry(barWidthPx, 1.0);
      centerX = activeHandle === TrimDragTarget.START
        ? geometry.startHandleCenter(geometry.xFor(positionUs, dur))
        : geometry.endHandleCenter(geometry.xFor(positionUs, dur));
    }
    return new VideoTrimTooltipState(
      true,
      activeHandle,
      formatDurationAsClock(positionUs),
      trimmedFormatted,
      centerX
    );
  }
}

export class VideoTrimBarGeometry {
  static readonly STRIP_INSET_DP: number = 20;
  static readonly STRIP_TOP_DP: number = 8;
  static readonly STRIP_HEIGHT_DP: number = 40;
  static readonly HANDLE_OFFSET_DP: number = 10;
  static readonly TOUCH_RADIUS_DP: number = 24;

  width: number;
  stripInset: number;
  stripLeft: number;
  stripTop: number;
  stripRight: number;
  stripHeight: number;
  stripWidth: number;
  private handleOffset: number;
  private touchRadius: number;

  constructor(width: number, density: number = 1.0) {
    this.width = width;
    this.stripInset = VideoTrimBarGeometry.STRIP_INSET_DP * density;
    this.stripLeft = this.stripInset;
    this.stripTop = VideoTrimBarGeometry.STRIP_TOP_DP * density;
    this.stripRight = Math.max(width - this.stripInset, this.stripInset);
    this.stripHeight = VideoTrimBarGeometry.STRIP_HEIGHT_DP * density;
    this.stripWidth = Math.max(this.stripRight - this.stripLeft, 0);
    this.handleOffset = VideoTrimBarGeometry.HANDLE_OFFSET_DP * density;
    this.touchRadius = VideoTrimBarGeometry.TOUCH_RADIUS_DP * density;
  }

  xFor(positionUs: number, durationUs: number): number {
    if (durationUs <= 0) {
      return this.stripLeft;
    }
    const ratio = Math.max(0, Math.min(1, positionUs / durationUs));
    return this.stripLeft + this.stripWidth * ratio;
  }

  positionFor(x: number, durationUs: number): number {
    if (this.stripWidth <= 0) {
      return 0;
    }
    const ratio = Math.max(0, Math.min(1, (x - this.stripLeft) / this.stripWidth));
    return Math.round(ratio * durationUs);
  }

  durationFor(distance: number, durationUs: number): number {
    if (this.stripWidth <= 0) {
      return 0;
    }
    return Math.round((distance / this.stripWidth) * durationUs);
  }

  startHandleCenter(startX: number): number {
    return startX - this.handleOffset;
  }

  endHandleCenter(endX: number): number {
    return endX + this.handleOffset;
  }

  hitTest(x: number, startUs: number, endUs: number, durationUs: number): TrimDragTarget {
    const startDist = Math.abs(x - this.startHandleCenter(this.xFor(startUs, durationUs)));
    const endDist = Math.abs(x - this.endHandleCenter(this.xFor(endUs, durationUs)));
    if (startDist <= endDist && startDist <= this.touchRadius) {
      return TrimDragTarget.START;
    }
    if (endDist < startDist && endDist <= this.touchRadius) {
      return TrimDragTarget.END;
    }
    return TrimDragTarget.PLAYHEAD;
  }
}

export class VideoTrimBarAction {
  kind: string;
  uri: string;
  videoTrimData: VideoTrimData | null;
  positionUs: number;
  editingComplete: boolean;

  constructor(
    kind: string,
    uri: string,
    videoTrimData: VideoTrimData | null,
    positionUs: number,
    editingComplete: boolean
  ) {
    this.kind = kind;
    this.uri = uri;
    this.videoTrimData = videoTrimData;
    this.positionUs = positionUs;
    this.editingComplete = editingComplete;
  }
}

class PresenterThumbCallback implements ThumbnailCallback {
  private onDur: (durationUs: number) => void;
  private onThumb: (index: number, token: string) => void;
  private onDone: () => void;

  constructor(
    onDur: (durationUs: number) => void,
    onThumb: (index: number, token: string) => void,
    onDone: () => void
  ) {
    this.onDur = onDur;
    this.onThumb = onThumb;
    this.onDone = onDone;
  }

  onDurationKnown(durationUs: number): void { this.onDur(durationUs); }
  onThumbnail(index: number, frameToken: string): void { this.onThumb(index, frameToken); }
  onComplete(): void { this.onDone(); }
  onFailed(): void {}
}

class DecodeJob implements Cancellable {
  active: boolean = true;
  handle: Cancellable | null = null;

  cancel(): void {
    this.active = false;
    if (this.handle !== null) {
      this.handle.cancel();
    }
  }
}

function clampTo(value: number, min: number, max: number): number {
  return Math.min(Math.max(value, min), max);
}

export class RangePair {
  startUs: number;
  endUs: number;
  constructor(startUs: number, endUs: number) {
    this.startUs = startUs;
    this.endUs = endUs;
  }
}

export function clampRange(
  target: TrimDragTarget,
  positionUs: number,
  startUs: number,
  endUs: number,
  durationUs: number,
  maxRangeUs: number | null
): RangePair {
  const minRangeUs = Math.min(VideoTrimBarPresenter.MINIMUM_RANGE_US, durationUs);
  const limitUs = maxRangeUs !== null && maxRangeUs > VideoTrimBarPresenter.MINIMUM_RANGE_US ? maxRangeUs : null;

  if (target === TrimDragTarget.START) {
    const newStart = clampTo(positionUs, 0, endUs - minRangeUs);
    const newEnd = limitUs !== null
      ? clampTo(endUs, newStart + minRangeUs, Math.min(newStart + limitUs, durationUs))
      : endUs;
    return new RangePair(newStart, newEnd);
  }
  if (target === TrimDragTarget.END) {
    const newEnd = clampTo(positionUs, startUs + minRangeUs, durationUs);
    const newStart = limitUs !== null
      ? clampTo(startUs, Math.max(0, newEnd - limitUs), newEnd - minRangeUs)
      : startUs;
    return new RangePair(newStart, newEnd);
  }
  return new RangePair(startUs, endUs);
}

export class VideoTrimBarPresenter {
  static readonly MINIMUM_RANGE_US: number = 500000;
  private static readonly MAX_CACHED_STRIPS: number = 10;

  private onAction: (action: VideoTrimBarAction) => void;
  state: VideoTrimBarState = new VideoTrimBarState();
  previews: Map<string, VideoTrimBarPreview> = new Map<string, VideoTrimBarPreview>();
  barWidthPx: number = 0;

  private source: string | null = null;
  private preloadUris: Set<string> = new Set<string>();
  private stripWidthPx: number = 0;
  private stripHeightPx: number = 0;
  private decodeJobs: Map<string, DecodeJob> = new Map<string, DecodeJob>();
  private playheads: Map<string, number> = new Map<string, number>();
  private decodedStrips: Map<string, VideoTrimBarPreview> = new Map<string, VideoTrimBarPreview>();
  private needsInitialRange: boolean = false;
  private hasReportedInitialRange: boolean = false;

  constructor(onAction: (action: VideoTrimBarAction) => void) {
    this.onAction = onAction;
  }

  get cachedStripUris(): string[] {
    return Array.from(this.decodedStrips.keys());
  }

  get currentPreloadUris(): string[] {
    return Array.from(this.preloadUris);
  }

  onSourceChanged(uri: string): void {
    if (uri === this.source) {
      return;
    }
    this.finishDrag();

    const previousSource = this.source;
    this.source = uri;
    this.needsInitialRange = false;
    this.hasReportedInitialRange = false;

    if (previousSource !== null) {
      const ph = this.playheads.get(previousSource);
      if (ph !== undefined) {
        this.updatePreviewPlayhead(previousSource, ph);
      }
    }

    this.loadThumbnails();
    const preview = this.previews.get(uri);
    const ph = this.playheads.get(uri);
    this.state = new VideoTrimBarState(
      uri,
      null,
      0,
      0,
      ph !== undefined ? ph : 0,
      null,
      preview !== undefined ? preview.thumbnails.slice() : []
    );
    if (preview !== undefined && preview.durationUs !== null) {
      this.onDurationKnown(preview.durationUs);
    }
  }

  onPreloadChanged(uris: Set<string>): void {
    if (uris.size === this.preloadUris.size) {
      let same = true;
      uris.forEach((u: string) => {
        if (!this.preloadUris.has(u)) {
          same = false;
        }
      });
      if (same) {
        return;
      }
    }
    this.preloadUris = uris;
    this.loadThumbnails();
  }

  onTrimDataChanged(uri: string, trimData: VideoTrimData, maxDurationUs: number | null): void {
    if (uri !== this.source) {
      return;
    }
    this.state.maxRangeUs = maxDurationUs;
    if (this.state.isDragging) {
      return;
    }
    if (trimData.totalInputDurationUs > 0) {
      this.state.durationUs = trimData.totalInputDurationUs;
      this.state.startUs = trimData.startTimeUs;
      this.state.endUs = trimData.endTimeUs;
      this.state.playheadUs = clampTo(this.state.playheadUs, trimData.startTimeUs, trimData.endTimeUs);
    } else if (!this.hasReportedInitialRange) {
      this.needsInitialRange = true;
      this.reportInitialRangeIfReady();
    }
  }

  onPlaybackPositionChanged(uri: string, positionUs: number): void {
    if (uri === this.source) {
      if (this.state.isDragging) {
        return;
      }
      this.playheads.set(uri, positionUs);
      this.state.playheadUs = positionUs;
    } else {
      this.playheads.set(uri, positionUs);
      this.updatePreviewPlayhead(uri, positionUs);
    }
  }

  onStripMeasured(widthPx: number, heightPx: number): void {
    this.barWidthPx = widthPx;
    const geometry = new VideoTrimBarGeometry(widthPx, 1.0);
    const measuredStripW = Math.floor(geometry.stripWidth);
    const measuredStripH = heightPx;
    if (measuredStripW === this.stripWidthPx && measuredStripH === this.stripHeightPx) {
      return;
    }
    this.stripWidthPx = measuredStripW;
    this.stripHeightPx = measuredStripH;
    this.decodeJobs.forEach((job: DecodeJob) => job.cancel());
    this.decodeJobs.clear();
    this.decodedStrips.clear();
    this.previews.clear();
    this.state.thumbnails = [];
    this.loadThumbnails();
  }

  onHandlePressed(target: TrimDragTarget): void {
    if (this.source === null || this.state.durationUs === null || target === TrimDragTarget.PLAYHEAD) {
      return;
    }
    this.state.pressedHandle = target;
    this.state.lastPressedHandle = target;
  }

  onHandleReleased(): void {
    this.state.pressedHandle = null;
  }

  onDragStarted(target: TrimDragTarget): void {
    if (this.source === null || this.state.durationUs === null) {
      return;
    }
    this.state.activeDrag = target;
  }

  onHandleDragged(target: TrimDragTarget, positionUs: number): void {
    const uri = this.source;
    const dur = this.state.durationUs;
    if (uri === null || dur === null || this.state.activeDrag !== target) {
      return;
    }
    const clamped = clampRange(target, positionUs, this.state.startUs, this.state.endUs, dur, this.state.maxRangeUs);
    if (clamped.startUs === this.state.startUs && clamped.endUs === this.state.endUs) {
      return;
    }
    this.state.startUs = clamped.startUs;
    this.state.endUs = clamped.endUs;
    this.onAction(new VideoTrimBarAction('TrimChanged', uri, this.toVideoTrimData(), 0, false));
  }

  onPlayheadDragged(positionUs: number): void {
    if (this.state.activeDrag === TrimDragTarget.PLAYHEAD) {
      this.seekTo(positionUs, false);
    }
  }

  onPlayheadTapped(positionUs: number): void {
    if (this.state.durationUs !== null && !this.state.isDragging) {
      this.seekTo(positionUs, true);
    }
  }

  finishDrag(): void {
    const uri = this.source;
    const drag = this.state.activeDrag;
    if (uri === null || drag === null) {
      return;
    }
    this.state.activeDrag = null;
    if (drag === TrimDragTarget.START || drag === TrimDragTarget.END) {
      this.onAction(new VideoTrimBarAction('TrimChanged', uri, this.toVideoTrimData(), 0, true));
    } else if (drag === TrimDragTarget.PLAYHEAD) {
      this.onAction(new VideoTrimBarAction('Seek', uri, null, this.state.playheadUs, true));
    }
  }

  private seekTo(positionUs: number, editingComplete: boolean): void {
    const uri = this.source;
    if (uri === null) {
      return;
    }
    const playheadUs = clampTo(positionUs, this.state.startUs, this.state.endUs);
    if (!editingComplete && playheadUs === this.state.playheadUs) {
      return;
    }
    this.state.playheadUs = playheadUs;
    this.onAction(new VideoTrimBarAction('Seek', uri, null, playheadUs, editingComplete));
  }

  private loadThumbnails(): void {
    const wanted: string[] = [];
    const wantedSet = new Set<string>();
    if (this.source !== null) {
      wanted.push(this.source);
      wantedSet.add(this.source);
    }
    this.preloadUris.forEach((u: string) => {
      if (!wantedSet.has(u)) {
        wanted.push(u);
        wantedSet.add(u);
      }
    });

    const jobKeys = Array.from(this.decodeJobs.keys());
    for (let i = 0; i < jobKeys.length; i++) {
      const k = jobKeys[i];
      if (!wantedSet.has(k)) {
        const job = this.decodeJobs.get(k);
        if (job !== undefined) {
          job.cancel();
        }
        this.decodeJobs.delete(k);
      }
    }

    const previewKeys = Array.from(this.previews.keys());
    for (let i = 0; i < previewKeys.length; i++) {
      if (!wantedSet.has(previewKeys[i])) {
        this.previews.delete(previewKeys[i]);
      }
    }

    if (this.stripWidthPx <= 0 || this.stripHeightPx <= 0) {
      return;
    }

    for (let i = 0; i < wanted.length; i++) {
      const uri = wanted[i];
      if (this.previews.has(uri)) {
        continue;
      }
      const cached = this.decodedStrips.get(uri);
      if (cached !== undefined) {
        // Refresh LRU order
        this.decodedStrips.delete(uri);
        this.decodedStrips.set(uri, cached);
        const ph = this.playheads.get(uri);
        this.setPreview(uri, new VideoTrimBarPreview(cached.durationUs, cached.thumbnails.slice(), ph !== undefined ? ph : null));
      } else {
        this.decode(uri);
      }
    }
  }

  private decode(uri: string): void {
    const count = Math.max(1, Math.ceil(this.stripWidthPx / this.stripHeightPx));
    const slots: (string | null)[] = [];
    for (let i = 0; i < count; i++) {
      slots.push(null);
    }
    const ph = this.playheads.get(uri);
    this.setPreview(uri, new VideoTrimBarPreview(null, slots, ph !== undefined ? ph : null));

    const job = new DecodeJob();
    this.decodeJobs.set(uri, job);
    const cb = new PresenterThumbCallback(
      (durationUs: number): void => {
        if (!job.active || this.decodeJobs.get(uri) !== job) {
          return;
        }
        const p = this.previews.get(uri);
        if (p !== undefined) {
          p.durationUs = durationUs;
          this.setPreview(uri, p);
        }
        if (uri === this.source) {
          this.onDurationKnown(durationUs);
        }
      },
      (index: number, token: string): void => {
        if (!job.active || this.decodeJobs.get(uri) !== job) {
          return;
        }
        const p = this.previews.get(uri);
        if (p !== undefined && index >= 0 && index < p.thumbnails.length) {
          p.thumbnails[index] = token;
          this.setPreview(uri, p);
        }
      },
      (): void => {
        if (!job.active || this.decodeJobs.get(uri) !== job) {
          return;
        }
        const decoded = this.previews.get(uri);
        if (decoded !== undefined && decoded.thumbnails.every((t: string | null) => t !== null)) {
          this.putCachedStrip(uri, new VideoTrimBarPreview(decoded.durationUs, decoded.thumbnails.slice(), null));
        }
      }
    );
    job.handle = AppDependencies.mediaDecoder.extractThumbnails(uri, count, this.stripHeightPx, cb);
  }

  private putCachedStrip(uri: string, preview: VideoTrimBarPreview): void {
    if (this.decodedStrips.has(uri)) {
      this.decodedStrips.delete(uri);
    }
    this.decodedStrips.set(uri, preview);
    if (this.decodedStrips.size > VideoTrimBarPresenter.MAX_CACHED_STRIPS) {
      const oldest = this.decodedStrips.keys().next().value as string;
      this.decodedStrips.delete(oldest);
    }
  }

  private updatePreviewPlayhead(uri: string, playheadUs: number): void {
    const p = this.previews.get(uri);
    if (p !== undefined) {
      p.playheadUs = playheadUs;
    }
  }

  private setPreview(uri: string, preview: VideoTrimBarPreview): void {
    this.previews.set(uri, preview);
    if (uri === this.source) {
      this.state.thumbnails = preview.thumbnails.slice();
    }
  }

  private onDurationKnown(durationUs: number): void {
    if (durationUs <= 0 || this.state.durationUs !== null) {
      return;
    }
    this.state.durationUs = durationUs;
    this.state.startUs = 0;
    this.state.endUs = durationUs;
    this.reportInitialRangeIfReady();
  }

  private reportInitialRangeIfReady(): void {
    const uri = this.source;
    const dur = this.state.durationUs;
    if (uri === null || dur === null || !this.needsInitialRange || this.hasReportedInitialRange) {
      return;
    }
    this.hasReportedInitialRange = true;
    this.needsInitialRange = false;
    this.state.startUs = 0;
    this.state.endUs = dur;
    this.onAction(new VideoTrimBarAction('TrimChanged', uri, this.toVideoTrimData(), 0, true));
  }

  private toVideoTrimData(): VideoTrimData {
    return new VideoTrimData(
      this.state.isTrimmed,
      this.state.durationUs !== null ? this.state.durationUs : 0,
      this.state.startUs,
      this.state.endUs
    );
  }
}
