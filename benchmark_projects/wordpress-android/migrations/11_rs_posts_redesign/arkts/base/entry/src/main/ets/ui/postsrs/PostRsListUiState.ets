/*
 * ArkTS port of ui/postsrs/PostRsListUiState.kt (WordPress Android 27.0).
 */
import { AnyPostWithEditContext, PostCommentStatus, PostItemState, PostItemStateKind, RsPostStatus } from '../../sdk/Sdk';
import { PostRsDateFormatter } from './PostRsHelpers';

export class PendingConfirmation {
  type: string;
  postId: number;

  constructor(type: string, postId: number) {
    this.type = type;
    this.postId = postId;
  }
}

export class PostTabUiState {
  posts: PostRsUiModel[] = [];
  isLoading: boolean = false;
  isRefreshing: boolean = false;
  isLoadingMore: boolean = false;
  canLoadMore: boolean = false;
  error: string | null = null;
  isAuthError: boolean = false;

  copy(): PostTabUiState {
    const s = new PostTabUiState();
    s.posts = this.posts;
    s.isLoading = this.isLoading;
    s.isRefreshing = this.isRefreshing;
    s.isLoadingMore = this.isLoadingMore;
    s.canLoadMore = this.canLoadMore;
    s.error = this.error;
    s.isAuthError = this.isAuthError;
    return s;
  }
}

export enum PostDisplayState {
  NORMAL = 'NORMAL',
  FETCHING_WITH_DATA = 'FETCHING_WITH_DATA',
  FAILED_WITH_DATA = 'FAILED_WITH_DATA',
  PLACEHOLDER = 'PLACEHOLDER',
  ERROR = 'ERROR'
}

export enum PostRsMenuAction {
  SETTINGS = 'SETTINGS',
  VIEW = 'VIEW',
  READ = 'READ',
  PUBLISH = 'PUBLISH',
  MOVE_TO_DRAFT = 'MOVE_TO_DRAFT',
  DUPLICATE = 'DUPLICATE',
  SHARE = 'SHARE',
  BLAZE = 'BLAZE',
  STATS = 'STATS',
  COMMENTS = 'COMMENTS',
  TRASH = 'TRASH',
  DELETE_PERMANENTLY = 'DELETE_PERMANENTLY'
}

export class PostRsUiModel {
  remotePostId: number;
  title: string;
  excerpt: string;
  date: string;
  lastModified: string = '';
  link: string = '';
  hasPassword: boolean = false;
  commentsOpen: boolean = false;
  status: RsPostStatus | null = null;
  statusLabelKey: string | null = null;
  authorId: number = 0;
  authorDisplayName: string | null = null;
  featuredImageId: number = 0;
  featuredImageUrl: string | null = null;
  actions: PostRsMenuAction[] = [];
  badges: string[] = [];
  displayState: PostDisplayState = PostDisplayState.NORMAL;

  constructor(remotePostId: number, title: string, excerpt: string, date: string) {
    this.remotePostId = remotePostId;
    this.title = title;
    this.excerpt = excerpt;
    this.date = date;
  }

  copy(): PostRsUiModel {
    const m = new PostRsUiModel(this.remotePostId, this.title, this.excerpt, this.date);
    m.lastModified = this.lastModified;
    m.link = this.link;
    m.hasPassword = this.hasPassword;
    m.commentsOpen = this.commentsOpen;
    m.status = this.status;
    m.statusLabelKey = this.statusLabelKey;
    m.authorId = this.authorId;
    m.authorDisplayName = this.authorDisplayName;
    m.featuredImageId = this.featuredImageId;
    m.featuredImageUrl = this.featuredImageUrl;
    m.actions = this.actions;
    m.badges = this.badges;
    m.displayState = this.displayState;
    return m;
  }
}

export function statusToLabelKey(status: RsPostStatus | null): string | null {
  if (status === null) {
    return null;
  }
  switch (status.value) {
    case 'publish':
      return 'post_status_post_published';
    case 'draft':
      return 'post_status_draft';
    case 'pending':
      return 'post_status_pending_review';
    case 'private':
      return 'post_status_post_private';
    case 'future':
      return 'post_status_post_scheduled';
    case 'trash':
      return 'post_status_post_trashed';
    default:
      return null;
  }
}

function stripHtml(raw: string): string {
  return raw.replace(/<[^>]*>/g, '').trim();
}

function entityToUiModel(
  post: AnyPostWithEditContext,
  nowMs: number,
  showStatus: boolean,
  displayState: PostDisplayState
): PostRsUiModel {
  const title = post.titleRaw !== null && post.titleRaw.trim().length > 0
    ? post.titleRaw
    : (post.titleRendered !== null ? post.titleRendered : '');
  const rawExcerpt = post.excerptRaw !== null && post.excerptRaw.trim().length > 0
    ? post.excerptRaw
    : (post.excerptRendered !== null ? post.excerptRendered : '');
  const date = PostRsDateFormatter.format(post.dateGmtMs, post.status, nowMs);
  const m = new PostRsUiModel(post.id, title, stripHtml(rawExcerpt), date);
  m.lastModified = post.modifiedGmt;
  m.link = post.link;
  m.authorId = post.author !== null ? post.author : 0;
  m.featuredImageId = post.featuredMedia !== null ? post.featuredMedia : 0;
  m.hasPassword = post.password !== null && post.password.length > 0;
  m.commentsOpen = post.commentStatus === PostCommentStatus.OPEN;
  m.status = post.status;
  m.statusLabelKey = showStatus ? statusToLabelKey(post.status) : null;
  const badges: string[] = [];
  if (post.status.value === RsPostStatus.PRIVATE.value) {
    badges.push('post_status_post_private');
  }
  if (post.status.value === RsPostStatus.PENDING.value) {
    badges.push('post_status_pending_review');
  }
  if (post.sticky === true) {
    badges.push('post_status_sticky');
  }
  m.badges = badges;
  m.displayState = displayState;
  return m;
}

export function postItemStateToUiModel(
  state: PostItemState,
  postId: number,
  nowMs: number,
  showStatus: boolean
): PostRsUiModel {
  if (state.data !== null && (state.kind === PostItemStateKind.FRESH || state.kind === PostItemStateKind.STALE)) {
    return entityToUiModel(state.data, nowMs, showStatus, PostDisplayState.NORMAL);
  }
  if (state.data !== null && state.kind === PostItemStateKind.FETCHING_WITH_DATA) {
    return entityToUiModel(state.data, nowMs, showStatus, PostDisplayState.FETCHING_WITH_DATA);
  }
  if (state.data !== null && state.kind === PostItemStateKind.FAILED_WITH_DATA) {
    return entityToUiModel(state.data, nowMs, showStatus, PostDisplayState.FAILED_WITH_DATA);
  }
  const blank = new PostRsUiModel(postId, '', '', '');
  blank.displayState = state.kind === PostItemStateKind.FAILED ? PostDisplayState.ERROR : PostDisplayState.PLACEHOLDER;
  return blank;
}
