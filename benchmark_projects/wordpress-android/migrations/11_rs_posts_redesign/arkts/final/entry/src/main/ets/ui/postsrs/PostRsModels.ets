/*
 * ArkTS port of ui/postsrs/{PostRsListEvent,PostRsListUiState}.kt (WordPress Android 27.7).
 */
import { PostModel, RsPostStatus, SiteModel } from '../../sdk/Sdk';
import {
  ContentDisplayState, ContentItemUiModel, ContentListDensity, ContentListQuickActionType, ContentListRowUiState,
  isDensityCondensed, RsMenuAction
} from '../rs/contentlist/ContentList';

export class PostRsListEvent {
  kind: string;
  site: SiteModel | null;
  post: PostModel | null;
  postId: number;
  blogId: number;
  url: string;
  title: string;
  messageKey: string;

  constructor(
    kind: string,
    site: SiteModel | null = null,
    post: PostModel | null = null,
    postId: number = 0,
    blogId: number = 0,
    url: string = '',
    title: string = '',
    messageKey: string = ''
  ) {
    this.kind = kind;
    this.site = site;
    this.post = post;
    this.postId = postId;
    this.blogId = blogId;
    this.url = url;
    this.title = title;
    this.messageKey = messageKey;
  }
}

export class PostRsConfirmation {
  type: string;
  postId: number;

  constructor(type: string, postId: number) {
    this.type = type;
    this.postId = postId;
  }
}

export class PostRsMenuAction implements RsMenuAction {
  private nameVal: string;
  private destructiveVal: boolean;
  private quickTypeVal: ContentListQuickActionType | null;

  private constructor(name: string, isDestructive: boolean = false, quickActionType: ContentListQuickActionType | null = null) {
    this.nameVal = name;
    this.destructiveVal = isDestructive;
    this.quickTypeVal = quickActionType;
  }

  getName(): string {
    return this.nameVal;
  }

  getIsDestructive(): boolean {
    return this.destructiveVal;
  }

  getQuickActionType(): ContentListQuickActionType | null {
    return this.quickTypeVal;
  }

  static readonly SETTINGS: PostRsMenuAction = new PostRsMenuAction('SETTINGS');
  static readonly VIEW: PostRsMenuAction = new PostRsMenuAction('VIEW', false, ContentListQuickActionType.VIEW);
  static readonly READ: PostRsMenuAction = new PostRsMenuAction('READ');
  static readonly PUBLISH: PostRsMenuAction = new PostRsMenuAction('PUBLISH');
  static readonly MOVE_TO_DRAFT: PostRsMenuAction = new PostRsMenuAction('MOVE_TO_DRAFT');
  static readonly DUPLICATE: PostRsMenuAction = new PostRsMenuAction('DUPLICATE');
  static readonly SHARE: PostRsMenuAction = new PostRsMenuAction('SHARE');
  static readonly BLAZE: PostRsMenuAction = new PostRsMenuAction('BLAZE');
  static readonly STATS: PostRsMenuAction = new PostRsMenuAction('STATS', false, ContentListQuickActionType.STATS);
  static readonly COMMENTS: PostRsMenuAction = new PostRsMenuAction('COMMENTS');
  static readonly TRASH: PostRsMenuAction = new PostRsMenuAction('TRASH', true);
  static readonly DELETE_PERMANENTLY: PostRsMenuAction = new PostRsMenuAction('DELETE_PERMANENTLY', true);

  static valueOf(name: string): PostRsMenuAction {
    switch (name) {
      case 'SETTINGS': return PostRsMenuAction.SETTINGS;
      case 'VIEW': return PostRsMenuAction.VIEW;
      case 'READ': return PostRsMenuAction.READ;
      case 'PUBLISH': return PostRsMenuAction.PUBLISH;
      case 'MOVE_TO_DRAFT': return PostRsMenuAction.MOVE_TO_DRAFT;
      case 'DUPLICATE': return PostRsMenuAction.DUPLICATE;
      case 'SHARE': return PostRsMenuAction.SHARE;
      case 'BLAZE': return PostRsMenuAction.BLAZE;
      case 'STATS': return PostRsMenuAction.STATS;
      case 'COMMENTS': return PostRsMenuAction.COMMENTS;
      case 'TRASH': return PostRsMenuAction.TRASH;
      case 'DELETE_PERMANENTLY': return PostRsMenuAction.DELETE_PERMANENTLY;
      default: throw new Error(`Unknown PostRsMenuAction ${name}`);
    }
  }
}

export type PostRsUiModel = ContentItemUiModel<PostRsMenuAction>;

export function postToContentListRowUiState(post: PostRsUiModel): ContentListRowUiState {
  return new ContentListRowUiState(
    post.remoteId,
    post.title,
    post.excerpt,
    post.date,
    post.authorDisplayName,
    post.featuredImage !== null ? post.featuredImage.thumbnail : null,
    post.featuredImage !== null ? post.featuredImage.hero : null,
    post.featuredImageId !== 0 && post.featuredImage === null && !post.isFeaturedImageUnresolvable,
    post.viewCount,
    post.commentCount,
    post.areMetricsPending,
    post.badges,
    post.displayState === ContentDisplayState.FETCHING_WITH_DATA,
    post.displayState === ContentDisplayState.FAILED_WITH_DATA
  );
}

export function isPostHeroFor(post: PostRsUiModel, showDateGroups: boolean, density: ContentListDensity): boolean {
  return !isDensityCondensed(density) &&
    showDateGroups &&
    post.featuredImageId !== 0 &&
    !post.isFeaturedImageUnresolvable;
}

export function statusToLabelKey(status: RsPostStatus | null): string | null {
  if (status === null) {
    return null;
  }
  switch (status.value) {
    case 'publish': return 'post_status_post_published';
    case 'draft': return 'post_status_draft';
    case 'pending': return 'post_status_pending_review';
    case 'private': return 'post_status_post_private';
    case 'future': return 'post_status_post_scheduled';
    case 'trash': return 'post_status_post_trashed';
    default: return null;
  }
}
