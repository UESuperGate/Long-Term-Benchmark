import { HistoryRevision } from '../model/HistoryDetailContainerPage/HistoryRevision';

@ObservedV2
export class HistoryDetailContainerPageViewModel {
  @Trace revisions: HistoryRevision[] = [];
  @Trace position: number = 0;
  @Trace visualPreview: boolean = false;

  setRevisions(revisions: HistoryRevision[], currentRevisionId: number): void {
    this.revisions = revisions;
    const index = revisions.findIndex((item: HistoryRevision) => item.revisionId === currentRevisionId);
    this.position = index >= 0 ? index : 0;
  }

  select(position: number): void {
    if (position >= 0 && position < this.revisions.length) {
      this.position = position;
    }
  }
}
