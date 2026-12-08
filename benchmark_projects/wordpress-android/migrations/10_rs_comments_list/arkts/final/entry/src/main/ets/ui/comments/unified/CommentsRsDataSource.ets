/*
 * ArkTS port of ui/comments/unified/CommentsRsDataSource.kt (WordPress Android 27.0): the wordpress-rs backed comment
 * requests shared by the rs comments list and detail. Post title resolution is out of scope.
 */
import {
  Cancellable, CommentListParams, CommentStatus, CommentWithViewContext, RsCommentStatus, SiteModel, WpApiClientProvider,
  WpRequestResult
} from '../../../sdk/Sdk';

/** A comment mapped from [CommentWithViewContext], shared by the detail and list screens. */
export class RsComment {
  remoteCommentId: number;
  authorName: string;
  authorAvatarUrl: string;
  dateGmt: string;
  contentHtml: string;
  postId: number;
  status: CommentStatus;

  constructor(remoteCommentId: number, authorName: string, authorAvatarUrl: string, dateGmt: string, contentHtml: string,
    postId: number, status: CommentStatus) {
    this.remoteCommentId = remoteCommentId;
    this.authorName = authorName;
    this.authorAvatarUrl = authorAvatarUrl;
    this.dateGmt = dateGmt;
    this.contentHtml = contentHtml;
    this.postId = postId;
    this.status = status;
  }
}

/** Result of a write request: success, or the server error message when one is available. */
export class RsResult {
  isSuccess: boolean;
  message: string | null;

  constructor(isSuccess: boolean, message: string | null) {
    this.isSuccess = isSuccess;
    this.message = message;
  }
}

/** Result of fetching one page of the comment list. [nextPageParams] is null when this was the last page. */
export class RsCommentsPageResult {
  isSuccess: boolean;
  comments: RsComment[];
  nextPageParams: CommentListParams | null;
  message: string | null;

  constructor(isSuccess: boolean, comments: RsComment[], nextPageParams: CommentListParams | null, message: string | null) {
    this.isSuccess = isSuccess;
    this.comments = comments;
    this.nextPageParams = nextPageParams;
    this.message = message;
  }
}

export type PageResultCallback = (result: RsCommentsPageResult) => void;
export type RsResultCallback = (result: RsResult) => void;

export function toRsCommentStatus(status: CommentStatus): RsCommentStatus {
  switch (status) {
    case CommentStatus.APPROVED:
      return RsCommentStatus.APPROVED;
    case CommentStatus.UNAPPROVED:
      return RsCommentStatus.HOLD;
    case CommentStatus.SPAM:
      return RsCommentStatus.SPAM;
    case CommentStatus.TRASH:
      return RsCommentStatus.TRASH;
    default:
      return RsCommentStatus.custom('all');
  }
}

export function toAppCommentStatus(status: RsCommentStatus): CommentStatus {
  switch (status.value) {
    case 'approved':
    case 'approve':
      return CommentStatus.APPROVED;
    case 'hold':
      return CommentStatus.UNAPPROVED;
    case 'spam':
      return CommentStatus.SPAM;
    case 'trash':
      return CommentStatus.TRASH;
    default:
      return CommentStatus.ALL;
  }
}

function toRsComment(comment: CommentWithViewContext): RsComment {
  return new RsComment(comment.id, comment.authorName, comment.authorAvatarUrl, comment.dateGmt, comment.contentRendered,
    comment.postId, toAppCommentStatus(comment.status));
}

export class CommentsRsDataSource {
  static readonly COMMENTS_PAGE_SIZE: number = 30;
  private wpApiClientProvider: WpApiClientProvider;

  constructor(wpApiClientProvider: WpApiClientProvider) {
    this.wpApiClientProvider = wpApiClientProvider;
  }

  /**
   * Fetches one page of the site's comments. Pass [firstPageParams] for the first page and the previous page's
   * nextPageParams for subsequent pages.
   */
  fetchCommentsPage(site: SiteModel, params: CommentListParams, callback: PageResultCallback): Cancellable {
    return this.wpApiClientProvider.getWpApiClient(site).comments().listWithViewContext(params,
      (result: WpRequestResult<CommentWithViewContext[]>) => {
        if (result.isSuccess && result.data !== null) {
          callback(new RsCommentsPageResult(true, result.data.map((comment: CommentWithViewContext) => toRsComment(comment)),
            result.nextPageParams, null));
        } else {
          callback(new RsCommentsPageResult(false, [], null, result.errorMessage));
        }
      });
  }

  firstPageParams(status: RsCommentStatus | null, search: string | null = null): CommentListParams {
    return new CommentListParams(CommentsRsDataSource.COMMENTS_PAGE_SIZE, 1, search, status);
  }

  updateStatus(site: SiteModel, commentId: number, status: CommentStatus, callback: RsResultCallback): Cancellable {
    return this.wpApiClientProvider.getWpApiClient(site).comments().update(commentId, toRsCommentStatus(status),
      (result: WpRequestResult<CommentWithViewContext>) => callback(new RsResult(result.isSuccess, result.errorMessage)));
  }

  delete(site: SiteModel, commentId: number, callback: RsResultCallback): Cancellable {
    return this.wpApiClientProvider.getWpApiClient(site).comments().delete(commentId,
      (result: WpRequestResult<boolean>) => callback(new RsResult(result.isSuccess, result.errorMessage)));
  }
}
