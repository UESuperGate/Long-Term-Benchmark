import resourceManager from '@ohos.resourceManager';
import {
  BloggingReminderBottomSheetParams,
  BloggingReminderScreen,
  BloggingRemindersListItem,
  BloggingRemindersUiModel,
  ORDERED_DAYS,
  PrimaryButtonState,
  TextSpanPart
} from '../model/BloggingReminderBottomSheet/BloggingRemindersTypes';

const REFERENCE_MONDAY: Date = new Date(2024, 0, 1);

@ObservedV2
export class BloggingReminderBottomSheetViewModel {
  @Trace screen: BloggingReminderScreen = BloggingReminderScreen.SELECTION;
  @Trace uiItems: BloggingRemindersListItem[] = [];
  @Trace primaryButton: PrimaryButtonState | null = null;
  @Trace timePickerVisible: boolean = false;
  @Trace showBottomShadow: boolean = false;
  @Trace promptsFeatureAvailable: boolean = true;

  onDismiss: () => void = () => {};
  onShowBloggingPromptHelp: () => void = () => {};

  private model: BloggingRemindersUiModel = new BloggingRemindersUiModel(1, new Set(), 10, 0, false, true);
  private isFirstTimeFlow: boolean = false;
  private hasNotificationsPermission: boolean = true;
  private notificationsAlwaysDenied: boolean = false;
  private reminderCounts: string[] = [];

  start(params: BloggingReminderBottomSheetParams | undefined,
    resourceManager: resourceManager.ResourceManager): void {
    if (this.reminderCounts.length === 0) {
      this.reminderCounts =
        resourceManager.getStringArrayValueSync($r('app.strarray.blogging_reminders_count').id);
    }
    const siteId = params?.siteId ?? 1;
    // TODO(data-layer): load BloggingRemindersStore.bloggingRemindersModel(siteId)
    this.model = new BloggingRemindersUiModel(siteId, new Set(), 10, 0, false, true);
    this.isFirstTimeFlow = params?.isFirstTimeFlow ?? false;
    this.promptsFeatureAvailable = params?.promptsFeatureAvailable ?? true;
    this.screen = params?.initialScreen ?? BloggingReminderScreen.SELECTION;
    this.timePickerVisible = false;
    this.rebuildUi();
  }

  onBottomSheetDismissed(): void {
    // TODO(data-layer): BloggingRemindersAnalyticsTracker track dismiss/complete
  }

  onPrimaryButtonClick(): void {
    if (this.primaryButton === null || !this.primaryButton.enabled) {
      return;
    }
    switch (this.screen) {
      case BloggingReminderScreen.PROLOGUE:
      case BloggingReminderScreen.PROLOGUE_SETTINGS:
        this.isFirstTimeFlow = this.screen === BloggingReminderScreen.PROLOGUE;
        this.screen = BloggingReminderScreen.SELECTION;
        break;
      case BloggingReminderScreen.SELECTION:
        this.onSelectionConfirm();
        break;
      case BloggingReminderScreen.NOTIFICATIONS_PERMISSION:
        this.onPermissionButtonTapped();
        break;
      case BloggingReminderScreen.EPILOGUE:
        this.onBottomSheetDismissed();
        this.onDismiss();
        break;
      default:
        break;
    }
    this.rebuildUi();
  }

  onDayClick(index: number): void {
    const day = ORDERED_DAYS[index];
    const next = new Set(this.model.enabledDays);
    if (next.has(day)) {
      next.delete(day);
    } else {
      next.add(day);
    }
    this.model = new BloggingRemindersUiModel(
      this.model.siteId,
      next,
      this.model.hour,
      this.model.minute,
      this.model.isPromptIncluded,
      this.model.isPromptsCardEnabled
    );
    this.rebuildUi();
  }

  onTimeRowClick(): void {
    this.timePickerVisible = true;
  }

  onTimePickerDismissed(): void {
    this.timePickerVisible = false;
  }

  onTimeSelected(hour: number, minute: number): void {
    this.timePickerVisible = false;
    this.model = new BloggingRemindersUiModel(
      this.model.siteId,
      this.model.enabledDays,
      hour,
      minute,
      this.model.isPromptIncluded,
      this.model.isPromptsCardEnabled
    );
    this.rebuildUi();
  }

  getSelectedHour(): number {
    return this.model.hour;
  }

  getSelectedMinute(): number {
    return this.model.minute;
  }

  onPromptSwitchClick(): void {
    this.model = new BloggingRemindersUiModel(
      this.model.siteId,
      this.model.enabledDays,
      this.model.hour,
      this.model.minute,
      !this.model.isPromptIncluded,
      this.model.isPromptsCardEnabled
    );
    this.rebuildUi();
  }

  onPromptHelpClick(): void {
  // OVERLAY: BloggingPromptsOnboardingDialog — BloggingReminderBottomSheetFragment.kt:86
    this.onShowBloggingPromptHelp();
  }

  // SETTER-UNUSED: invoked from host after POST_NOTIFICATIONS grant (BloggingReminderBottomSheetFragment.kt:112-114)
  onPermissionGranted(): void {
    if (!this.hasNotificationsPermission) {
      this.hasNotificationsPermission = true;
      this.notificationsAlwaysDenied = false;
      if (this.screen === BloggingReminderScreen.NOTIFICATIONS_PERMISSION) {
        this.onSelectionConfirm();
        this.rebuildUi();
      }
    }
  }

  private onPermissionButtonTapped(): void {
    if (this.notificationsAlwaysDenied) {
      // UNWIRED: WPPermissionUtils.showNotificationsSettings — host should open system settings
    } else {
      // UNWIRED: request POST_NOTIFICATIONS — host/OS permission flow
    }
  }

  private onSelectionConfirm(): void {
    if (!this.checkPermission()) {
      return;
    }
    // TODO(data-layer): updateBloggingReminders, ReminderScheduler schedule/cancel
    this.screen = BloggingReminderScreen.EPILOGUE;
  }

  private checkPermission(): boolean {
    if (!this.hasNotificationsPermission && this.notificationsAlwaysDenied) {
      this.screen = BloggingReminderScreen.NOTIFICATIONS_PERMISSION;
      return false;
    }
    if (!this.hasNotificationsPermission) {
      // UNWIRED: request permission — fragment waits for callback
      return false;
    }
    return true;
  }

  private rebuildUi(): void {
    this.uiItems = this.buildItemsForScreen(this.screen);
    this.primaryButton = this.buildPrimaryButton(this.screen);
  }

  private buildItemsForScreen(screen: BloggingReminderScreen): BloggingRemindersListItem[] {
    switch (screen) {
      case BloggingReminderScreen.PROLOGUE:
        return this.buildPrologueItems(false);
      case BloggingReminderScreen.PROLOGUE_SETTINGS:
        return this.buildPrologueItems(true);
      case BloggingReminderScreen.SELECTION:
        return this.buildSelectionItems();
      case BloggingReminderScreen.NOTIFICATIONS_PERMISSION:
        return this.buildPermissionItems();
      case BloggingReminderScreen.EPILOGUE:
        return this.buildEpilogueItems();
      default:
        return [];
    }
  }

  private buildPrologueItems(fromSettings: boolean): BloggingRemindersListItem[] {
    const illustration = new BloggingRemindersListItem('ILLUSTRATION');
    illustration.illustrationMedia = $r('app.media.img_illustration_celebration_150dp');
    const title = new BloggingRemindersListItem('TITLE');
    title.titleRes = this.promptsFeatureAvailable
      ? $r('app.string.set_your_blogging_prompts_title')
      : $r('app.string.set_your_blogging_reminders_title');
    const body = new BloggingRemindersListItem('HIGH_EMPHASIS_TEXT');
    if (this.promptsFeatureAvailable) {
      body.bodyRes = $r('app.string.post_publishing_set_up_blogging_prompts_message');
    } else if (fromSettings) {
      body.bodyRes = $r('app.string.set_up_blogging_reminders_message');
    } else {
      body.bodyRes = $r('app.string.post_publishing_set_up_blogging_reminders_message');
    }
    return [illustration, title, body];
  }

  private buildSelectionItems(): BloggingRemindersListItem[] {
    const items: BloggingRemindersListItem[] = [];
    const illustration = new BloggingRemindersListItem('ILLUSTRATION');
    illustration.illustrationMedia = $r('app.media.img_illustration_calendar');
    items.push(illustration);
    const title = new BloggingRemindersListItem('TITLE');
    title.titleRes = $r('app.string.blogging_reminders_select_days');
    items.push(title);
    const subtitle = new BloggingRemindersListItem('LOW_EMPHASIS_TEXT');
    subtitle.bodyRes = $r('app.string.blogging_reminders_select_days_message');
    items.push(subtitle);
    const days = new BloggingRemindersListItem('DAY_BUTTONS');
    days.dayLabels = ORDERED_DAYS.map((_d, index) => this.dayShortLabel(index));
    days.daySelected = ORDERED_DAYS.map((d) => this.model.enabledDays.has(d));
    items.push(days);
    const nTimes = new BloggingRemindersListItem('LOW_EMPHASIS_TEXT');
    const count = this.model.enabledDays.size;
    if (count > 0) {
      const label = this.reminderCounts[count - 1] ?? '';
      nTimes.bodySpans = [
        new TextSpanPart(label, true),
        new TextSpanPart(' a week', false)
      ];
    } else {
      nTimes.bodyRes = $r('app.string.blogging_reminders_not_set');
      nTimes.mediumEmphasisInvisible = true;
    }
    items.push(nTimes);
    if (count > 0) {
      const time = new BloggingRemindersListItem('NOTIFICATION_TIME');
      time.timeLabel = this.formatNotificationTime(this.model.hour, this.model.minute);
      items.push(time);
      if (this.promptsFeatureAvailable) {
        const prompt = new BloggingRemindersListItem('PROMPT_SWITCH');
        prompt.promptToggled = this.model.isPromptIncluded;
        items.push(prompt);
      }
    }
    const tip = new BloggingRemindersListItem('TIP');
    tip.tipTitleRes = $r('app.string.blogging_reminders_tip');
    tip.tipMessageRes = $r('app.string.blogging_reminders_tip_message');
    items.push(tip);
    return items;
  }

  private buildPermissionItems(): BloggingRemindersListItem[] {
    const illustration = new BloggingRemindersListItem('ILLUSTRATION');
    illustration.illustrationMedia = $r('app.media.img_illustration_bell_yellow_96dp');
    const title = new BloggingRemindersListItem('TITLE');
    title.titleRes = $r('app.string.blogging_reminders_notifications_permission_title');
    const caption = new BloggingRemindersListItem('CAPTION');
    caption.captionRes = $r('app.string.blogging_reminders_notifications_permission_caption');
    const items: BloggingRemindersListItem[] = [illustration, title, caption];
    if (this.notificationsAlwaysDenied) {
      const body = new BloggingRemindersListItem('HIGH_EMPHASIS_TEXT');
      body.bodyRes = $r('app.string.blogging_reminders_notifications_permission_description', 'WordPress');
      items.push(body);
    }
    return items;
  }

  private buildEpilogueItems(): BloggingRemindersListItem[] {
    const illustration = new BloggingRemindersListItem('ILLUSTRATION');
    illustration.illustrationMedia = $r('app.media.img_illustration_bell_yellow_96dp');
    const title = new BloggingRemindersListItem('TITLE');
    const enabled = this.model.enabledDays.size;
    title.titleRes = enabled === 0
      ? $r('app.string.blogging_reminders_epilogue_not_set_title')
      : $r('app.string.blogging_reminders_epilogue_title');
    const body = new BloggingRemindersListItem('HIGH_EMPHASIS_TEXT');
    if (enabled === 0) {
      body.bodyRes = $r('app.string.blogging_reminders_epilogue_body_no_reminders');
    } else if (enabled === 7) {
      body.bodyRes = $r('app.string.blogging_reminders_epilogue_body_everyday_with_time',
        this.formatNotificationTime(this.model.hour, this.model.minute));
    } else {
      body.bodySpans = this.buildEpilogueBodySpans();
    }
    const caption = new BloggingRemindersListItem('CAPTION');
    caption.captionRes = $r('app.string.blogging_reminders_epilogue_caption');
    return [illustration, title, body, caption];
  }

  private buildEpilogueBodySpans(): TextSpanPart[] {
    const size = this.model.enabledDays.size;
    const time = this.formatNotificationTime(this.model.hour, this.model.minute);
    const freq = (this.reminderCounts[size - 1] ?? '').toLowerCase();
    const days = ORDERED_DAYS.filter((d) => this.model.enabledDays.has(d))
      .map((d) => this.dayFullLabel(ORDERED_DAYS.indexOf(d)))
      .join(', ');
    return [
      new TextSpanPart(`${freq} on `, false),
      new TextSpanPart(days, true),
      new TextSpanPart(` at `, false),
      new TextSpanPart(time, true)
    ];
  }

  private buildPrimaryButton(screen: BloggingReminderScreen): PrimaryButtonState | null {
    switch (screen) {
      case BloggingReminderScreen.PROLOGUE:
      case BloggingReminderScreen.PROLOGUE_SETTINGS:
        return new PrimaryButtonState($r('app.string.set_your_blogging_reminders_button'), true);
      case BloggingReminderScreen.SELECTION: {
        const enabled = this.isFirstTimeFlow ? this.model.enabledDays.size > 0 : true;
        let label = $r('app.string.blogging_reminders_update');
        if (this.isFirstTimeFlow) {
          label = this.promptsFeatureAvailable
            ? $r('app.string.blogging_prompt_set_reminders')
            : $r('app.string.blogging_reminders_notify_me');
        }
        return new PrimaryButtonState(label, enabled);
      }
      case BloggingReminderScreen.NOTIFICATIONS_PERMISSION:
        return new PrimaryButtonState(
          $r('app.string.blogging_reminders_notifications_permission_primary_button'),
          true
        );
      case BloggingReminderScreen.EPILOGUE:
        return new PrimaryButtonState($r('app.string.blogging_reminders_done'), true);
      default:
        return null;
    }
  }

  private dayShortLabel(index: number): string {
    const date = new Date(REFERENCE_MONDAY.getTime());
    date.setDate(REFERENCE_MONDAY.getDate() + index);
    return date.toLocaleDateString(undefined, { weekday: 'short' });
  }

  private dayFullLabel(index: number): string {
    const date = new Date(REFERENCE_MONDAY.getTime());
    date.setDate(REFERENCE_MONDAY.getDate() + index);
    return date.toLocaleDateString(undefined, { weekday: 'long' });
  }

  private formatNotificationTime(hour: number, minute: number): string {
    const date = new Date();
    date.setHours(hour, minute, 0, 0);
    return date.toLocaleTimeString(undefined, { hour: 'numeric', minute: '2-digit' });
  }
}