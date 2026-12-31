import {
  BloggingPromptsOnboardingDialogType,
  BloggingPromptsOnboardingPendingAction,
  BloggingPromptsOnboardingReadyUi
} from '../model/BloggingPromptsOnboardingDialog/BloggingPromptsOnboardingTypes';

@ObservedV2
export class BloggingPromptsOnboardingDialogViewModel {
  @Trace readyUi: BloggingPromptsOnboardingReadyUi = new BloggingPromptsOnboardingReadyUi();
  @Trace pendingAction: BloggingPromptsOnboardingPendingAction = BloggingPromptsOnboardingPendingAction.NONE;
  @Trace pendingPromptId: number = 0;
  @Trace pendingSiteLocalId: number = 0;
  @Trace pendingSitePickerPreselectId: number = 0;
  @Trace snackbarMessage: Resource | null = null;

  private dialogType: BloggingPromptsOnboardingDialogType = BloggingPromptsOnboardingDialogType.ONBOARDING;
  private hasTrackedScreenShown: boolean = false;
  private isFirstBloggingPromptsOnboarding: boolean = true;

  /** TODO(data-layer): AppPrefs.getIsFirstBloggingPromptsOnboarding — default true on first run */
  private mockIsFirstBloggingPromptsOnboarding: boolean = true;
  /** TODO(data-layer): selected site + BloggingPromptsStore prompt for today */
  private mockTodayPromptId: number = 42;
  private mockPromptAvailable: boolean = true;
  /** TODO(data-layer): SiteStore.sitesCount */
  private mockSitesCount: number = 1;
  /** TODO(data-layer): SiteStore.sites.firstOrNull()?.id */
  private mockDefaultSiteLocalId: number = 1;
  /** TODO(data-layer): SelectedSiteRepository.getSelectedSite()?.id */
  private mockSelectedSiteLocalId: number = 1;

  start(type: BloggingPromptsOnboardingDialogType): void {
    if (!this.hasTrackedScreenShown) {
      this.hasTrackedScreenShown = true;
      // TODO(data-layer): BloggingPromptsOnboardingAnalyticsTracker.trackScreenShown
    }
    if (type === BloggingPromptsOnboardingDialogType.ONBOARDING) {
      this.isFirstBloggingPromptsOnboarding = this.mockIsFirstBloggingPromptsOnboarding;
      // TODO(data-layer): SaveFirstBloggingPromptsOnboardingUseCase(isFirstTime = false)
      this.mockIsFirstBloggingPromptsOnboarding = false;
    }
    this.dialogType = type;
    this.readyUi = this.mapReady(type);
    this.snackbarMessage = null;
    this.pendingAction = BloggingPromptsOnboardingPendingAction.NONE;
  }

  consumePendingAction(): BloggingPromptsOnboardingPendingAction {
    const action = this.pendingAction;
    this.pendingAction = BloggingPromptsOnboardingPendingAction.NONE;
    return action;
  }

  clearSnackbar(): void {
    this.snackbarMessage = null;
  }

  onClosePressed(): void {
    // TODO(data-layer): FeatureIntroductionViewModel.onCloseButtonClick + Stat.BLOGGING_PROMPTS_INTRODUCTION_SCREEN_DISMISSED
    this.pendingAction = BloggingPromptsOnboardingPendingAction.DISMISS;
  }

  onPrimaryButtonPressed(): void {
    if (this.dialogType === BloggingPromptsOnboardingDialogType.ONBOARDING) {
      // TODO(data-layer): analyticsTracker.trackTryItNowClicked
      if (!this.mockPromptAvailable) {
        this.snackbarMessage = $r('app.string.blogging_prompts_onboarding_prompts_loading');
        return;
      }
      this.pendingPromptId = this.mockTodayPromptId;
      this.pendingAction = BloggingPromptsOnboardingPendingAction.OPEN_EDITOR;
      return;
    }
    // TODO(data-layer): analyticsTracker.trackGotItClicked
    this.pendingAction = BloggingPromptsOnboardingPendingAction.DISMISS;
  }

  onSecondaryButtonPressed(): void {
    // TODO(data-layer): analyticsTracker.trackRemindMeClicked
    if (this.mockSitesCount > 1 && this.isFirstBloggingPromptsOnboarding) {
      this.pendingSitePickerPreselectId = this.mockSelectedSiteLocalId;
      this.pendingAction = BloggingPromptsOnboardingPendingAction.OPEN_SITE_PICKER;
      return;
    }
    this.pendingSiteLocalId = this.mockDefaultSiteLocalId;
    this.pendingAction = BloggingPromptsOnboardingPendingAction.OPEN_REMINDERS_INTRO;
  }

  /** Host calls after ChooseSitePage returns RESULT_OK (BloggingPromptsOnboardingDialogFragment.kt:52-58). */
  onSiteSelected(selectedSiteLocalId: number): void {
    this.pendingSiteLocalId = selectedSiteLocalId;
    this.pendingAction = BloggingPromptsOnboardingPendingAction.OPEN_REMINDERS_INTRO;
  }

  private mapReady(type: BloggingPromptsOnboardingDialogType): BloggingPromptsOnboardingReadyUi {
    const ready = new BloggingPromptsOnboardingReadyUi();
    ready.promptText = $r('app.string.blogging_prompts_onboarding_card_prompt');
    ready.isPrimaryButtonVisible = true;
    ready.showRespondentsRow = true;
    ready.secondaryButtonLabel = $r('app.string.blogging_prompts_onboarding_remind_me');
    if (type === BloggingPromptsOnboardingDialogType.ONBOARDING) {
      ready.primaryButtonLabel = $r('app.string.blogging_prompts_onboarding_try_it_now');
      ready.isSecondaryButtonVisible = true;
    } else {
      ready.primaryButtonLabel = $r('app.string.blogging_prompts_onboarding_got_it');
      ready.isSecondaryButtonVisible = false;
    }
    return ready;
  }
}