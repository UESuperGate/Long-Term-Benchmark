export enum TagsFeedUiState {
  INITIAL,
  LOADING,
  LOADED,
  EMPTY,
  NO_CONNECTION
}

export enum TagsFeedPostListState {
  INITIAL,
  LOADING,
  LOADED,
  ERROR_DEFAULT
}

export enum TagsFeedMenuAction {
  VISIT_SITE,
  SITE_NOTIFICATIONS,
  TOGGLE_SEEN_STATUS,
  BOOKMARK,
  SHARE,
  FOLLOW,
  SPACER_NO_ACTION,
  BLOCK_SITE,
  REPORT_POST,
  REPORT_USER,
  BLOCK_USER
}

export enum TagsFeedNavigation {
  TAG_PREVIEW,
  POST_DETAIL,
  BLOG_PREVIEW,
  SHARE_POST,
  BOOKMARK_DIALOG,
  OPEN_URL
}

export interface TagsFeedTag {
  tagSlug: string;
  tagTitle: string;
  tagType: number;
}

export interface TagsFeedPost {
  postId: number;
  blogId: number;
  feedId: number;
  title: string;
  excerpt: string;
  blogName: string;
  blogUrl: string;
  featuredImage: string;
  dateLine: string;
  numLikes: number;
  numReplies: number;
  isLiked: boolean;
  isFollowed: boolean;
  isBookmarked: boolean;
  isSeen: boolean;
  isSeenSupported: boolean;
  isNotificationsEnabled: boolean;
  authorId: number;
  authorBlogId: number;
}

@ObservedV2
export class TagsFeedPostItem {
  postId: number;
  blogId: number;
  @Trace isLiked: boolean;
  @Trace isLikeEnabled: boolean = true;

  constructor(post: TagsFeedPost) {
    this.postId = post.postId;
    this.blogId = post.blogId;
    this.isLiked = post.isLiked;
  }
}

@ObservedV2
export class TagFeedItem {
  tag: TagsFeedTag;
  @Trace postListState: TagsFeedPostListState = TagsFeedPostListState.INITIAL;
  @Trace posts: TagsFeedPostItem[] = [];

  constructor(tag: TagsFeedTag) {
    this.tag = tag;
  }
}

export interface TagsFeedMenuItem {
  key: string;
  action: TagsFeedMenuAction;
  label: Resource;
  labelColor: Resource;
  icon: Resource;
  iconColor: Resource;
}

export interface TagsFeedSnackbar {
  id: number;
  message: Resource;
  boldArgument: string;
  usesThisSiteFallback: boolean;
  actionLabel?: Resource;
  onAction?: () => void;
}

export type TagsFeedNavigationEvent =
  | { type: TagsFeedNavigation.TAG_PREVIEW; tag: TagsFeedTag }
  | { type: TagsFeedNavigation.POST_DETAIL; post: TagsFeedPost }
  | { type: TagsFeedNavigation.BLOG_PREVIEW; post: TagsFeedPost }
  | { type: TagsFeedNavigation.SHARE_POST; post: TagsFeedPost }
  | { type: TagsFeedNavigation.BOOKMARK_DIALOG }
  | { type: TagsFeedNavigation.OPEN_URL; url: string };