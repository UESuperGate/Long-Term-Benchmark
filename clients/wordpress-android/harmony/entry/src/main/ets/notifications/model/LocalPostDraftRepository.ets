import { LocalPostSummaryRow, wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import { PendingDraftPostSnapshot } from './PendingDraftNotificationPage/PendingDraftNotificationTypes';

export class LocalPostDraftRepository {
  async saveDraft(localId: number, localSiteId: number, title: string, status: string,
    isPage: boolean, dateLocallyChangedIso: string): Promise<void> {
    await wordPressRdbStore.upsertLocalPost(localId, localSiteId, title, status, isPage, dateLocallyChangedIso);
  }

  async findByLocalId(localId: number): Promise<PendingDraftPostSnapshot | null> {
    const row = await wordPressRdbStore.getLocalPostById(localId);
    if (row === null) {
      return null;
    }
    const typed: LocalPostSummaryRow = row;
    let dateMs = Date.parse(typed.dateLocallyChanged);
    if (Number.isNaN(dateMs)) {
      dateMs = Date.now();
    }
    const snapshot: PendingDraftPostSnapshot = {
      localId: typed.localId,
      title: typed.title,
      status: typed.status,
      isPage: typed.isPage === 1,
      dateLocallyChangedMs: dateMs
    };
    return snapshot;
  }
}

export const localPostDraftRepository: LocalPostDraftRepository = new LocalPostDraftRepository();