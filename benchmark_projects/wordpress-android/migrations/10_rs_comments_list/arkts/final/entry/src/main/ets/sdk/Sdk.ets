/*
 * ArkTS port of the SDK-side APIs used by the comments screens in WordPress Android 26.9: FluxC (SiteModel,
 * CommentStatus, CommentsStore), wordpress-rs (comment endpoints) and the platform wrappers (network, delayed tasks).
 * The app binds them to fixture-backed leaves. All network calls are asynchronous: the result is delivered later
 * through the callback.
 */
export class SiteModel {
  id: number;
  url: string;

  constructor(id: number, url: string) {
    this.id = id;
    this.url = url;
  }
}

/** FluxC comment status. */
export enum CommentStatus {
  APPROVED = 'APPROVED',
  UNAPPROVED = 'UNAPPROVED',
  SPAM = 'SPAM',
  TRASH = 'TRASH',
  DELETED = 'DELETED',
  ALL = 'ALL'
}

/** A request in flight, which can be cancelled; a cancelled request never calls back. */
export interface Cancellable {
  cancel(): void;
}

// --- FluxC ----------------------------------------------------------------------------------------------------

export class CommentEntity {
  remoteCommentId: number;
  authorName: string;
  content: string;
  status: CommentStatus;

  constructor(remoteCommentId: number, authorName: string, content: string, status: CommentStatus) {
    this.remoteCommentId = remoteCommentId;
    this.authorName = authorName;
    this.content = content;
    this.status = status;
  }
}

export class CommentsPage {
  comments: CommentEntity[];
  hasMore: boolean;

  constructor(comments: CommentEntity[], hasMore: boolean) {
    this.comments = comments;
    this.hasMore = hasMore;
  }
}

/** A FluxC result: [data] on success, otherwise [error] (a message, possibly empty). */
export class FluxCResult<T> {
  data: T | null;
  error: string | null;

  constructor(data: T | null, error: string | null) {
    this.data = data;
    this.error = error;
  }
}

export type PageCallback = (result: FluxCResult<CommentsPage>) => void;
export type ModerationCallback = (result: FluxCResult<boolean>) => void;

export interface CommentsStore {
  /** Fetches [num] comments with one of [statuses], starting at [offset], newest first. */
  fetchComments(site: SiteModel, statuses: CommentStatus[], offset: number, num: number, callback: PageCallback): Cancellable;

  moderateComment(site: SiteModel, remoteCommentId: number, newStatus: CommentStatus, callback: ModerationCallback): Cancellable;
}

// --- wordpress-rs ---------------------------------------------------------------------------------------------

/** The `status` of a comment, as wordpress-rs (de)serialises it: approved, hold, spam, trash, or a raw value. */
export class RsCommentStatus {
  value: string;

  private constructor(value: string) {
    this.value = value;
  }

  static readonly APPROVED: RsCommentStatus = new RsCommentStatus('approved');
  static readonly HOLD: RsCommentStatus = new RsCommentStatus('hold');
  static readonly SPAM: RsCommentStatus = new RsCommentStatus('spam');
  static readonly TRASH: RsCommentStatus = new RsCommentStatus('trash');

  /** A raw status value sent as is. */
  static custom(value: string): RsCommentStatus {
    return new RsCommentStatus(value);
  }
}

/** Query of `GET /wp/v2/comments`. [page] is 1-based. */
export class CommentListParams {
  perPage: number;
  page: number;
  search: string | null;
  status: RsCommentStatus | null;

  constructor(perPage: number, page: number, search: string | null, status: RsCommentStatus | null) {
    this.perPage = perPage;
    this.page = page;
    this.search = search;
    this.status = status;
  }

  withPage(page: number): CommentListParams {
    return new CommentListParams(this.perPage, page, this.search, this.status);
  }
}

/** A comment with the `view` context. */
export class CommentWithViewContext {
  id: number;
  authorName: string;
  authorAvatarUrl: string;
  contentRendered: string;
  dateGmt: string;
  postId: number;
  status: RsCommentStatus;

  constructor(id: number, authorName: string, authorAvatarUrl: string, contentRendered: string, dateGmt: string,
    postId: number, status: RsCommentStatus) {
    this.id = id;
    this.authorName = authorName;
    this.authorAvatarUrl = authorAvatarUrl;
    this.contentRendered = contentRendered;
    this.dateGmt = dateGmt;
    this.postId = postId;
    this.status = status;
  }
}

/** A wordpress-rs result: [data] on success (with [nextPageParams] on list responses that have a next page), otherwise [errorMessage]. */
export class WpRequestResult<T> {
  isSuccess: boolean;
  data: T | null;
  nextPageParams: CommentListParams | null;
  errorMessage: string | null;

  constructor(isSuccess: boolean, data: T | null, nextPageParams: CommentListParams | null, errorMessage: string | null) {
    this.isSuccess = isSuccess;
    this.data = data;
    this.nextPageParams = nextPageParams;
    this.errorMessage = errorMessage;
  }
}

export type ListCallback = (result: WpRequestResult<CommentWithViewContext[]>) => void;
export type UpdateCallback = (result: WpRequestResult<CommentWithViewContext>) => void;
export type DeleteCallback = (result: WpRequestResult<boolean>) => void;

export interface WpCommentsEndpoint {
  listWithViewContext(params: CommentListParams, callback: ListCallback): Cancellable;

  update(commentId: number, status: RsCommentStatus, callback: UpdateCallback): Cancellable;

  delete(commentId: number, callback: DeleteCallback): Cancellable;
}

export interface UniffiWpApiClient {
  comments(): WpCommentsEndpoint;
}

export interface WpApiClientProvider {
  getWpApiClient(site: SiteModel): UniffiWpApiClient;
}

// --- platform -------------------------------------------------------------------------------------------------

export interface NetworkUtilsWrapper {
  isNetworkAvailable(): boolean;
}

export type DelayedTask = () => void;

/** Main-thread delayed tasks, like a coroutine `delay` or a Handler. */
export interface MainScheduler {
  postDelayed(delayMs: number, task: DelayedTask): Cancellable;
}

export type SnackbarAction = () => void;

/** A transient message at the bottom of the screen. [message] is a string resource key; [args] fill its placeholders. */
export class SnackbarMessage {
  message: string;
  args: number[];
  actionLabel: string | null;
  onAction: SnackbarAction | null;

  constructor(message: string, args: number[] = [], actionLabel: string | null = null, onAction: SnackbarAction | null = null) {
    this.message = message;
    this.args = args;
    this.actionLabel = actionLabel;
    this.onAction = onAction;
  }
}
