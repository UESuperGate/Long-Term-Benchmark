import {
  JetpackPoweredHostTab,
  JetpackPoweredPendingAction
} from '../model/JetpackPoweredBottomSheet/JetpackPoweredTypes';

@ObservedV2
export class JetpackPoweredBottomSheetViewModel {
  @Trace showSecondaryButton: boolean = false;
  @Trace showPrimaryButton: boolean = true;
  @Trace titleRes: Resource = $r('app.string.wp_jetpack_powered_better_with_jetpack');
  @Trace captionRes: Resource = $r('app.string.wp_jetpack_powered_features');
  @Trace primaryButtonRes: Resource = $r('app.string.wp_jetpack_get_new_jetpack_app');
  @Trace secondaryButtonRes: Resource = $r('app.string.wp_jetpack_continue_to_stats');
  @Trace primaryButtonColor: Resource = $r('app.color.jetpack_green_50');
  @Trace lottieRawName: string = 'wp2jp_left';
  @Trace shouldRenderContent: boolean = true;
  @Trace useFullHeightLayout: boolean = false;
  @Trace pendingAction: JetpackPoweredPendingAction = JetpackPoweredPendingAction.NONE;

  initialize(fullScreen: boolean, hostTab: JetpackPoweredHostTab, isRtlLayout: boolean): void {
    this.useFullHeightLayout = fullScreen;
    if (fullScreen) {
      this.primaryButtonColor = $r('app.color.jetpack_green_40');
      this.showSecondaryButton = true;
      switch (hostTab) {
        case JetpackPoweredHostTab.MY_SITE:
          this.lottieRawName = isRtlLayout ? 'jp_stats_rtl' : 'jp_stats_left';
          this.titleRes = $r('app.string.wp_jetpack_powered_stats_powered_by_jetpack');
          this.captionRes = $r('app.string.wp_jetpack_powered_stats_powered_by_jetpack_caption');
          this.secondaryButtonRes = $r('app.string.wp_jetpack_continue_to_stats');
          break;
        case JetpackPoweredHostTab.READER:
          this.lottieRawName = isRtlLayout ? 'jp_reader_rtl' : 'jp_reader_left';
          this.titleRes = $r('app.string.wp_jetpack_powered_reader_powered_by_jetpack');
          this.captionRes = $r('app.string.wp_jetpack_powered_reader_powered_by_jetpack_caption');
          this.secondaryButtonRes = $r('app.string.wp_jetpack_continue_to_reader');
          break;
        case JetpackPoweredHostTab.NOTIFS:
          this.lottieRawName = isRtlLayout ? 'jp_notifications_rtl' : 'jp_notifications_left';
          this.titleRes = $r('app.string.wp_jetpack_powered_notifications_powered_by_jetpack');
          this.captionRes = $r('app.string.wp_jetpack_powered_notifications_powered_by_jetpack_caption');
          this.secondaryButtonRes = $r('app.string.wp_jetpack_continue_to_notifications');
          break;
        case JetpackPoweredHostTab.ME:
          // JetpackPoweredBottomSheetFragment.kt:111-113 — expanded branch leaves defaults unset.
          this.shouldRenderContent = false;
          this.showPrimaryButton = false;
          this.showSecondaryButton = false;
          break;
        default:
          break;
      }
    } else {
      this.lottieRawName = isRtlLayout ? 'wp2jp_rtl' : 'wp2jp_left';
      this.showSecondaryButton = false;
    }
    // TODO(data-layer): jetpackBrandingUtils.trackGetJetpackAppTapped / trackDismissTapped on actions
  }

  consumePendingAction(): JetpackPoweredPendingAction {
    const action = this.pendingAction;
    this.pendingAction = JetpackPoweredPendingAction.NONE;
    return action;
  }

  openJetpackAppDownloadLink(): void {
    this.pendingAction = JetpackPoweredPendingAction.OPEN_PLAY_STORE;
  }

  dismissBottomSheet(): void {
    this.pendingAction = JetpackPoweredPendingAction.DISMISS;
  }

}