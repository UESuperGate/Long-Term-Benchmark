/* Page owner of Signal's video trim & multi-capture screens for ArkTS (v8.30.3 base). */
import { common } from '@kit.AbilityKit';
import { Media } from '../core/MediaModels';
import { AppDependencies, AppDependencyProvider } from '../dependencies/AppDependencies';
import {
  MediaSendFlowViewModel,
  TranscodingQuality,
  formatBytesUnitString,
  formatDurationAsClock
} from '../mediasend/MediaSendFlow';
import {
  EffectLog,
  FixtureBlobStore,
  FixtureClock,
  FixtureEnvironmentConfig,
  FixtureExecutor,
  FixtureMediaDecoder,
  FixturePlatformUi,
  FixtureUploadService
} from './sdk/Fixtures';

function reqStr(event: Record<string, Object>, key: string): string {
  const v = event[key];
  if (typeof v !== 'string') {
    throw new Error(`missing string ${key}`);
  }
  return v;
}

function optNum(event: Record<string, Object>, key: string, fallback: number): number {
  const v = event[key];
  return typeof v === 'number' ? v : fallback;
}

function optNullableStr(event: Record<string, Object>, key: string): string | null {
  const v = event[key];
  return typeof v === 'string' ? v : null;
}

export class VideoTrimSendOwner {
  private context: common.UIAbilityContext;
  private log: EffectLog = new EffectLog();
  private trace: string[] = [];
  private clock: FixtureClock = new FixtureClock();
  private executor: FixtureExecutor = new FixtureExecutor();
  private flowVm: MediaSendFlowViewModel | null = null;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  mount(given: Record<string, Object>): void {
    this.trace.push('VideoTrimSendOwner.mount');
    this.clock = new FixtureClock();
    this.executor = new FixtureExecutor();
    const blobs = new FixtureBlobStore(given, this.log);
    const decoder = new FixtureMediaDecoder(given, this.clock, this.log);
    AppDependencies.init(
      new AppDependencyProvider(
        this.clock,
        this.executor,
        this.clock,
        blobs,
        decoder,
        new FixtureUploadService(this.log),
        new FixturePlatformUi(this.log),
        new FixtureEnvironmentConfig(given)
      )
    );
    this.flowVm = new MediaSendFlowViewModel();
    this.log.clear();
  }

  private drainAll(): void {
    while (true) {
      this.clock.drainDue();
      if (!this.executor.drain()) {
        break;
      }
    }
    this.clock.drainDue();
  }

  private reqFlow(): MediaSendFlowViewModel {
    if (this.flowVm === null) {
      throw new Error('mount must be called first');
    }
    return this.flowVm;
  }

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = reqStr(event, 'name');
    this.trace.push(`VideoTrimSendOwner.${name}`);
    const vm = this.reqFlow();

    if (name === 'sequence') {
      const steps = event['steps'] as Record<string, Object>[];
      for (let i = 0; i < steps.length; i++) {
        await this.dispatch(steps[i]);
      }
      return;
    } else if (name === 'openCamera') {
      vm.openCamera();
    } else if (name === 'toggleMultiCapture') {
      vm.toggleMultiCapture();
    } else if (name === 'setCameraMode') {
      vm.setCameraMode(reqStr(event, 'mode') === 'VIDEO' ? 'VIDEO' : 'PHOTO');
    } else if (name === 'startRecording') {
      vm.hudController.setRecording(true);
    } else if (name === 'stopRecording') {
      vm.hudController.setRecording(false);
      vm.captureMedia(
        new Media(reqStr(event, 'uri'), 'video/mp4', 1280, 720, optNum(event, 'size', 4000000), optNum(event, 'durationMs', 0))
      );
    } else if (name === 'capturePhoto') {
      vm.captureMedia(
        new Media(reqStr(event, 'uri'), 'image/jpeg', optNum(event, 'width', 1080), optNum(event, 'height', 1920), optNum(event, 'size', 2048), 0),
        optNum(event, 'delayMs', 0)
      );
    } else if (name === 'captureVideo') {
      vm.captureMedia(
        new Media(reqStr(event, 'uri'), 'video/mp4', optNum(event, 'width', 1280), optNum(event, 'height', 720), optNum(event, 'size', 4000000), optNum(event, 'durationMs', 0))
      );
    } else if (name === 'cameraNext') {
      vm.cameraNext();
    } else if (name === 'openEdit') {
      const raw = event['media'];
      const list: Media[] = [];
      if (Array.isArray(raw)) {
        const arr = raw as Record<string, Object>[];
        for (let i = 0; i < arr.length; i++) {
          const m = arr[i];
          list.push(new Media(
            reqStr(m, 'uri'),
            reqStr(m, 'contentType'),
            optNum(m, 'width', 1080),
            optNum(m, 'height', 1920),
            optNum(m, 'size', 2048),
            optNum(m, 'durationMs', 0)
          ));
        }
      }
      vm.openEdit(list);
    } else if (name === 'focusMedia') {
      vm.focusMedia(reqStr(event, 'uri'));
    } else if (name === 'removeMedia') {
      vm.removeMedia(reqStr(event, 'uri'));
    } else if (name === 'reorderMedia') {
      vm.reorderMedia(optNum(event, 'fromIndex', 0), optNum(event, 'toIndex', 0));
    } else if (name === 'navigateBack') {
      vm.navigateBack();
    } else if (name === 'setItemCaption') {
      vm.setItemCaption(reqStr(event, 'uri'), optNullableStr(event, 'caption'));
    } else if (name === 'setMessage') {
      vm.setMessage(optNullableStr(event, 'text'));
    } else if (name === 'toggleViewOnce') {
      vm.toggleViewOnce();
    } else if (name === 'setMediaQuality') {
      vm.setMediaQuality(reqStr(event, 'quality'));
    } else if (name === 'toggleVideoMuted') {
      vm.toggleVideoMuted();
    } else if (
      name === 'measureTrimBar' || name === 'pressHandle' || name === 'releaseHandle' ||
      name === 'startDrag' || name === 'dragPlayhead' || name === 'tapPlayhead' ||
      name === 'endDrag' || name === 'playbackPosition' || name === 'playerLoopTick'
    ) {
      // Not supported in v8.30.3 base.
    } else if (name === 'dragHandle') {
      const focused = vm.state.focusedMedia;
      if (focused !== null && typeof event['positionUs'] === 'number') {
        const ed = vm.state.editorStateMap.get(focused.uri);
        if (ed !== undefined && ed.videoTrimData !== null) {
          const target = reqStr(event, 'target');
          const pos = optNum(event, 'positionUs', 0);
          const s = target === 'START' ? pos : ed.videoTrimData.startTimeUs;
          const e = target === 'END' ? pos : ed.videoTrimData.endTimeUs;
          vm.onEditVideoDuration(focused.uri, s, e, false);
        }
      }
    } else if (name === 'commitSend') {
      vm.commitSend();
    } else if (name === 'abortTranscode') {
      vm.abortTranscode();
    } else if (name === 'closeFlow') {
      vm.closeFlow();
    } else if (name === 'advanceClock') {
      this.clock.advance(optNum(event, 'ms', 0));
    } else {
      throw new Error(`Unsupported event: ${name}`);
    }
    this.drainAll();
  }

  snapshot(): Record<string, Object | null> {
    const vm = this.reqFlow();
    const st = vm.state;
    const hud = vm.hudController.state;
    const focusedEditor = st.focusedMedia !== null ? st.editorStateMap.get(st.focusedMedia.uri) : undefined;
    const timelineVisible = vm.currentRoute === 'Edit' &&
      focusedEditor !== undefined &&
      focusedEditor.kind === 'VideoTrim' &&
      AppDependencies.environmentConfig.videoTranscodeAvailable;

    let sizeHintText: string | null = null;
    if (timelineVisible && focusedEditor !== undefined && focusedEditor.videoTrimData !== null) {
      const durUs = focusedEditor.videoTrimData.durationUs;
      const quality = TranscodingQuality.createFromQualityTiers(st.videoTranscodingTiers, Math.floor(durUs / 1000));
      sizeHintText = `${formatDurationAsClock(durUs)} • ${formatBytesUnitString(quality.byteCountEstimate)}`;
    }

    const items: Record<string, Object | null>[] = [];
    for (let i = 0; i < st.selectedMedia.length; i++) {
      const m = st.selectedMedia[i];
      const ed = st.editorStateMap.get(m.uri);
      const trim = ed !== undefined ? ed.videoTrimData : null;
      items.push({
        'uri': m.uri,
        'contentType': m.contentType,
        'caption': m.caption,
        'editorKind': ed !== undefined ? ed.kind : null,
        'isDurationEdited': trim !== null ? trim.isDurationEdited : false,
        'startTimeUs': trim !== null ? trim.startTimeUs : 0,
        'endTimeUs': trim !== null ? trim.endTimeUs : 0,
        'totalDurationUs': trim !== null ? trim.totalInputDurationUs : 0,
        'maxDurationUs': ed !== undefined ? ed.maxDurationUs : 0,
        'isMuted': trim !== null ? trim.isMuted : false
      });
    }

    const tooltip: Record<string, Object | null> = {
      'visible': false,
      'handle': null,
      'formattedTime': null,
      'trimmedDurationFormatted': null,
      'handleCenterX': null
    };

    const trimBar: Record<string, Object | null> = {
      'source': null,
      'durationUs': null,
      'startUs': 0,
      'endUs': 0,
      'playheadUs': 0,
      'maxRangeUs': null,
      'isTrimmed': false,
      'isDragging': false,
      'activeDrag': null,
      'pressedHandle': null,
      'lastPressedHandle': null,
      'decodedThumbnailCount': 0,
      'totalThumbnailSlots': 0,
      'preloadedUris': [],
      'cachedStripUris': [],
      'tooltip': tooltip
    };

    const player: Record<string, Object | null> = {
      'uri': vm.videoPlayer.uri,
      'isPlaying': vm.videoPlayer.isPlaying,
      'playbackPositionUs': vm.videoPlayer.playbackPositionMs * 1000,
      'clippedStartUs': vm.videoPlayer.clippedStartUs,
      'clippedEndUs': vm.videoPlayer.clippedEndUs
    };

    const tr = vm.transcodeSnapshot;
    const transcode: Record<string, Object | null> = {
      'status': tr.status,
      'abortReason': tr.abortReason,
      'forceReleased': tr.forceReleased,
      'abandonedWorker': tr.abandonedWorker,
      'progressPercent': tr.progressPercent,
      'activeUri': tr.activeUri
    };

    const camera: Record<string, Object | null> = {
      'multiCaptureMode': 'NONE',
      'isMultiCaptureEnabled': false,
      'multiCaptureToggleVisible': false,
      'selectedCameraMode': hud.selectedCaptureMode,
      'isRecording': hud.isRecording,
      'selectedMediaCount': st.selectedMedia.length,
      'canDisplayNextButton': st.selectedMedia.length > 0 && !hud.isRecording
    };
    const tray: Record<string, Object | null> = {
      'count': st.selectedMedia.length,
      'maxSelection': st.maxSelection,
      'isSelectionRejected': st.isSelectionRejected,
      'focusedUri': st.focusedMedia !== null ? st.focusedMedia.uri : null,
      'items': items
    };
    const edit: Record<string, Object | null> = {
      'timelineVisible': timelineVisible,
      'sentMediaQuality': st.sentMediaQuality,
      'isViewOnceEnabled': st.isViewOnceEnabled,
      'message': st.message,
      'isSending': st.isSending,
      'isSent': st.isSent,
      'sizeHintText': sizeHintText,
      'trimBar': trimBar,
      'player': player
    };
    const result: Record<string, Object | null> = {
      'currentRoute': vm.currentRoute,
      'backStack': vm.backStack.slice(),
      'camera': camera,
      'tray': tray,
      'edit': edit,
      'transcode': transcode
    };
    return result;
  }

  effects(): Record<string, Object | null>[] {
    return this.log.rows;
  }

  invokedMethods(): string[] {
    return this.trace.slice();
  }
}
