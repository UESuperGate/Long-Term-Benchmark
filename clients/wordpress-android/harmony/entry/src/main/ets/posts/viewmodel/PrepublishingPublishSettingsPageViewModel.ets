import {
  MockPublishPost,
  PrepublishingPublishSettingsParams,
  PublishSettingsUiModel,
  SchedulingReminderPeriod
} from '../model/PrepublishingPublishSettingsPage/PrepublishingPublishSettingsModels';

// PrepublishingPublishSettingsViewModel.kt + PublishSettingsViewModel.kt
@ObservedV2
export class PrepublishingPublishSettingsPageViewModel {
  @Trace uiModel: PublishSettingsUiModel = new PublishSettingsUiModel();
  @Trace showDatePickerOverlay: boolean = false;
  @Trace showTimePickerOverlay: boolean = false;
  @Trace showNotificationOverlay: boolean = false;
  @Trace dialogNotificationPeriod: SchedulingReminderPeriod = SchedulingReminderPeriod.OFF;

  onNavigateHome: () => void = () => {};
  onMessage: (message: Resource) => void = () => {};
  onAddToCalendarIntent: (title: string, description: string, startTimeMs: number) => void = () => {};

  // TODO(data-layer): wire AlarmManager / PostSchedulingNotificationStore
  private mockPost: MockPublishPost = new MockPublishPost();
  private notificationPeriod: SchedulingReminderPeriod = SchedulingReminderPeriod.OFF;
  private isStarted: boolean = false;
  private mockScenario: string = 'future-scheduled';

  /** PublishSettingsViewModel.kt:155 — reminder row visible when publish date > now - 10s. */
  canShowReminderEntry(publishAtMs: number, nowMs: number = Date.now()): boolean {
    return publishAtMs > nowMs - 10000;
  }

  start(params: PrepublishingPublishSettingsParams | undefined): void {
    if (params !== undefined && params.mockScenario !== undefined) {
      this.mockScenario = params.mockScenario;
    }
    if (this.isStarted) {
      this.refreshUiModel();
      return;
    }
    this.isStarted = true;
    this.loadPostFromMock();
  }

  loadPostFromMock(): void {
    // TODO(data-layer): EditPostRepository from prepublishing host activity scope
    if (this.mockScenario === 'immediate') {
      this.mockPost.postId = 1;
      this.mockPost.dateCreatedIso = '';
      this.mockPost.title = 'Sample draft';
      this.mockPost.link = 'https://example.wordpress.com/?p=1';
      this.mockPost.status = 'draft';
    } else {
      const futureMs: number = Date.now() + 2 * 60 * 60 * 1000;
      this.mockPost.postId = 1;
      this.mockPost.dateCreatedIso = new Date(futureMs).toISOString();
      this.mockPost.title = 'Sample scheduled post';
      this.mockPost.link = 'https://example.wordpress.com/?p=1';
      this.mockPost.status = 'draft';
    }
    this.refreshUiModel();
  }

  onBackButtonClicked(): void {
    this.onNavigateHome();
  }

  onDateAndTimeRowClick(): void {
    this.showDatePickerOverlay = true;
  }

  publishNow(): void {
    this.mockPost.dateCreatedIso = new Date().toISOString();
    this.refreshUiModel();
  }

  onDatePickerDismissed(): void {
    this.showDatePickerOverlay = false;
  }

  // PostDatePickerDialogFragment result → PublishSettingsViewModel.onDateSelected
  onDateSelected(year: number, month: number, dayOfMonth: number): void {
    this.showDatePickerOverlay = false;
    this.showTimePickerOverlay = true;
    console.info(`PrepublishingPublishSettings: date picked ${year}-${month}-${dayOfMonth}`);
  }

  onTimePickerDismissed(): void {
    this.showTimePickerOverlay = false;
  }

  onTimeSelected(hour: number, minute: number): void {
    this.showTimePickerOverlay = false;
    const base: Date = this.parsePostDate();
    base.setHours(hour, minute, 0, 0);
    this.mockPost.dateCreatedIso = base.toISOString();
    this.refreshUiModel();
    console.info(`PrepublishingPublishSettings: time picked ${hour}:${minute}`);
  }

  onNotificationRowClick(): void {
    if (!this.uiModel.notificationEnabled) {
      return;
    }
    if (!this.areNotificationsEnabledForPost()) {
      this.onMessage($r('app.string.post_notification_error'));
      return;
    }
    this.dialogNotificationPeriod = this.notificationPeriod;
    this.showNotificationOverlay = true;
  }

  onNotificationPickerDismissed(): void {
    this.showNotificationOverlay = false;
  }

  selectDialogNotificationPeriod(period: SchedulingReminderPeriod): void {
    this.dialogNotificationPeriod = period;
  }

  onNotificationPeriodSelected(period: SchedulingReminderPeriod): void {
    this.showNotificationOverlay = false;
    this.notificationPeriod = period;
    this.refreshUiModel();
  }

  onNotificationDialogConfirm(): void {
    this.onNotificationPeriodSelected(this.dialogNotificationPeriod);
  }

  onAddToCalendarClicked(): void {
    if (!this.uiModel.notificationEnabled) {
      return;
    }
    const startMs: number = this.parsePostDate().getTime();
    if (startMs <= 0) {
      this.onMessage($r('app.string.post_settings_add_to_calendar_error'));
      return;
    }
    const title: string = `Scheduled: ${this.mockPost.title}`;
    const description: string =
      `${this.mockPost.title}\n${this.mockPost.link}`;
    this.onAddToCalendarIntent(title, description, startMs);
  }

  private refreshUiModel(): void {
    const next: PublishSettingsUiModel = new PublishSettingsUiModel();
    if (this.mockPost.postId === 0 && this.mockPost.dateCreatedIso.length === 0) {
      next.publishDateLabel = '';
      next.notificationLabelRes = $r('app.string.post_notification_off');
      next.notificationEnabled = false;
      next.notificationVisible = true;
      this.uiModel = next;
      return;
    }
    const publishMs: number = this.parsePostDate().getTime();
    const nowMinusTenSec: number = Date.now() - 10000;
    const showNotification: boolean = publishMs > nowMinusTenSec;
    const enableNotification: boolean = this.areNotificationsEnabledForPost();
    next.publishDateLabel = this.formatPublishDateLabel(publishMs);
    next.notificationVisible = showNotification;
    next.notificationEnabled = enableNotification;
    if (enableNotification && showNotification) {
      next.notificationLabelRes = this.periodToLabel(this.notificationPeriod);
    } else {
      next.notificationLabelRes = $r('app.string.post_notification_off');
    }
    this.uiModel = next;
  }

  private areNotificationsEnabledForPost(): boolean {
    const futureThreshold: number = Date.now() + 6000;
    const publishMs: number = this.parsePostDate().getTime();
    return publishMs > futureThreshold;
  }

  private parsePostDate(): Date {
    if (this.mockPost.dateCreatedIso.length === 0) {
      return new Date();
    }
    return new Date(this.mockPost.dateCreatedIso);
  }

  private formatPublishDateLabel(publishMs: number): string {
    if (publishMs <= Date.now() + 6000) {
      return '';
    }
    const date: Date = new Date(publishMs);
    return date.toLocaleString();
  }

  private periodToLabel(period: SchedulingReminderPeriod): Resource {
    if (period === SchedulingReminderPeriod.ONE_HOUR) {
      return $r('app.string.post_notification_one_hour_before');
    }
    if (period === SchedulingReminderPeriod.TEN_MINUTES) {
      return $r('app.string.post_notification_ten_minutes_before');
    }
    if (period === SchedulingReminderPeriod.WHEN_PUBLISHED) {
      return $r('app.string.post_notification_when_published');
    }
    return $r('app.string.post_notification_off');
  }
}