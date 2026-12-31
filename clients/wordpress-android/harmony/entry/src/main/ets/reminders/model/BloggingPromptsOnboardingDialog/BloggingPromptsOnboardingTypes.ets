export enum BloggingPromptsOnboardingDialogType {
  ONBOARDING = 'ONBOARDING',
  INFORMATION = 'INFORMATION'
}

export enum BloggingPromptsOnboardingPendingAction {
  NONE = 'NONE',
  DISMISS = 'DISMISS',
  OPEN_EDITOR = 'OPEN_EDITOR',
  OPEN_SITE_PICKER = 'OPEN_SITE_PICKER',
  OPEN_REMINDERS_INTRO = 'OPEN_REMINDERS_INTRO'
}

export class BloggingPromptsOnboardingReadyUi {
  promptText: Resource = $r('app.string.blogging_prompts_onboarding_card_prompt');
  primaryButtonLabel: Resource = $r('app.string.blogging_prompts_onboarding_try_it_now');
  isPrimaryButtonVisible: boolean = true;
  secondaryButtonLabel: Resource = $r('app.string.blogging_prompts_onboarding_remind_me');
  isSecondaryButtonVisible: boolean = true;
  showRespondentsRow: boolean = true;
}