/** Android VoiceToContentUIStateType */
export type VoiceToContentUIStateType =
  | 'initializing'
  | 'ready_to_record'
  | 'ineligible_for_feature'
  | 'recording'
  | 'processing'
  | 'error';

export class HeaderUIModel {
  labelRes: Resource = $r('app.string.voice_to_content_base_header_label');
  onClose: () => void = () => {};
}

export class SecondaryHeaderUIModel {
  labelRes: Resource = $r('app.string.voice_to_content_secondary_header_label');
  isLabelVisible: boolean = true;
  isProgressIndicatorVisible: boolean = false;
  requestsAvailable: string = '0';
  timeMaxDurationInSeconds: number = 0;
  isTimeElapsedVisible: boolean = false;
}

export class RecordingPanelUIModel {
  onMicTap: (() => void) | null = null;
  onStopTap: (() => void) | null = null;
  onPauseRecording: (() => void) | null = null;
  onResumeRecording: (() => void) | null = null;
  isEligibleForFeature: boolean = false;
  hasPermission: boolean = false;
  onRequestPermission: (() => void) | null = null;
  isRecordEnabled: boolean = false;
  isEnabled: boolean = false;
  ineligibleMessageRes: Resource = $r('app.string.voice_to_content_ineligible');
  upgradeMessageRes: Resource = $r('app.string.voice_to_content_upgrade');
  upgradeUrl: string | null = null;
  onLinkTap: ((url: string) => void) | null = null;
  actionLabelRes: Resource = $r('app.string.voice_to_content_begin_recording_label');
}

export class ErrorUiModel {
  errorMessageRes: Resource = $r('app.string.voice_to_content_generic_error');
  allowRetry: boolean = false;
  onRetryTap: (() => void) | null = null;
}

@ObservedV2
export class VoiceToContentUiState {
  @Trace uiStateType: VoiceToContentUIStateType = 'initializing';
  @Trace header: HeaderUIModel = new HeaderUIModel();
  @Trace secondaryHeader: SecondaryHeaderUIModel | null = null;
  @Trace recordingPanel: RecordingPanelUIModel | null = null;
  @Trace errorPanel: ErrorUiModel | null = null;
}

/** Android RecordingUpdate fields used by the UI */
@ObservedV2
export class RecordingUpdate {
  @Trace remainingTimeInSeconds: number = -1;
  @Trace amplitude: number = 0;
}

/** Mock site for LaunchEditPost */
export class VoiceToContentSiteRef {
  siteId: number = 1;
  name: string = 'Mock Site';
}

export enum VoiceToContentPendingAction {
  NONE = 0,
  DISMISS = 1,
  REQUEST_PERMISSION = 2,
  LAUNCH_EDIT_POST = 3,
  LAUNCH_EXTERNAL_BROWSER = 4
}

export class VoiceToContentEditPostPayload {
  site: VoiceToContentSiteRef = new VoiceToContentSiteRef();
  content: string = '';
}