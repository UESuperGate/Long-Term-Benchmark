export interface HistoryDiff {
  value: string;
  operation: string;
}

export interface HistoryRevision {
  revisionId: number;
  timeSpan: string;
  postTitle: string;
  postContent: string;
  titleDiffs: HistoryDiff[];
  contentDiffs: HistoryDiff[];
  totalAdditions: number;
  totalDeletions: number;
}

export interface HistoryDetailArguments {
  revisions: HistoryRevision[];
  currentRevisionId: number;
}
