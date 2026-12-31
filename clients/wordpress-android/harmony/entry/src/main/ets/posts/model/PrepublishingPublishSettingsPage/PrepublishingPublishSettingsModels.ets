// PublishSettingsViewModel.kt — scheduling reminder periods
export enum SchedulingReminderPeriod {
  OFF = 0,
  ONE_HOUR = 1,
  TEN_MINUTES = 2,
  WHEN_PUBLISHED = 3
}

export interface PrepublishingPublishSettingsParams {
  // TODO(data-layer): pass edit post repository id / draft payload from PrepublishingHomePage
  mockScenario?: string;
}

export class PublishSettingsUiModel {
  publishDateLabel: string = '';
  notificationLabelRes: Resource = $r('app.string.post_notification_off');
  notificationEnabled: boolean = false;
  notificationVisible: boolean = true;
}

export class MockPublishPost {
  postId: number = 0;
  // ISO-8601 publish date; empty means "immediately" label path when no post
  dateCreatedIso: string = '';
  title: string = '';
  link: string = '';
  status: string = 'draft';
}