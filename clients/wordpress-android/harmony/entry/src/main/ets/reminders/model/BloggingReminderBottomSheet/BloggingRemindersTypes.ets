export enum BloggingReminderScreen {
  PROLOGUE = 'main',
  PROLOGUE_SETTINGS = 'main_settings',
  SELECTION = 'day_picker',
  NOTIFICATIONS_PERMISSION = 'notifications_permission',
  EPILOGUE = 'all_set'
}

export type DayOfWeekId =
  | 'MONDAY'
  | 'TUESDAY'
  | 'WEDNESDAY'
  | 'THURSDAY'
  | 'FRIDAY'
  | 'SATURDAY'
  | 'SUNDAY';

export const ORDERED_DAYS: DayOfWeekId[] = [
  'MONDAY',
  'TUESDAY',
  'WEDNESDAY',
  'THURSDAY',
  'FRIDAY',
  'SATURDAY',
  'SUNDAY'
];

export class BloggingRemindersUiModel {
  siteId: number = 0;
  enabledDays: Set<DayOfWeekId> = new Set();
  hour: number = 10;
  minute: number = 0;
  isPromptIncluded: boolean = false;
  isPromptsCardEnabled: boolean = true;

  constructor(
    siteId: number,
    enabledDays: Set<DayOfWeekId>,
    hour: number,
    minute: number,
    isPromptIncluded: boolean,
    isPromptsCardEnabled: boolean
  ) {
    this.siteId = siteId;
    this.enabledDays = enabledDays;
    this.hour = hour;
    this.minute = minute;
    this.isPromptIncluded = isPromptIncluded;
    this.isPromptsCardEnabled = isPromptsCardEnabled;
  }
}

export class TextSpanPart {
  text: string = '';
  bold: boolean = false;

  constructor(text: string, bold: boolean) {
    this.text = text;
    this.bold = bold;
  }
}

export type BloggingRemindersItemKind =
  | 'ILLUSTRATION'
  | 'TITLE'
  | 'HIGH_EMPHASIS_TEXT'
  | 'LOW_EMPHASIS_TEXT'
  | 'CAPTION'
  | 'DAY_BUTTONS'
  | 'TIP'
  | 'NOTIFICATION_TIME'
  | 'PROMPT_SWITCH';

export class BloggingRemindersListItem {
  kind: BloggingRemindersItemKind = 'TITLE';
  illustrationMedia?: Resource;
  titleRes?: Resource;
  bodyRes?: Resource;
  bodySpans?: TextSpanPart[];
  captionRes?: Resource;
  mediumEmphasisInvisible: boolean = false;
  dayLabels: string[] = [];
  daySelected: boolean[] = [];
  tipTitleRes?: Resource;
  tipMessageRes?: Resource;
  timeLabel: string = '';
  promptToggled: boolean = false;

  constructor(kind: BloggingRemindersItemKind) {
    this.kind = kind;
  }
}

export class PrimaryButtonState {
  labelRes: Resource = $r('app.string.set_your_blogging_reminders_button');
  enabled: boolean = true;

  constructor(labelRes: Resource, enabled: boolean) {
    this.labelRes = labelRes;
    this.enabled = enabled;
  }
}

export interface BloggingReminderBottomSheetParams {
  siteId?: number;
  initialScreen?: BloggingReminderScreen;
  isFirstTimeFlow?: boolean;
  /** Mirrors BloggingPromptsFeature + BloggingPromptsSettingsHelper on Android. */
  promptsFeatureAvailable?: boolean;
}