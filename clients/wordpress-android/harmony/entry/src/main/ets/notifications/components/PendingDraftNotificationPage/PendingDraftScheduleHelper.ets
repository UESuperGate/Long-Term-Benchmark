import {
  PENDING_DRAFT_ONE_DAY_MS,
  PENDING_DRAFT_ONE_MONTH_MS,
  PENDING_DRAFT_ONE_WEEK_MS
} from '../../model/PendingDraftNotificationPage/PendingDraftNotificationTypes';

export class PendingDraftScheduleHelper {
  static scheduleNextNotifications(postId: number, dateLocallyChangedMs: number, nowMs: number): void {
    if (postId === 0) {
      return;
    }
    const now: number = nowMs > 0 ? nowMs : Date.now();
    const oneDayAgo: number = now - PENDING_DRAFT_ONE_DAY_MS;
    const oneWeekAgo: number = now - PENDING_DRAFT_ONE_WEEK_MS;
    const oneMonthAgo: number = now - PENDING_DRAFT_ONE_MONTH_MS;
  const dateLastUpdated: number = dateLocallyChangedMs;
    // TODO(data-layer): AlarmManager/background reminders — set RTC_WAKEUP at dateLastUpdated + offsets.
    if (dateLastUpdated > oneDayAgo) {
      PendingDraftScheduleHelper.scheduleAlarm(postId, dateLastUpdated + PENDING_DRAFT_ONE_DAY_MS);
      PendingDraftScheduleHelper.scheduleAlarm(postId, dateLastUpdated + PENDING_DRAFT_ONE_WEEK_MS);
      PendingDraftScheduleHelper.scheduleAlarm(postId, dateLastUpdated + PENDING_DRAFT_ONE_MONTH_MS);
    } else if (dateLastUpdated > oneWeekAgo) {
      PendingDraftScheduleHelper.scheduleAlarm(postId, dateLastUpdated + PENDING_DRAFT_ONE_WEEK_MS);
      PendingDraftScheduleHelper.scheduleAlarm(postId, dateLastUpdated + PENDING_DRAFT_ONE_MONTH_MS);
    } else if (dateLastUpdated > oneMonthAgo) {
      PendingDraftScheduleHelper.scheduleAlarm(postId, dateLastUpdated + PENDING_DRAFT_ONE_MONTH_MS);
    }
  }

  static cancelPendingDraftAlarms(postId: number): void {
    // TODO(data-layer): cancel one-day, one-week, one-month alarm intents for postId
    console.info(`PendingDraftScheduleHelper.cancel post=${postId}`);
  }

  private static scheduleAlarm(postId: number, triggerAtMs: number): void {
    console.info(`PendingDraftScheduleHelper.schedule post=${postId} at=${triggerAtMs}`);
  }
}