import { HistoryRevision } from '../model/HistoryDetailContainerPage/HistoryRevision';

/** HistoryDetailContainerFragment.java:252 — KEY_REVISION hand-off to editor. */
const KEY_REVISION: string = 'KEY_REVISION';

export class RevisionResultStore {
  private static revision?: HistoryRevision;

  static writeRevisionForEditorLoad(revision: HistoryRevision): void {
    RevisionResultStore.revision = revision;
  }

  static takeRevisionForEditorLoad(): HistoryRevision | undefined {
    const value = RevisionResultStore.revision;
    RevisionResultStore.revision = undefined;
    return value;
  }

  static keyName(): string {
    return KEY_REVISION;
  }
}