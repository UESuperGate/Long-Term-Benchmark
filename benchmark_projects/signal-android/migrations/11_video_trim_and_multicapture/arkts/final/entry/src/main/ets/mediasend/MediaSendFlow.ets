import { StandardCameraHudController } from '../camera/CameraHud';
import { ContentTypeUtil, Media } from '../core/MediaModels';
import { AppDependencies } from '../dependencies/AppDependencies';
import { StreamingTranscoder, TranscodeStateSnapshot } from '../video/TranscodePipeline';
import { VideoEditorCommand, VideoEditorViewModel, VideoPlayer, VideoTrimData } from './VideoPlayerController';
import { VideoTrimBarAction, VideoTrimBarPresenter, VideoTrimBarState } from './VideoTrimBar';

export class QualityTier {
  resolution: number;
  videoBitrateMbps: number;
  audioBitrateKbps: number;
  maxDurationSec: number;

  constructor(resolution: number, videoBitrateMbps: number, audioBitrateKbps: number, maxDurationSec: number) {
    this.resolution = resolution;
    this.videoBitrateMbps = videoBitrateMbps;
    this.audioBitrateKbps = audioBitrateKbps;
    this.maxDurationSec = maxDurationSec;
  }
}

export class TranscodingConfig {
  static getQualityTier(tiers: QualityTier[], durationMs: number): QualityTier {
    const sorted = tiers.slice().sort((a: QualityTier, b: QualityTier) => a.maxDurationSec - b.maxDurationSec);
    const durationSec = Math.floor(durationMs / 1000);
    for (let i = 0; i < sorted.length; i++) {
      if (durationSec <= sorted[i].maxDurationSec) {
        return sorted[i];
      }
    }
    return sorted.length > 0 ? sorted[sorted.length - 1] : new QualityTier(480, 1.0, 128, 900);
  }

  static calculateMaxVideoUploadDurationInSeconds(tiers: QualityTier[], durationMs: number): number {
    return TranscodingConfig.getQualityTier(tiers, durationMs).maxDurationSec;
  }
}

export class TranscodingQuality {
  targetVideoBitRate: number;
  targetAudioBitRate: number;
  targetTotalBitRate: number;
  byteCountEstimate: number;

  constructor(targetVideoBitRate: number, targetAudioBitRate: number, durationMs: number) {
    this.targetVideoBitRate = targetVideoBitRate;
    this.targetAudioBitRate = targetAudioBitRate;
    this.targetTotalBitRate = targetVideoBitRate + targetAudioBitRate;
    this.byteCountEstimate = Math.floor((this.targetTotalBitRate / 8.0) * (durationMs / 1000.0));
  }

  static createFromQualityTiers(tiers: QualityTier[], durationMs: number): TranscodingQuality {
    const tier = TranscodingConfig.getQualityTier(tiers, durationMs);
    return new TranscodingQuality(Math.floor(tier.videoBitrateMbps * 1000000), tier.audioBitrateKbps * 1000, durationMs);
  }
}

export class EditorState {
  kind: string;
  videoTrimData: VideoTrimData | null;
  maxDurationUs: number;
  fileName: string | null;
  fileSize: number;

  constructor(
    kind: string,
    videoTrimData: VideoTrimData | null = null,
    maxDurationUs: number = 0,
    fileName: string | null = null,
    fileSize: number = 0
  ) {
    this.kind = kind;
    this.videoTrimData = videoTrimData;
    this.maxDurationUs = maxDurationUs;
    this.fileName = fileName;
    this.fileSize = fileSize;
  }

  get clipDurationUs(): number {
    if (this.videoTrimData === null) {
      return 0;
    }
    return this.videoTrimData.endTimeUs - this.videoTrimData.startTimeUs;
  }

  clampToMaxDuration(maxDurationUs: number, preserveStartTime: boolean): EditorState {
    if (this.videoTrimData === null) {
      return this;
    }
    if (this.clipDurationUs <= maxDurationUs) {
      return new EditorState(this.kind, this.videoTrimData, maxDurationUs, this.fileName, this.fileSize);
    }
    const newStart = !preserveStartTime ? this.videoTrimData.endTimeUs - maxDurationUs : this.videoTrimData.startTimeUs;
    const newEnd = preserveStartTime ? this.videoTrimData.startTimeUs + maxDurationUs : this.videoTrimData.endTimeUs;
    return new EditorState(
      this.kind,
      this.videoTrimData.copyWith(true, this.videoTrimData.totalInputDurationUs, newStart, newEnd, this.videoTrimData.isMuted),
      maxDurationUs,
      this.fileName,
      this.fileSize
    );
  }

  static forVideo(durationUs: number, maxDurationUs: number): EditorState {
    const data = durationUs <= maxDurationUs
      ? new VideoTrimData(false, durationUs, 0, durationUs)
      : new VideoTrimData(true, durationUs, 0, maxDurationUs);
    return new EditorState('VideoTrim', data, maxDurationUs);
  }
}

export class MediaSendRepository {
  getVideoTranscodingTiers(quality: string): QualityTier[] {
    const cfg = AppDependencies.environmentConfig;
    if (quality === 'HIGH') {
      return [new QualityTier(720, 4.0, 128, cfg.highMaxDurationSec)];
    }
    return [new QualityTier(480, 1.0, 128, cfg.standardMaxDurationSec)];
  }

  getMaxVideoDurationUs(quality: string, durationMs: number): number {
    const tiers = this.getVideoTranscodingTiers(quality);
    return TranscodingConfig.calculateMaxVideoUploadDurationInSeconds(tiers, durationMs) * 1000000;
  }

  isVideoTranscodeAvailable(): boolean {
    return AppDependencies.environmentConfig.videoTranscodeAvailable;
  }
}

export class PreUploadController {
  private uploaded: Set<string> = new Set<string>();

  startUpload(media: Media[], recipientId: number | null): void {
    for (let i = 0; i < media.length; i++) {
      const item = media[i];
      AppDependencies.uploadService.cancelUpload(item.uri);
      AppDependencies.uploadService.preUpload(item.uri, recipientId);
      this.uploaded.add(item.uri);
    }
  }

  cancelUpload(media: Media): void {
    if (this.uploaded.delete(media.uri)) {
      AppDependencies.uploadService.cancelUpload(media.uri);
    }
  }

  cancelAllUploads(): void {
    const list = Array.from(this.uploaded);
    for (let i = 0; i < list.length; i++) {
      AppDependencies.uploadService.cancelUpload(list[i]);
    }
    this.uploaded.clear();
  }

  updateCaptions(media: Media[]): void {
    const map = new Map<string, string | null>();
    for (let i = 0; i < media.length; i++) {
      map.set(media[i].uri, media[i].caption);
    }
    AppDependencies.uploadService.updateCaptions(map);
  }

  updateDisplayOrder(media: Media[]): void {
    AppDependencies.uploadService.updateDisplayOrder(media.map((m: Media) => m.uri));
  }

  deleteAbandonedAttachments(): void {
    AppDependencies.uploadService.deleteAbandonedAttachments();
  }
}

export class MediaSendFlowState {
  isCameraFirst: boolean = false;
  recipientId: number | null = null;
  selectedMedia: Media[] = [];
  focusedMedia: Media | null = null;
  editorStateMap: Map<string, EditorState> = new Map<string, EditorState>();
  cameraFirstCapture: Media | null = null;
  isMultiCaptureEnabled: boolean = false;
  sentMediaQuality: string = 'STANDARD';
  videoTranscodingTiers: QualityTier[] = [];
  isViewOnceEnabled: boolean = false;
  message: string | null = null;
  viewOnceStashedMessage: string | null = null;
  maxSelection: number = 32;
  isPreUploadEnabled: boolean = false;
  isSelectionRejected: boolean = false;
  isTouchEnabled: boolean = true;
  isSending: boolean = false;
  isSent: boolean = false;
}

class QueuedCapture {
  media: Media;
  delayMs: number;
  constructor(media: Media, delayMs: number) {
    this.media = media;
    this.delayMs = delayMs;
  }
}

export class MediaEditViewModel {
  private flowVm: MediaSendFlowViewModel;
  videoEditorViewModel: VideoEditorViewModel = new VideoEditorViewModel();
  trimBarPresenter: VideoTrimBarPresenter;

  constructor(flowVm: MediaSendFlowViewModel) {
    this.flowVm = flowVm;
    this.trimBarPresenter = new VideoTrimBarPresenter((action: VideoTrimBarAction): void => {
      if (action.kind === 'TrimChanged' && action.videoTrimData !== null) {
        this.flowVm.onEditVideoDuration(
          action.uri,
          action.videoTrimData.totalInputDurationUs,
          action.videoTrimData.startTimeUs,
          action.videoTrimData.endTimeUs,
          action.editingComplete
        );
      } else if (action.kind === 'Seek') {
        const cmd = new VideoEditorCommand(
          action.editingComplete ? 'EndPositionDrag' : 'PositionDrag',
          action.positionUs
        );
        this.videoEditorViewModel.sendCommand(action.uri, cmd, this.flowVm.videoPlayer);
      }
    });
  }

  get videoTrimBar(): VideoTrimBarState {
    return this.trimBarPresenter.state;
  }

  syncFromParent(parentState: MediaSendFlowState): void {
    const focusedUri = parentState.focusedMedia !== null ? parentState.focusedMedia.uri : null;
    const focusedIndex = focusedUri !== null
      ? parentState.selectedMedia.findIndex((m: Media) => m.uri === focusedUri)
      : -1;
    const around = new Set<string>();
    if (focusedIndex >= 0) {
      const candidates = [focusedIndex, focusedIndex - 1, focusedIndex + 1];
      for (let i = 0; i < candidates.length; i++) {
        const idx = candidates[i];
        if (idx >= 0 && idx < parentState.selectedMedia.length) {
          const uri = parentState.selectedMedia[idx].uri;
          const ed = parentState.editorStateMap.get(uri);
          if (ed !== undefined && ed.kind === 'VideoTrim') {
            around.add(uri);
          }
        }
      }
    }
    this.trimBarPresenter.onPreloadChanged(around);

    if (focusedUri === null) {
      return;
    }
    const ed = parentState.editorStateMap.get(focusedUri);
    if (ed === undefined || ed.kind !== 'VideoTrim' || ed.videoTrimData === null) {
      return;
    }
    this.trimBarPresenter.onSourceChanged(focusedUri);
    this.trimBarPresenter.onTrimDataChanged(
      focusedUri,
      ed.videoTrimData,
      ed.maxDurationUs > 0 ? ed.maxDurationUs : null
    );
  }
}

/** v8.32.0 MediaSendFlowViewModel. */
export class MediaSendFlowViewModel {
  private repository: MediaSendRepository = new MediaSendRepository();
  private preUploadController: PreUploadController = new PreUploadController();
  state: MediaSendFlowState = new MediaSendFlowState();
  backStack: string[] = [];
  hudController: StandardCameraHudController = new StandardCameraHudController();
  videoPlayer: VideoPlayer = new VideoPlayer();
  editViewModel: MediaEditViewModel;
  transcoder: StreamingTranscoder = new StreamingTranscoder();
  private captureQueue: QueuedCapture[] = [];
  private captureInFlight: boolean = false;

  constructor() {
    const cfg = AppDependencies.environmentConfig;
    const quality = cfg.initialQuality.toUpperCase() === 'HIGH' ? 'HIGH' : 'STANDARD';
    this.state.isCameraFirst = cfg.isCameraFirst;
    this.state.recipientId = cfg.recipientId;
    this.state.sentMediaQuality = quality;
    this.state.videoTranscodingTiers = this.repository.getVideoTranscodingTiers(quality);
    this.state.maxSelection = cfg.maxSelection;
    this.state.isPreUploadEnabled = cfg.isPreUploadEnabled && !cfg.isMetered;
    this.backStack = [cfg.isCameraFirst ? 'Capture.Camera' : 'Edit'];
    this.editViewModel = new MediaEditViewModel(this);
  }

  get currentRoute(): string {
    return this.backStack.length > 0 ? this.backStack[this.backStack.length - 1] : 'Closed';
  }

  openCamera(): void {
    if (this.currentRoute !== 'Capture.Camera') {
      this.backStack.push('Capture.Camera');
    }
    this.hudController.setMultiCaptureEnabled(this.state.isMultiCaptureEnabled);
  }

  openEdit(initialMedia: Media[] = []): void {
    if (initialMedia.length > 0) {
      this.addMedia(initialMedia, false);
    }
    if (this.currentRoute !== 'Edit') {
      this.backStack.push('Edit');
    }
    this.editViewModel.syncFromParent(this.state);
    if (this.state.focusedMedia !== null && ContentTypeUtil.isVideoType(this.state.focusedMedia.contentType)) {
      this.videoPlayer.load(this.state.focusedMedia.uri);
    }
  }

  toggleMultiCapture(): void {
    this.state.isMultiCaptureEnabled = !this.state.isMultiCaptureEnabled;
    this.hudController.setMultiCaptureEnabled(this.state.isMultiCaptureEnabled);
  }

  setCameraMode(mode: string): void {
    this.hudController.setCaptureMode(mode);
  }

  captureMedia(media: Media, delayMs: number = 0): void {
    this.captureQueue.push(new QueuedCapture(media, delayMs));
    this.drainNextCapture();
  }

  private drainNextCapture(): void {
    if (this.captureInFlight || this.captureQueue.length === 0) {
      return;
    }
    const next = this.captureQueue.shift();
    if (next === undefined) {
      return;
    }
    this.captureInFlight = true;
    const finish = (): void => {
      this.captureInFlight = false;
      this.deliverCapturedMedia(next.media);
      this.drainNextCapture();
    };
    if (next.delayMs > 0) {
      AppDependencies.mainScheduler.postDelayed(next.delayMs, finish);
    } else {
      finish();
    }
  }

  private deliverCapturedMedia(media: Media): void {
    if (ContentTypeUtil.isVideoType(media.contentType) && this.state.sentMediaQuality === 'HIGH') {
      const maxUs = this.repository.getMaxVideoDurationUs('HIGH', media.duration);
      if (media.duration * 1000 > maxUs) {
        this.setMediaQuality('STANDARD');
      }
    }
    AppDependencies.blobStore.write(media.uri, `captured:${media.uri}`);
    if (this.state.isCameraFirst && this.state.cameraFirstCapture === null) {
      this.state.cameraFirstCapture = media;
    }
    this.addMedia([media], true);
    if (!this.state.isMultiCaptureEnabled) {
      if (this.currentRoute !== 'Edit') {
        this.backStack.push('Edit');
      }
      this.editViewModel.syncFromParent(this.state);
      if (this.state.focusedMedia !== null && ContentTypeUtil.isVideoType(this.state.focusedMedia.contentType)) {
        this.videoPlayer.load(this.state.focusedMedia.uri);
      }
    }
  }

  cameraNext(): void {
    if (this.state.selectedMedia.length > 0 && this.currentRoute !== 'Edit') {
      this.backStack.push('Edit');
      this.editViewModel.syncFromParent(this.state);
      if (this.state.focusedMedia !== null && ContentTypeUtil.isVideoType(this.state.focusedMedia.contentType)) {
        this.videoPlayer.load(this.state.focusedMedia.uri);
      }
    }
  }

  addMedia(media: Media[], focusNewlyAdded: boolean): void {
    const existingUris = new Set<string>(this.state.selectedMedia.map((m: Media) => m.uri));
    const combined: Media[] = this.state.selectedMedia.slice();
    for (let i = 0; i < media.length; i++) {
      if (!existingUris.has(media[i].uri)) {
        combined.push(media[i]);
        existingUris.add(media[i].uri);
      }
    }
    const valid = combined.filter((m: Media) =>
      ContentTypeUtil.isImageType(m.contentType) ||
      ContentTypeUtil.isVideoType(m.contentType) ||
      ContentTypeUtil.isGif(m.contentType) ||
      ContentTypeUtil.isDocumentType(m.contentType)
    );
    const tooMany = valid.length > this.state.maxSelection;
    const kept = valid.slice(0, this.state.maxSelection);
    if (kept.length > 0) {
      const priorSet = new Set<string>(this.state.selectedMedia.map((m: Media) => m.uri));
      let trimmedAny = false;
      for (let i = 0; i < kept.length; i++) {
        const item = kept[i];
        if (!this.state.editorStateMap.has(item.uri)) {
          const ed = this.createEditorState(item);
          if (ed !== null) {
            this.state.editorStateMap.set(item.uri, ed);
            if (ed.kind === 'VideoTrim' && ed.videoTrimData !== null && ed.videoTrimData.isDurationEdited) {
              trimmedAny = true;
            }
          }
        }
      }
      if (focusNewlyAdded) {
        const addedSet = new Set<string>(media.map((m: Media) => m.uri));
        for (let i = kept.length - 1; i >= 0; i--) {
          if (addedSet.has(kept[i].uri)) {
            this.state.focusedMedia = kept[i];
            break;
          }
        }
      } else if (this.state.focusedMedia === null) {
        this.state.focusedMedia = kept[0];
      }
      this.state.selectedMedia = kept;
      if (kept.length > 1) {
        this.state.cameraFirstCapture = null;
      }
      if (trimmedAny) {
        AppDependencies.platformUi.showSnackbar('MediaSendViewModel__video_trimmed_to_fit', []);
      }
      if (this.state.isPreUploadEnabled) {
        const newlyAdded = kept.filter((m: Media) => !priorSet.has(m.uri));
        this.preUploadController.startUpload(newlyAdded, this.state.recipientId);
      }
    }
    if (tooMany) {
      this.state.isSelectionRejected = true;
      AppDependencies.platformUi.showSnackbar('MediaSendViewModel__too_many_items_selected', []);
    }
    this.editViewModel.syncFromParent(this.state);
  }

  private createEditorState(media: Media): EditorState | null {
    if (ContentTypeUtil.isVideoType(media.contentType) && !media.isVideoGif) {
      const durationUs = media.duration * 1000;
      const maxUs = this.repository.isVideoTranscodeAvailable()
        ? this.repository.getMaxVideoDurationUs(this.state.sentMediaQuality, media.duration)
        : durationUs;
      return EditorState.forVideo(durationUs, maxUs);
    }
    if (ContentTypeUtil.isVideoType(media.contentType) && media.isVideoGif) {
      return new EditorState('VideoGif');
    }
    if (ContentTypeUtil.isGif(media.contentType)) {
      return new EditorState('Gif');
    }
    if (ContentTypeUtil.isDocumentType(media.contentType)) {
      return new EditorState('Document', null, 0, media.fileName, media.size);
    }
    if (ContentTypeUtil.isImageType(media.contentType)) {
      return new EditorState('Image');
    }
    return null;
  }

  focusMedia(uri: string): void {
    const found = this.state.selectedMedia.find((m: Media) => m.uri === uri);
    if (found === undefined) {
      return;
    }
    this.state.focusedMedia = found;
    this.editViewModel.syncFromParent(this.state);
    if (ContentTypeUtil.isVideoType(found.contentType)) {
      this.videoPlayer.load(found.uri);
      const ed = this.state.editorStateMap.get(found.uri);
      if (ed !== undefined && ed.videoTrimData !== null && ed.videoTrimData.isDurationEdited) {
        this.videoPlayer.clip(ed.videoTrimData.startTimeUs, ed.videoTrimData.endTimeUs, false);
      }
    }
  }

  removeMedia(uri: string): void {
    const oldFocusUri = this.state.focusedMedia !== null ? this.state.focusedMedia.uri : null;
    const oldIndex = oldFocusUri !== null
      ? this.state.selectedMedia.findIndex((m: Media) => m.uri === oldFocusUri)
      : -1;
    const removed = this.state.selectedMedia.find((m: Media) => m.uri === uri);
    if (removed === undefined) {
      return;
    }
    const newSelection = this.state.selectedMedia.filter((m: Media) => m.uri !== uri);
    if (newSelection.length === 0) {
      this.state.focusedMedia = null;
    } else if (oldFocusUri === uri) {
      const clamped = Math.max(0, Math.min(oldIndex, newSelection.length - 1));
      this.state.focusedMedia = newSelection[clamped];
    }
    this.state.selectedMedia = newSelection;
    this.state.editorStateMap.delete(uri);
    if (this.state.cameraFirstCapture !== null && this.state.cameraFirstCapture.uri === uri) {
      this.state.cameraFirstCapture = null;
    }
    AppDependencies.blobStore.delete(uri);
    this.preUploadController.cancelUpload(removed);
    this.preUploadController.updateDisplayOrder(newSelection);
    this.editViewModel.syncFromParent(this.state);
    if (this.state.focusedMedia !== null && ContentTypeUtil.isVideoType(this.state.focusedMedia.contentType)) {
      this.videoPlayer.load(this.state.focusedMedia.uri);
    }
  }

  reorderMedia(fromIndex: number, toIndex: number): void {
    if (fromIndex === toIndex || fromIndex < 0 || toIndex < 0 ||
        fromIndex >= this.state.selectedMedia.length || toIndex >= this.state.selectedMedia.length) {
      return;
    }
    const list = this.state.selectedMedia.slice();
    const item = list.splice(fromIndex, 1)[0];
    list.splice(toIndex, 0, item);
    this.state.selectedMedia = list;
    this.preUploadController.updateDisplayOrder(list);
  }

  navigateBack(): void {
    const cap = this.state.cameraFirstCapture;
    if (cap !== null && this.state.selectedMedia.length === 1 && this.state.selectedMedia[0].uri === cap.uri) {
      this.removeMedia(cap.uri);
    }
    if (this.backStack.length > 1) {
      this.backStack.pop();
    }
  }

  setItemCaption(uri: string, caption: string | null): void {
    const updated: Media[] = [];
    for (let i = 0; i < this.state.selectedMedia.length; i++) {
      const m = this.state.selectedMedia[i];
      updated.push(m.uri === uri ? m.copyWithCaption(caption) : m);
    }
    this.state.selectedMedia = updated;
    if (this.state.focusedMedia !== null && this.state.focusedMedia.uri === uri) {
      this.state.focusedMedia = this.state.focusedMedia.copyWithCaption(caption);
    }
    this.preUploadController.updateCaptions(updated);
  }

  setMessage(text: string | null): void {
    if (text === null) {
      this.state.message = null;
      return;
    }
    const trimmed = text.trim();
    this.state.message = trimmed.length > 0 ? trimmed : null;
  }

  toggleViewOnce(): void {
    const wasEnabled = this.state.isViewOnceEnabled;
    this.state.isViewOnceEnabled = !wasEnabled;
    if (!this.state.isViewOnceEnabled) {
      this.state.message = this.state.viewOnceStashedMessage;
      this.state.viewOnceStashedMessage = null;
    } else {
      this.state.viewOnceStashedMessage = this.state.message;
      this.state.message = null;
      const isVid = this.state.focusedMedia !== null && ContentTypeUtil.isVideoType(this.state.focusedMedia.contentType);
      AppDependencies.platformUi.showToast(
        isVid ? 'MediaSendViewModel__video_set_to_view_once' : 'MediaSendViewModel__photo_set_to_view_once'
      );
    }
  }

  setMediaQuality(quality: string): void {
    const normalized = quality.toUpperCase() === 'HIGH' ? 'HIGH' : 'STANDARD';
    if (this.state.sentMediaQuality === normalized) {
      return;
    }
    this.state.sentMediaQuality = normalized;
    this.state.videoTranscodingTiers = this.repository.getVideoTranscodingTiers(normalized);
    this.state.isPreUploadEnabled = false;
    this.preUploadController.cancelAllUploads();

    let toastMsg: string;
    if (this.state.selectedMedia.length === 1) {
      const single = this.state.selectedMedia[0];
      if (ContentTypeUtil.isVideoType(single.contentType)) {
        toastMsg = normalized === 'HIGH' ? 'MediaReviewFragment__video_set_to_high_quality' : 'MediaReviewFragment__video_set_to_standard_quality';
      } else {
        toastMsg = normalized === 'HIGH' ? 'MediaReviewFragment__photo_set_to_high_quality' : 'MediaReviewFragment__photo_set_to_standard_quality';
      }
    } else {
      toastMsg = normalized === 'HIGH' ? 'MediaReviewFragment__items_set_to_high_quality' : 'MediaReviewFragment__items_set_to_standard_quality';
    }
    AppDependencies.platformUi.showToast(toastMsg);

    let videoTrimmed = false;
    for (let i = 0; i < this.state.selectedMedia.length; i++) {
      const item = this.state.selectedMedia[i];
      if (ContentTypeUtil.isVideoType(item.contentType) && !item.isVideoGif && this.repository.isVideoTranscodeAvailable()) {
        const existing = this.state.editorStateMap.get(item.uri);
        if (existing !== undefined && existing.videoTrimData !== null) {
          const oldDur = existing.videoTrimData.durationUs;
          this.onEditVideoDuration(
            item.uri,
            existing.videoTrimData.totalInputDurationUs,
            existing.videoTrimData.startTimeUs,
            existing.videoTrimData.endTimeUs,
            true
          );
          const updated = this.state.editorStateMap.get(item.uri);
          if (updated !== undefined && updated.videoTrimData !== null && updated.videoTrimData.durationUs < oldDur) {
            videoTrimmed = true;
          }
        }
      }
    }
    if (videoTrimmed) {
      AppDependencies.platformUi.showSnackbar('MediaSendViewModel__video_trimmed_to_fit', []);
    }
    this.editViewModel.syncFromParent(this.state);
  }

  toggleVideoMuted(): void {
    const focused = this.state.focusedMedia;
    if (focused === null) {
      return;
    }
    const existing = this.state.editorStateMap.get(focused.uri);
    if (existing === undefined || existing.videoTrimData === null) {
      return;
    }
    const muted = !existing.videoTrimData.isMuted;
    existing.videoTrimData.isMuted = muted;
    if (muted) {
      AppDependencies.platformUi.showToast('MediaSendViewModel__video_will_be_sent_without_audio');
    }
    this.preUploadController.cancelUpload(focused);
    this.editViewModel.syncFromParent(this.state);
  }

  onEditVideoDuration(
    uri: string,
    totalDurationUs: number,
    startTimeUs: number,
    endTimeUs: number,
    touchEnabled: boolean
  ): void {
    if (!this.repository.isVideoTranscodeAvailable()) {
      return;
    }
    const existing = this.state.editorStateMap.get(uri) ?? new EditorState('VideoTrim', new VideoTrimData(false, totalDurationUs));
    const existingData = existing.videoTrimData ?? new VideoTrimData(false, totalDurationUs);

    const clampedStart = Math.max(startTimeUs, 0);
    const unedited = !existingData.isDurationEdited;
    const durationEdited = clampedStart > 0 || endTimeUs < totalDurationUs;
    const isEntire = clampedStart === 0 && endTimeUs === totalDurationUs;
    const endMoved = !isEntire && existingData.endTimeUs !== endTimeUs;
    const baseTotalUs = existingData.totalInputDurationUs > 0 ? existingData.totalInputDurationUs : totalDurationUs;
    const maxUs = this.repository.getMaxVideoDurationUs(this.state.sentMediaQuality, Math.floor(baseTotalUs / 1000));
    const preserveStart = unedited || !endMoved;

    const candidate = new EditorState(
      'VideoTrim',
      existingData.copyWith(durationEdited, totalDurationUs, clampedStart, endTimeUs, existingData.isMuted),
      maxUs
    ).clampToMaxDuration(maxUs, preserveStart);

    if (unedited && durationEdited) {
      const m = this.state.selectedMedia.find((x: Media) => x.uri === uri);
      if (m !== undefined) {
        this.preUploadController.cancelUpload(m);
      }
    }
    this.state.isTouchEnabled = touchEnabled;
    this.state.editorStateMap.set(uri, candidate);
    if (this.state.focusedMedia !== null && this.state.focusedMedia.uri === uri && candidate.videoTrimData !== null) {
      this.videoPlayer.onTrimUpdated(candidate.videoTrimData, touchEnabled);
    }
    this.editViewModel.syncFromParent(this.state);
  }

  commitSend(): void {
    if (this.state.isSending || this.state.isSent) {
      return;
    }
    this.state.isSending = true;

    const videoItems = this.state.selectedMedia.filter((item: Media) => {
      const ed = this.state.editorStateMap.get(item.uri);
      return ed !== undefined && ed.kind === 'VideoTrim';
    });
    if (videoItems.length === 0) {
      this.finishCommit();
      return;
    }

    const transcodable = videoItems.find((item: Media) => {
      const ed = this.state.editorStateMap.get(item.uri);
      if (ed === undefined || ed.videoTrimData === null) {
        return false;
      }
      const info = AppDependencies.mediaDecoder.inspectVideo(item.uri);
      const trim = ed.videoTrimData;
      const req = info !== null ? info.transcodeRequired : true;
      return this.repository.isVideoTranscodeAvailable() && (trim.isDurationEdited || trim.isMuted || req);
    });

    if (transcodable === undefined) {
      this.transcoder = new StreamingTranscoder();
      this.transcoder.markSkipped(videoItems[0].uri);
      this.finishCommit();
      return;
    }

    this.transcoder = new StreamingTranscoder();
    this.transcoder.transcode(
      transcodable.uri,
      (): void => { this.finishCommit(); },
      (): void => {
        this.state.isSending = false;
        this.state.isSent = false;
        AppDependencies.platformUi.showSnackbar('MediaSendViewModel__error_sending_media', []);
      }
    );
  }

  private finishCommit(): void {
    const items: Record<string, Object | null>[] = [];
    for (let i = 0; i < this.state.selectedMedia.length; i++) {
      const item = this.state.selectedMedia[i];
      const ed = this.state.editorStateMap.get(item.uri);
      const trim = ed !== undefined ? ed.videoTrimData : null;
      const row: Record<string, Object | null> = {
        'uri': item.uri,
        'caption': item.caption,
        'videoTrim': trim !== null ? trim.isDurationEdited : false,
        'startTimeUs': trim !== null ? trim.startTimeUs : 0,
        'endTimeUs': trim !== null ? trim.endTimeUs : 0,
        'videoMuted': trim !== null ? trim.isMuted : false
      };
      items.push(row);
    }
    AppDependencies.uploadService.commitSend(items, this.state.message, this.state.isViewOnceEnabled);
    this.state.isSending = false;
    this.state.isSent = true;
  }

  abortTranscode(): void {
    this.transcoder.abort();
  }

  closeFlow(): void {
    if (!this.state.isSent && !this.state.isSending) {
      this.preUploadController.cancelAllUploads();
      this.preUploadController.deleteAbandonedAttachments();
    }
    this.backStack = ['Closed'];
    AppDependencies.platformUi.closeScreen();
  }

  get transcodeSnapshot(): TranscodeStateSnapshot {
    return this.transcoder.currentSnapshot;
  }
}
