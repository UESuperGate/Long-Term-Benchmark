import {
  PrivacyBannerPendingAction
} from '../model/PrivacyBannerDialog/PrivacyBannerTypes';

@ObservedV2
export class PrivacyBannerDialogViewModel {
  @Trace analyticsSwitchEnabled: boolean = true;
  @Trace loading: boolean = false;
  @Trace showError: boolean = false;
  @Trace pendingAction: PrivacyBannerPendingAction = PrivacyBannerPendingAction.NONE;
  @Trace settingsErrorRequestedValue: boolean = false;

  private initialUserPreference: boolean = true;
  /** TODO(data-layer): PrivacySettingsRepository.isUserWPCOM() */
  private mockIsWpComUser: boolean = false;
  /** TODO(data-layer): simulate updateTracksSetting failure for QA */
  private mockRemoteSaveFails: boolean = false;

  start(): void {
    // TODO(data-layer): !analyticsTrackerWrapper.hasUserOptedOut (PrivacyBannerViewModel.kt:25-28)
    const hasUserOptedOut: boolean = false;
    this.analyticsSwitchEnabled = !hasUserOptedOut;
    this.initialUserPreference = this.analyticsSwitchEnabled;
    this.loading = false;
    this.showError = false;
    this.pendingAction = PrivacyBannerPendingAction.NONE;
    // TODO(data-layer): Stat.PRIVACY_CHOICES_BANNER_PRESENTED
  }

  consumePendingAction(): PrivacyBannerPendingAction {
    const action = this.pendingAction;
    this.pendingAction = PrivacyBannerPendingAction.NONE;
    return action;
  }

  onAnalyticsEnabledChanged(isEnabled: boolean): void {
    this.analyticsSwitchEnabled = isEnabled;
  }

  onSettingsPressed(): void {
    // TODO(data-layer): Stat.PRIVACY_CHOICES_BANNER_SETTINGS_BUTTON_TAPPED
    const analyticsEnabled = this.analyticsSwitchEnabled;
    if (analyticsEnabled === this.initialUserPreference) {
      this.persistBannerDismissed();
      this.pendingAction = PrivacyBannerPendingAction.SHOW_SETTINGS;
      return;
    }
    this.applyAnalyticsPreference(analyticsEnabled, true);
  }

  onSavePressed(): void {
    // TODO(data-layer): Stat.PRIVACY_CHOICES_BANNER_SAVE_BUTTON_TAPPED
    this.applyAnalyticsPreference(this.analyticsSwitchEnabled, false);
  }

  private applyAnalyticsPreference(analyticsEnabled: boolean, navigateToSettings: boolean): void {
    if (this.mockIsWpComUser) {
      this.loading = true;
      this.showError = false;
      setTimeout(() => {
        this.loading = false;
        if (this.mockRemoteSaveFails) {
          if (navigateToSettings) {
            this.settingsErrorRequestedValue = analyticsEnabled;
            this.pendingAction = PrivacyBannerPendingAction.SHOW_ERROR_ON_SETTINGS;
          } else {
            this.showError = true;
          }
          return;
        }
        this.onRemoteSaveSuccess(analyticsEnabled, navigateToSettings);
      }, 400);
      return;
    }
    this.onRemoteSaveSuccess(analyticsEnabled, navigateToSettings);
  }

  private onRemoteSaveSuccess(analyticsEnabled: boolean, navigateToSettings: boolean): void {
    this.persistBannerDismissed();
    // TODO(data-layer): analyticsTrackerWrapper.hasUserOptedOut = !analyticsEnabled
    this.initialUserPreference = analyticsEnabled;
    if (navigateToSettings) {
      this.pendingAction = PrivacyBannerPendingAction.SHOW_SETTINGS;
    } else {
      this.pendingAction = PrivacyBannerPendingAction.DISMISS;
    }
  }

  private persistBannerDismissed(): void {
    // TODO(data-layer): appPrefsWrapper.savedPrivacyBannerSettings = true
  }

}