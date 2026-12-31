export const PENDING_DRAFT_ONE_DAY_MS: number = 24 * 60 * 60 * 1000;
export const PENDING_DRAFT_ONE_WEEK_MS: number = PENDING_DRAFT_ONE_DAY_MS * 7;
export const PENDING_DRAFT_ONE_MONTH_MS: number = PENDING_DRAFT_ONE_WEEK_MS * 4;
export const PENDING_DRAFT_MAX_DAYS_IN_MESSAGE: number = 40;
export const PENDING_DRAFTS_NOTIFICATION_BASE_ID: number = 600001;

export interface PendingDraftNotificationLaunchParams {
  postId?: number;
  isPage?: boolean;
  openedFromPush?: boolean;
  clearTask?: boolean;
}

export interface PendingDraftPostSnapshot {
  localId: number;
  title: string;
  status: string;
  isPage: boolean;
  dateLocallyChangedMs: number;
}