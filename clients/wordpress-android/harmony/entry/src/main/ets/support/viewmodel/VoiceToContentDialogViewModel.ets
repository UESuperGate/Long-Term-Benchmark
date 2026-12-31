import {
  ErrorUiModel,
  HeaderUIModel,
  RecordingPanelUIModel,
  RecordingUpdate,
  SecondaryHeaderUIModel,
  VoiceToContentEditPostPayload,
  VoiceToContentPendingAction,
  VoiceToContentSiteRef,
  VoiceToContentUIStateType,
  VoiceToContentUiState
} from '../model/VoiceToContentDialog/VoiceToContentTypes';

/** Android RecordingStrategy.VoiceToContentRecordingStrategy.maxDuration (5 min) */
const MAX_RECORDING_SECONDS: number = 300;

/**
 * VoiceToContentViewModel behavior with mock prepare/record/upload (VoiceToContentViewModel.kt).
 */
@ObservedV2
export class VoiceToContentDialogViewModel {
  @Trace state: VoiceToContentUiState = new VoiceToContentUiState();
  @Trace recordingUpdate: RecordingUpdate = new RecordingUpdate();
  @Trace isRecording: boolean = false;
  @Trace isPaused: boolean = false;
  // STATE-UNREAD: bindSheet enableOutsideInteractive mirrors dialog.setCanceledOnTouchOutside (VoiceToContentDialogFragment.kt:97-98)
  @Trace cancelableOutsideTouch: boolean = true;
  @Trace pendingAction: VoiceToContentPendingAction = VoiceToContentPendingAction.NONE;
  @Trace showPermissionDeniedDialog: boolean = false;
  @Trace externalBrowserUrl: string = '';

  private started: boolean = false;
  private recordingTimer: number = -1;
  private mockHasPermission: boolean = false;
  // TODO(data-layer): Jetpack app gate from BuildConfig + VoiceToContentFeatureConfig
  private voiceToContentEnabled: boolean = true;
  private editPostPayload: VoiceToContentEditPostPayload = new VoiceToContentEditPostPayload();

  start(): void {
    if (!this.voiceToContentEnabled) {
      this.transitionToError($r('app.string.voice_to_content_generic_error'), false);
      return;
    }
    if (!this.started) {
      this.started = true;
    }
    this.transitionToInitializing();
    // TODO(data-layer): prepareVoiceToContentUseCase.execute(site)
    setTimeout(() => {
      this.transitionToReadyToRecordOrIneligible(true, '10', 'https://wordpress.com/plans');
    }, 400);
  }

  onBottomSheetClosed(): void {
    this.stopRecordingTimer();
    this.isRecording = false;
    this.isPaused = false;
  }

  onPermissionGranted(): void {
    this.mockHasPermission = true;
    this.startRecording();
  }

  showRecordingPermissionRationale(): void {
    this.showPermissionDeniedDialog = true;
  }

  dismissPermissionDeniedDialog(): void {
    this.showPermissionDeniedDialog = false;
  }

  pauseRecording(): void {
    if (!this.isRecording) {
      return;
    }
    this.isPaused = true;
    this.stopRecordingTimer();
  }

  resumeRecording(): void {
    if (!this.isPaused) {
      return;
    }
    this.isPaused = false;
    if (this.isRecording) {
      this.startRecordingTimer();
    }
  }

  consumePendingAction(): VoiceToContentPendingAction {
    const action = this.pendingAction;
    this.pendingAction = VoiceToContentPendingAction.NONE;
    return action;
  }

  takeEditPostPayload(): VoiceToContentEditPostPayload {
    return this.editPostPayload;
  }

  private transitionToInitializing(): void {
    const header = new HeaderUIModel();
    header.onClose = () => this.onClose();
    const secondary = new SecondaryHeaderUIModel();
    secondary.isProgressIndicatorVisible = true;
    const panel = new RecordingPanelUIModel();
    panel.isEnabled = false;
    panel.actionLabelRes = $r('app.string.voice_to_content_begin_recording_label');

    this.state.uiStateType = 'initializing';
    this.state.header = header;
    this.state.secondaryHeader = secondary;
    this.state.recordingPanel = panel;
    this.state.errorPanel = null;
  }

  private transitionToReadyToRecordOrIneligible(
    eligible: boolean,
    requestsAvailable: string,
    upgradeUrl: string
  ): void {
    const uiType: VoiceToContentUIStateType =
      eligible ? 'ready_to_record' : 'ineligible_for_feature';
    const secondary = this.state.secondaryHeader ?? new SecondaryHeaderUIModel();
    secondary.requestsAvailable = requestsAvailable;
    secondary.isProgressIndicatorVisible = false;

    const panel = this.state.recordingPanel ?? new RecordingPanelUIModel();
    panel.isEnabled = eligible;
    panel.isEligibleForFeature = eligible;
    panel.hasPermission = this.mockHasPermission;
    panel.onMicTap = () => this.onMicTap();
    panel.onRequestPermission = () => this.onRequestPermission();
    panel.upgradeUrl = upgradeUrl;
    panel.onLinkTap = (url: string) => this.onLinkTap(url);

    this.state.uiStateType = uiType;
    this.state.secondaryHeader = secondary;
    this.state.recordingPanel = panel;
    this.state.errorPanel = null;
  }

  private transitionToRecording(): void {
    const header = this.state.header;
    header.labelRes = $r('app.string.voice_to_content_recording_label');
    const secondary = this.state.secondaryHeader ?? new SecondaryHeaderUIModel();
    secondary.isTimeElapsedVisible = true;
    secondary.timeMaxDurationInSeconds = MAX_RECORDING_SECONDS;
    secondary.isLabelVisible = false;

    const panel = this.state.recordingPanel ?? new RecordingPanelUIModel();
    panel.onStopTap = () => this.onStopTap();
    panel.hasPermission = true;
    panel.actionLabelRes = $r('app.string.voice_to_content_done_label');
    panel.onResumeRecording = () => this.resumeRecording();
    panel.onPauseRecording = () => this.pauseRecording();

    this.state.uiStateType = 'recording';
    this.state.header = header;
    this.state.secondaryHeader = secondary;
    this.state.recordingPanel = panel;
    this.cancelableOutsideTouch = false;
    this.isRecording = true;
    this.isPaused = false;
    this.recordingUpdate.remainingTimeInSeconds = MAX_RECORDING_SECONDS;
    this.recordingUpdate.amplitude = 0.35;
    this.startRecordingTimer();
  }

  private transitionToProcessing(): void {
    this.stopRecordingTimer();
    this.isRecording = false;
    const header = this.state.header;
    header.labelRes = $r('app.string.voice_to_content_processing');
    this.state.uiStateType = 'processing';
    this.state.header = header;
    this.state.secondaryHeader = null;
    this.state.recordingPanel = null;
    // TODO(data-layer): voiceToContentUseCase.execute(site, file)
    setTimeout(() => {
      const site = new VoiceToContentSiteRef();
      this.editPostPayload = new VoiceToContentEditPostPayload();
      this.editPostPayload.site = site;
      this.editPostPayload.content = 'Mock voice-generated post body.';
      this.pendingAction = VoiceToContentPendingAction.LAUNCH_EDIT_POST;
    }, 800);
  }

  private transitionToError(errorRes: Resource, allowRetry: boolean): void {
    this.stopRecordingTimer();
    this.isRecording = false;
    const header = this.state.header;
    header.labelRes = $r('app.string.voice_to_content_error_label');
    const errorPanel = new ErrorUiModel();
    errorPanel.errorMessageRes = errorRes;
    errorPanel.allowRetry = allowRetry;
    errorPanel.onRetryTap = () => this.onRetryTap();
    this.state.uiStateType = 'error';
    this.state.header = header;
    this.state.secondaryHeader = null;
    this.state.recordingPanel = null;
    this.state.errorPanel = errorPanel;
    this.cancelableOutsideTouch = true;
  }

  private onMicTap(): void {
    this.startRecording();
  }

  private onStopTap(): void {
    this.transitionToProcessing();
  }

  private onClose(): void {
    if (this.isRecording || this.isPaused) {
      this.stopRecordingTimer();
      this.isRecording = false;
    }
    this.pendingAction = VoiceToContentPendingAction.DISMISS;
  }

  private onRetryTap(): void {
    this.transitionToInitializing();
    this.start();
  }

  private onLinkTap(url: string): void {
    this.externalBrowserUrl = url;
    this.pendingAction = VoiceToContentPendingAction.LAUNCH_EXTERNAL_BROWSER;
  }

  private onRequestPermission(): void {
    this.pendingAction = VoiceToContentPendingAction.REQUEST_PERMISSION;
  }

  private startRecording(): void {
    if (!this.mockHasPermission) {
      this.pendingAction = VoiceToContentPendingAction.REQUEST_PERMISSION;
      return;
    }
    this.transitionToRecording();
  }

  private startRecordingTimer(): void {
    this.stopRecordingTimer();
    this.recordingTimer = setInterval(() => {
      if (this.recordingUpdate.remainingTimeInSeconds > 0) {
        this.recordingUpdate.remainingTimeInSeconds -= 1;
        this.recordingUpdate.amplitude = 0.15 + Math.random() * 0.7;
      }
      if (this.recordingUpdate.remainingTimeInSeconds <= 0) {
        this.onStopTap();
      }
    }, 1000);
  }

  private stopRecordingTimer(): void {
    if (this.recordingTimer >= 0) {
      clearInterval(this.recordingTimer);
      this.recordingTimer = -1;
    }
  }
}