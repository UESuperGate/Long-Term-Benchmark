/*
 * ArkTS port of ui/commentsrs/{CommentsRsListTab,CommentsRsListUiState,CommentBrowsingSession}.kt (WordPress Android
 * 27.0). String resources are replaced by their resource keys.
 */
import { CommentListParams, CommentStatus, RsCommentStatus, SiteModel } from '../../sdk/Sdk';

/**
 * Filter tabs for the rs comments list. Two tabs use a raw status because `WP_Comment_Query` only recognises the literal
 * values `approve` and `all` — `all` means approved+hold, matching the legacy ALL filter.
 */
export enum CommentsRsListTab {
  ALL = 'ALL',
  PENDING = 'PENDING',
  APPROVED = 'APPROVED',
  SPAM = 'SPAM',
  TRASHED = 'TRASHED'
}

/** The `status` query param for `/wp/v2/comments` of [tab]. */
export function queryStatus(tab: CommentsRsListTab): RsCommentStatus {
  switch (tab) {
    case CommentsRsListTab.ALL:
      return RsCommentStatus.custom('all');
    case CommentsRsListTab.PENDING:
      return RsCommentStatus.HOLD;
    case CommentsRsListTab.APPROVED:
      return RsCommentStatus.custom('approve');
    case CommentsRsListTab.SPAM:
      return RsCommentStatus.SPAM;
    default:
      return RsCommentStatus.TRASH;
  }
}

/** One comment row. */
export class CommentRsUiModel {
  remoteCommentId: number;
  authorName: string;
  snippet: string;
  status: CommentStatus;
  postId: number;

  constructor(remoteCommentId: number, authorName: string, snippet: string, status: CommentStatus, postId: number) {
    this.remoteCommentId = remoteCommentId;
    this.authorName = authorName;
    this.snippet = snippet;
    this.status = status;
    this.postId = postId;
  }
}

export class CommentsTabUiState {
  comments: CommentRsUiModel[] = [];
  isLoading: boolean = false;
  isRefreshing: boolean = false;
  isLoadingMore: boolean = false;
  canLoadMore: boolean = false;
  error: string | null = null;

  copy(): CommentsTabUiState {
    const state = new CommentsTabUiState();
    state.comments = this.comments;
    state.isLoading = this.isLoading;
    state.isRefreshing = this.isRefreshing;
    state.isLoadingMore = this.isLoadingMore;
    state.canLoadMore = this.canLoadMore;
    state.error = this.error;
    return state;
  }
}

/**
 * Batch moderation actions offered in selection mode. Each maps to a target status applied to every selected comment
 * (except DELETE, which deletes permanently). TRASH and DELETE are destructive and ask before running.
 */
export enum CommentsRsBatchAction {
  APPROVE = 'APPROVE',
  UNAPPROVE = 'UNAPPROVE',
  SPAM = 'SPAM',
  NOT_SPAM = 'NOT_SPAM',
  TRASH = 'TRASH',
  UNTRASH = 'UNTRASH',
  DELETE = 'DELETE'
}

export function targetStatus(action: CommentsRsBatchAction): CommentStatus {
  switch (action) {
    case CommentsRsBatchAction.UNAPPROVE:
      return CommentStatus.UNAPPROVED;
    case CommentsRsBatchAction.SPAM:
      return CommentStatus.SPAM;
    case CommentsRsBatchAction.TRASH:
      return CommentStatus.TRASH;
    case CommentsRsBatchAction.DELETE:
      return CommentStatus.DELETED;
    default:
      return CommentStatus.APPROVED;
  }
}

export function needsConfirmation(action: CommentsRsBatchAction): boolean {
  return action === CommentsRsBatchAction.TRASH || action === CommentsRsBatchAction.DELETE;
}

/** A destructive batch [action] awaiting user confirmation, to be applied to [commentIds]. */
export class PendingConfirmation {
  action: CommentsRsBatchAction;
  commentIds: number[];

  constructor(action: CommentsRsBatchAction, commentIds: number[]) {
    this.action = action;
    this.commentIds = commentIds;
  }
}

/** The batch actions offered for a tab's selection, mirroring the legacy action mode. */
export function batchActions(tab: CommentsRsListTab): CommentsRsBatchAction[] {
  switch (tab) {
    case CommentsRsListTab.ALL:
      return [CommentsRsBatchAction.APPROVE, CommentsRsBatchAction.UNAPPROVE, CommentsRsBatchAction.SPAM, CommentsRsBatchAction.TRASH];
    case CommentsRsListTab.PENDING:
      return [CommentsRsBatchAction.APPROVE, CommentsRsBatchAction.SPAM, CommentsRsBatchAction.TRASH];
    case CommentsRsListTab.APPROVED:
      return [CommentsRsBatchAction.UNAPPROVE, CommentsRsBatchAction.SPAM, CommentsRsBatchAction.TRASH];
    case CommentsRsListTab.SPAM:
      return [CommentsRsBatchAction.NOT_SPAM, CommentsRsBatchAction.TRASH];
    default:
      return [CommentsRsBatchAction.UNTRASH, CommentsRsBatchAction.DELETE];
  }
}

/** Approve and unapprove are disabled when they would be a no-op; every other action is always enabled. */
export function isEnabledFor(action: CommentsRsBatchAction, selectedStatuses: CommentStatus[]): boolean {
  switch (action) {
    case CommentsRsBatchAction.APPROVE:
      return selectedStatuses.includes(CommentStatus.UNAPPROVED);
    case CommentsRsBatchAction.UNAPPROVE:
      return selectedStatuses.includes(CommentStatus.APPROVED);
    default:
      return true;
  }
}

/**
 * Hands the list's comments and paging cursor to the comment detail, so that it can swipe between them and keep loading
 * more.
 */
export class CommentBrowsingSession {
  /** How many consecutive pages may be fetched without the user scrolling, when pages add no rows. */
  static readonly MAX_AUTO_ADVANCE_PAGES: number = 3;
  site: SiteModel | null = null;
  commentIds: number[] = [];
  nextPageParams: CommentListParams | null = null;

  start(site: SiteModel, commentIds: number[], nextPageParams: CommentListParams | null): void {
    this.site = site;
    this.commentIds = commentIds;
    this.nextPageParams = nextPageParams;
  }
}
