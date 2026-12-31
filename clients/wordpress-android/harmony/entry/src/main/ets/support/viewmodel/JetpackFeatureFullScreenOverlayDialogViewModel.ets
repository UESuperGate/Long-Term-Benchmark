import {
  JetpackFeatureCollectionOverlaySource,
  JetpackOverlayPendingAction,
  overlaySourceFromLabel
} from '../model/JetpackFeatureFullScreenOverlayDialog/JetpackOverlayTypes';

@ObservedV2
export class JetpackFeatureFullScreenOverlayDialogViewModel {
  @Trace showIllustration: boolean = true;
  @Trace showTitle: boolean = true;
  @Trace showCaption: boolean = true;
  @Trace showMigrationText: boolean = false;
  @Trace showPrimaryButton: boolean = true;
  @Trace showSecondaryButton: boolean = true;
  @Trace showCloseButton: boolean = true;
  @Trace titleRes: Resource = $r('app.string.wp_jetpack_deep_link_overlay_title');
  @Trace captionRes: Resource = $r('app.string.wp_jetpack_deep_link_overlay_description');
  @Trace migrationRes: Resource = $r('app.string.wp_jetpack_feature_removal_overlay_migration_helper_text');
  @Trace primaryButtonRes: Resource = $r('app.string.wp_jetpack_deep_link_open_in_jetpack');
  @Trace secondaryButtonRes: Resource = $r('app.string.wp_jetpack_deep_link_open_in_wordpress');
  @Trace lottieRawName: string = 'wp2jp_left';
  @Trace shouldRenderContent: boolean = true;
  @Trace pendingAction: JetpackOverlayPendingAction = JetpackOverlayPendingAction.NONE;
  private isDeepLinkOverlay: boolean = false;
  private overlaySource: JetpackFeatureCollectionOverlaySource =
    JetpackFeatureCollectionOverlaySource.UNSPECIFIED;

  initialize(isDeepLinkOverlay: boolean, featureCollectionSourceLabel: string, isRtlLayout: boolean): void {
    this.isDeepLinkOverlay = isDeepLinkOverlay;
    this.lottieRawName = isRtlLayout ? 'wp2jp_rtl' : 'wp2jp_left';
    this.overlaySource = overlaySourceFromLabel(featureCollectionSourceLabel);
    // TODO(data-layer): shouldHideJetpackFeatures = !buildConfigWrapper.isJetpackApp
    const shouldHideJetpackFeatures = true;
    if (isDeepLinkOverlay) {
      this.applyDeepLinkPhase();
      // TODO(data-layer): jetpackFeatureRemovalOverlayUtil.trackDeepLinkOverlayShown()
      return;
    }
    if (!shouldHideJetpackFeatures) {
      this.shouldRenderContent = false;
      this.queueDismiss();
      return;
    }
    this.applyFeatureCollectionPhase();
    // TODO(data-layer): onFeatureCollectionOverlayShown(overlaySource) and analytics
    if (this.overlaySource === JetpackFeatureCollectionOverlaySource.APP_OPEN) {
      // TODO(data-layer): jetpackFeatureOverlayShownTracker.setFeatureCollectionOverlayShown()
    }
  }

  consumePendingAction(): JetpackOverlayPendingAction {
    const action = this.pendingAction;
    this.pendingAction = JetpackOverlayPendingAction.NONE;
    return action;
  }

  openJetpackAppDownloadLink(): void {
    if (this.isDeepLinkOverlay) {
      this.pendingAction = JetpackOverlayPendingAction.FORWARD_TO_JETPACK;
      // TODO(data-layer): trackInstallJetpackTappedInDeepLinkOverlay()
    } else {
      this.pendingAction = JetpackOverlayPendingAction.OPEN_PLAY_STORE;
      // TODO(data-layer): trackInstallJetpackTappedInFeatureCollectionOverlay(overlaySource)
    }
    this.queueDismiss();
  }

  continueToFeature(): void {
    // TODO(data-layer): trackBottomSheetDismissedInFeatureCollectionOverlay(CONTINUE_BUTTON)
    this.queueDismiss();
  }

  closeBottomSheet(): void {
    // TODO(data-layer): trackBottomSheetDismissedInDeepLinkOverlay(CLOSE_BUTTON) or feature collection CLOSE
    this.queueDismiss();
  }

  private queueDismiss(): void {
    if (this.pendingAction === JetpackOverlayPendingAction.NONE) {
      this.pendingAction = JetpackOverlayPendingAction.DISMISS;
    }
  }

  private applyDeepLinkPhase(): void {
    this.showIllustration = true;
    this.showTitle = true;
    this.showCaption = true;
    this.showMigrationText = false;
    this.showPrimaryButton = true;
    this.showSecondaryButton = true;
    this.showCloseButton = true;
    this.titleRes = $r('app.string.wp_jetpack_deep_link_overlay_title');
    this.captionRes = $r('app.string.wp_jetpack_deep_link_overlay_description');
    this.primaryButtonRes = $r('app.string.wp_jetpack_deep_link_open_in_jetpack');
    this.secondaryButtonRes = $r('app.string.wp_jetpack_deep_link_open_in_wordpress');
  }

  private applyFeatureCollectionPhase(): void {
    this.showIllustration = true;
    this.showTitle = true;
    this.showCaption = true;
    this.showMigrationText = true;
    this.showPrimaryButton = true;
    this.showSecondaryButton = true;
    this.showCloseButton = false;
    this.titleRes = $r('app.string.wp_jetpack_feature_removal_phase_self_hosted_users_title');
    this.captionRes = $r('app.string.wp_jetpack_feature_removal_phase_self_hosted_users_description');
    this.migrationRes = $r('app.string.wp_jetpack_feature_removal_overlay_migration_helper_text');
    this.primaryButtonRes = $r('app.string.wp_jetpack_feature_removal_overlay_switch_to_the_jetpack_app');
    this.secondaryButtonRes = $r('app.string.wp_jetpack_feature_removal_overlay_continue_without_jetpack');
  }
}