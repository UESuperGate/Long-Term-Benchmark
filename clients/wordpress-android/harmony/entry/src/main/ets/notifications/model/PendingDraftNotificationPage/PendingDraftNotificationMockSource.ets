import { PendingDraftPostSnapshot } from './PendingDraftNotificationTypes';
import { PENDING_DRAFT_ONE_DAY_MS } from './PendingDraftNotificationTypes';

export class PendingDraftNotificationMockSource {
  static defaultDraft(): PendingDraftPostSnapshot {
    const now: number = Date.now();
    const draft: PendingDraftPostSnapshot = {
      localId: 42,
      title: 'Weekend ideas',
      status: 'draft',
      isPage: false,
      dateLocallyChangedMs: now - PENDING_DRAFT_ONE_DAY_MS - 3600000
    };
    return draft;
  }
}