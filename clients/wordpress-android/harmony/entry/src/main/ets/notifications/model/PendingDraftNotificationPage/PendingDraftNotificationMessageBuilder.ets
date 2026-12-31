import {
  PENDING_DRAFT_MAX_DAYS_IN_MESSAGE,
  PENDING_DRAFT_ONE_DAY_MS,
  PENDING_DRAFT_ONE_MONTH_MS,
  PENDING_DRAFT_ONE_WEEK_MS
} from './PendingDraftNotificationTypes';

export class PendingDraftNotificationMessageBuilder {
  static displayTitle(rawTitle: string, untitledLabel: string): string {
    if (rawTitle.length === 0) {
      return untitledLabel;
    }
    return rawTitle;
  }

  private static applyTitle(template: string, title: string): string {
    return template.replace('%1$s', title).replace("'%1$s'", `'${title}'`);
  }

  private static pickDayTemplate(seed: number): string {
    if (seed % 2 === 0) {
      return "You drafted '%1$s' yesterday. Don't forget to publish it!";
    }
    return "Did you know that '%1$s' is still a draft? Publish away!";
  }

  private static pickWeekTemplate(seed: number): string {
    if (seed % 2 === 0) {
      return "Your draft '%1$s' awaits you - be sure to publish it!";
    }
    return "'%1$s' remains a draft. Remember to publish it!";
  }

  static buildBody(title: string, dateLastUpdatedMs: number, nowMs: number, randomSeed: number): string {
    const now: number = nowMs > 0 ? nowMs : Date.now();
    const daysInDraft: number = (now - dateLastUpdatedMs) / PENDING_DRAFT_ONE_DAY_MS;
    let template: string = "Don't leave it hanging! '%1$s' is waiting to be published.";
    if (daysInDraft < PENDING_DRAFT_MAX_DAYS_IN_MESSAGE) {
      const oneDayAgo: number = now - PENDING_DRAFT_ONE_DAY_MS;
      const oneWeekAgo: number = now - PENDING_DRAFT_ONE_WEEK_MS;
      const oneMonthAgo: number = now - PENDING_DRAFT_ONE_MONTH_MS;
      if (dateLastUpdatedMs < oneMonthAgo) {
        template = "Don't leave it hanging! '%1$s' is waiting to be published.";
      } else if (dateLastUpdatedMs < oneWeekAgo) {
        template = PendingDraftNotificationMessageBuilder.pickWeekTemplate(randomSeed);
      } else if (dateLastUpdatedMs < oneDayAgo) {
        template = PendingDraftNotificationMessageBuilder.pickDayTemplate(randomSeed);
      }
    }
    return PendingDraftNotificationMessageBuilder.applyTitle(template, title);
  }
}