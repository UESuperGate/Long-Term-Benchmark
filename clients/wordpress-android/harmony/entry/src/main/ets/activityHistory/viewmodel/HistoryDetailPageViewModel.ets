import { RevisionResultStore } from '../store/RevisionResultStore';
import { HistoryDetailArguments, HistoryRevision } from '../model/HistoryDetailContainerPage/HistoryRevision';

export interface HistoryDetailLoadParams extends HistoryDetailArguments {
  postId?: number;
  siteId?: number;
  revisionIds?: number[];
}

@ObservedV2
export class HistoryDetailPageViewModel {
  @Trace revisions: HistoryRevision[] = [];
  @Trace currentRevisionId: number = 0;
  @Trace ready: boolean = false;

  async configure(args: HistoryDetailLoadParams): Promise<void> {
    if (args.revisions !== undefined && args.revisions.length > 0) {
      this.revisions = args.revisions;
      this.currentRevisionId = args.currentRevisionId;
      this.ready = true;
      return;
    }
    this.revisions = [];
    this.currentRevisionId = args.currentRevisionId;
    this.ready = true;
  }

  loadSelectedRevision(revision: HistoryRevision): void {
    RevisionResultStore.writeRevisionForEditorLoad(revision);
  }
}