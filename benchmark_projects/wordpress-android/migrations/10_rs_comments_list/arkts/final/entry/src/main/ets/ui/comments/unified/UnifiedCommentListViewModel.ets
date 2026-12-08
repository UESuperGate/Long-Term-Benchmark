/*
 * ArkTS port of ui/comments/unified/{CommentFilter,UnifiedCommentListViewModel}.kt and
 * ui/prefs/experimentalfeatures/ExperimentalFeatures.kt (WordPress Android 27.0): the legacy comments list, backed by
 * FluxC, with its filter tabs, paging and batch moderation.
 */
import {
  Cancellable, CommentEntity, CommentsPage, CommentsStore, CommentStatus, FluxCResult, SiteModel, SnackbarMessage
} from '../../../sdk/Sdk';

/** Experimental features the user can turn on from the app settings. */
export enum ExperimentalFeature {
  EXPERIMENTAL_BLOCK_EDITOR = 'experimental_block_editor',
  NEW_STATS = 'new_stats',
  RS_UNIFIED_COMMENTS = 'rs_unified_comments'
}

export class ExperimentalFeatures {
  private enabledKeys: string[];

  constructor(enabledKeys: string[]) {
    this.enabledKeys = enabledKeys;
  }

  isEnabled(feature: string): boolean {
    return this.enabledKeys.includes(feature);
  }
}

export enum CommentFilter {
  ALL = 'ALL',
  PENDING = 'PENDING',
  APPROVED = 'APPROVED',
  SPAM = 'SPAM',
  TRASHED = 'TRASHED'
}

export function filterStatuses(filter: CommentFilter): CommentStatus[] {
  switch (filter) {
    case CommentFilter.ALL:
      return [CommentStatus.APPROVED, CommentStatus.UNAPPROVED];
    case CommentFilter.PENDING:
      return [CommentStatus.UNAPPROVED];
    case CommentFilter.APPROVED:
      return [CommentStatus.APPROVED];
    case CommentFilter.SPAM:
      return [CommentStatus.SPAM];
    default:
      return [CommentStatus.TRASH];
  }
}

export type SnackbarSink = (message: SnackbarMessage) => void;
export type OpenDetail = (remoteCommentId: number) => void;

export class CommentListUiState {
  comments: CommentEntity[] = [];
  isLoading: boolean = false;
  hasMore: boolean = false;
  error: string | null = null;
  selectedIds: number[] = [];
  /** The status of a destructive batch moderation awaiting confirmation. */
  pendingModeration: CommentStatus | null = null;
}

export class UnifiedCommentListViewModel {
  static readonly PAGE_SIZE: number = 30;
  uiState: CommentListUiState = new CommentListUiState();
  private site: SiteModel;
  private commentsStore: CommentsStore;
  private onSnackbar: SnackbarSink;
  private onOpenCommentDetail: OpenDetail;
  private commentFilter: CommentFilter = CommentFilter.ALL;
  private pagingRequest: Cancellable | null = null;

  constructor(site: SiteModel, commentsStore: CommentsStore, onSnackbar: SnackbarSink, onOpenCommentDetail: OpenDetail) {
    this.site = site;
    this.commentsStore = commentsStore;
    this.onSnackbar = onSnackbar;
    this.onOpenCommentDetail = onOpenCommentDetail;
  }

  start(commentListFilter: CommentFilter): void {
    this.commentFilter = commentListFilter;
    this.requestsFirstPage();
  }

  private requestsFirstPage(): void {
    this.uiState.isLoading = true;
    this.requestPage(0);
  }

  requestNextPage(): void {
    if (this.uiState.isLoading || !this.uiState.hasMore) {
      return;
    }
    this.uiState.isLoading = true;
    this.requestPage(this.uiState.comments.length);
  }

  private requestPage(offset: number): void {
    if (this.pagingRequest !== null) {
      this.pagingRequest.cancel();
    }
    this.pagingRequest = this.commentsStore.fetchComments(this.site, filterStatuses(this.commentFilter), offset,
      UnifiedCommentListViewModel.PAGE_SIZE, (result: FluxCResult<CommentsPage>) => {
        if (result.data !== null) {
          this.uiState.comments = offset === 0 ? result.data.comments : this.uiState.comments.concat(result.data.comments);
          this.uiState.hasMore = result.data.hasMore;
          this.uiState.error = null;
        } else {
          this.uiState.error = result.error ?? 'error_generic';
        }
        this.uiState.isLoading = false;
      });
  }

  reload(): void {
    this.requestsFirstPage();
  }

  onItemClick(comment: CommentEntity): void {
    if (this.uiState.selectedIds.length > 0) {
      this.toggleItem(comment.remoteCommentId);
    } else {
      this.onOpenCommentDetail(comment.remoteCommentId);
    }
  }

  onItemLongClick(comment: CommentEntity): void {
    this.toggleItem(comment.remoteCommentId);
  }

  private toggleItem(remoteCommentId: number): void {
    const ids = this.uiState.selectedIds;
    this.uiState.selectedIds = ids.includes(remoteCommentId) ? ids.filter((id: number) => id !== remoteCommentId) : ids.concat([remoteCommentId]);
  }

  clearActionModeSelection(): void {
    this.uiState.selectedIds = [];
  }

  performBatchModeration(newStatus: CommentStatus): void {
    if (newStatus === CommentStatus.DELETED || newStatus === CommentStatus.TRASH) {
      this.uiState.pendingModeration = newStatus;
    } else {
      this.moderateSelectedComments(newStatus);
    }
  }

  onBatchModerationConfirmed(): void {
    const status = this.uiState.pendingModeration;
    if (status === null) {
      return;
    }
    this.uiState.pendingModeration = null;
    this.moderateSelectedComments(status);
  }

  onBatchModerationConfirmationCanceled(): void {
    this.uiState.pendingModeration = null;
  }

  private moderateSelectedComments(newStatus: CommentStatus): void {
    const ids = this.uiState.selectedIds.slice();
    this.clearActionModeSelection();
    let remaining = ids.length;
    let failed = false;
    for (const id of ids) {
      this.commentsStore.moderateComment(this.site, id, newStatus, (result: FluxCResult<boolean>) => {
        if (result.data === null) {
          failed = true;
        }
        remaining--;
        if (remaining === 0) {
          if (failed) {
            this.onSnackbar(new SnackbarMessage('comment_batch_moderation_error'));
          }
          this.reload();
        }
      });
    }
  }
}
