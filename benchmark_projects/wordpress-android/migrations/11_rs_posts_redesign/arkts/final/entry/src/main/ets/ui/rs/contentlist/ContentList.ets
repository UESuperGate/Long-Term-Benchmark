/*
 * ArkTS port of ui/rs/contentlist (WordPress Android 27.7): shared content item model, mapper,
 * density enum, quick actions vs overflow menu split.
 */
import { AnyPostWithEditContext, PostCommentStatus, PostItemState, PostItemStateKind, RsPostStatus } from '../../../sdk/Sdk';
import { statusToLabelKey } from '../../postsrs/PostRsModels';
import { FeaturedImageUrls } from '../data/MediaDisplayUrl';
import { RsDateFormatter } from '../RsCore';

export const THUMBNAIL_SIZE_DP: number = 72;
export const HERO_IMAGE_HEIGHT_DP: number = 130;
export const SEARCH_DEBOUNCE_MS: number = 250;
export const MIN_SEARCH_QUERY_LENGTH: number = 3;

export enum ContentDisplayState {
  NORMAL = 'NORMAL',
  FETCHING_WITH_DATA = 'FETCHING_WITH_DATA',
  FAILED_WITH_DATA = 'FAILED_WITH_DATA',
  PLACEHOLDER = 'PLACEHOLDER',
  ERROR = 'ERROR'
}

export enum ContentListDensity {
  COMFORTABLE = 'COMFORTABLE',
  CONDENSED = 'CONDENSED'
}

export function densityOf(isCondensed: boolean): ContentListDensity {
  return isCondensed ? ContentListDensity.CONDENSED : ContentListDensity.COMFORTABLE;
}

export function isDensityCondensed(density: ContentListDensity): boolean {
  return density === ContentListDensity.CONDENSED;
}

export enum ContentListQuickActionType {
  EDIT = 'EDIT',
  VIEW = 'VIEW',
  STATS = 'STATS'
}

function quickActionOrder(t: ContentListQuickActionType): number {
  switch (t) {
    case ContentListQuickActionType.EDIT:
      return 0;
    case ContentListQuickActionType.VIEW:
      return 1;
    default:
      return 2;
  }
}

export interface RsMenuAction {
  getName(): string;
  getIsDestructive(): boolean;
  getQuickActionType(): ContentListQuickActionType | null;
}

export class ContentListQuickAction {
  type: ContentListQuickActionType;
  onClick: () => void;

  constructor(type: ContentListQuickActionType, onClick: () => void) {
    this.type = type;
    this.onClick = onClick;
  }
}

export class ContentListRowActions<A extends RsMenuAction> {
  quickActions: ContentListQuickAction[];
  menuActions: A[];

  constructor(quickActions: ContentListQuickAction[] = [], menuActions: A[] = []) {
    this.quickActions = quickActions;
    this.menuActions = menuActions;
  }
}

export function toContentListRowActions<A extends RsMenuAction>(
  actions: A[],
  onEdit: (() => void) | null,
  showQuickActions: boolean,
  onAction: (action: A) => void
): ContentListRowActions<A> {
  if (!showQuickActions) {
    return new ContentListRowActions<A>([], actions);
  }
  const quickActions: ContentListQuickAction[] = [];
  const menuActions: A[] = [];
  for (let i = 0; i < actions.length; i++) {
    const action = actions[i];
    const qt = action.getQuickActionType();
    if (qt !== null) {
      quickActions.push(new ContentListQuickAction(qt, () => onAction(action)));
    } else {
      menuActions.push(action);
    }
  }
  if (onEdit !== null) {
    quickActions.push(new ContentListQuickAction(ContentListQuickActionType.EDIT, onEdit));
  }
  quickActions.sort((a: ContentListQuickAction, b: ContentListQuickAction) => quickActionOrder(a.type) - quickActionOrder(b.type));
  return new ContentListRowActions<A>(quickActions, menuActions);
}

export class ContentItemUiModel<A extends RsMenuAction> {
  remoteId: number;
  title: string;
  excerpt: string;
  date: string;
  dateGmtMillis: number = 0;
  parentId: number = 0;
  viewCount: number | null = null;
  commentCount: number | null = null;
  areMetricsPending: boolean = false;
  lastModified: string = '';
  link: string = '';
  hasPassword: boolean = false;
  commentsOpen: boolean = false;
  status: RsPostStatus | null = null;
  statusLabelKey: string | null = null;
  authorId: number = 0;
  authorDisplayName: string | null = null;
  featuredImageId: number = 0;
  featuredImage: FeaturedImageUrls | null = null;
  isFeaturedImageUnresolvable: boolean = false;
  actions: A[] = [];
  badges: string[] = [];
  displayState: ContentDisplayState = ContentDisplayState.NORMAL;

  constructor(remoteId: number, title: string, excerpt: string, date: string) {
    this.remoteId = remoteId;
    this.title = title;
    this.excerpt = excerpt;
    this.date = date;
  }

  get isTrashed(): boolean {
    return this.status !== null && this.status.value === RsPostStatus.TRASH.value;
  }

  copy(): ContentItemUiModel<A> {
    const m = new ContentItemUiModel<A>(this.remoteId, this.title, this.excerpt, this.date);
    m.dateGmtMillis = this.dateGmtMillis;
    m.parentId = this.parentId;
    m.viewCount = this.viewCount;
    m.commentCount = this.commentCount;
    m.areMetricsPending = this.areMetricsPending;
    m.lastModified = this.lastModified;
    m.link = this.link;
    m.hasPassword = this.hasPassword;
    m.commentsOpen = this.commentsOpen;
    m.status = this.status;
    m.statusLabelKey = this.statusLabelKey;
    m.authorId = this.authorId;
    m.authorDisplayName = this.authorDisplayName;
    m.featuredImageId = this.featuredImageId;
    m.featuredImage = this.featuredImage;
    m.isFeaturedImageUnresolvable = this.isFeaturedImageUnresolvable;
    m.actions = this.actions;
    m.badges = this.badges;
    m.displayState = this.displayState;
    return m;
  }
}

export class ContentListRowUiState {
  id: number;
  title: string;
  excerpt: string;
  dateLabel: string;
  authorName: string | null;
  thumbnailImageUrl: string | null;
  heroImageUrl: string | null;
  isImagePending: boolean;
  viewCount: number | null;
  commentCount: number | null;
  areMetricsPending: boolean;
  badges: string[];
  isSyncing: boolean;
  hasSyncFailed: boolean;

  constructor(
    id: number,
    title: string,
    excerpt: string,
    dateLabel: string,
    authorName: string | null,
    thumbnailImageUrl: string | null,
    heroImageUrl: string | null,
    isImagePending: boolean,
    viewCount: number | null,
    commentCount: number | null,
    areMetricsPending: boolean,
    badges: string[],
    isSyncing: boolean,
    hasSyncFailed: boolean
  ) {
    this.id = id;
    this.title = title;
    this.excerpt = excerpt;
    this.dateLabel = dateLabel;
    this.authorName = authorName;
    this.thumbnailImageUrl = thumbnailImageUrl;
    this.heroImageUrl = heroImageUrl;
    this.isImagePending = isImagePending;
    this.viewCount = viewCount;
    this.commentCount = commentCount;
    this.areMetricsPending = areMetricsPending;
    this.badges = badges;
    this.isSyncing = isSyncing;
    this.hasSyncFailed = hasSyncFailed;
  }
}

function stripHtml(raw: string): string {
  return raw.replace(/<[^>]*>/g, '').trim();
}

function entityToContentItem<A extends RsMenuAction>(
  item: AnyPostWithEditContext,
  showStatus: boolean,
  nowMs: number,
  nowLabel: string,
  displayState: ContentDisplayState
): ContentItemUiModel<A> {
  const title = item.titleRaw !== null && item.titleRaw.trim().length > 0
    ? item.titleRaw
    : (item.titleRendered !== null ? item.titleRendered : '');
  const rawExcerpt = item.excerptRaw !== null && item.excerptRaw.trim().length > 0
    ? item.excerptRaw
    : (item.excerptRendered !== null ? item.excerptRendered : '');
  const date = RsDateFormatter.format(item.dateGmtMs, nowMs, nowLabel, item.status.value === RsPostStatus.FUTURE.value);
  const m = new ContentItemUiModel<A>(item.id, title, stripHtml(rawExcerpt), date);
  m.dateGmtMillis = item.dateGmtMs;
  m.parentId = item.parent !== null ? item.parent : 0;
  m.lastModified = item.modifiedGmt;
  m.link = item.link;
  m.hasPassword = item.password !== null && item.password.length > 0;
  m.commentsOpen = item.commentStatus === PostCommentStatus.OPEN;
  m.status = item.status;
  m.statusLabelKey = showStatus ? statusToLabelKey(item.status) : null;
  m.authorId = item.author !== null ? item.author : 0;
  m.featuredImageId = item.featuredMedia !== null ? item.featuredMedia : 0;
  const badges: string[] = [];
  if (item.status.value === RsPostStatus.PRIVATE.value) {
    badges.push('post_status_post_private');
  }
  if (item.status.value === RsPostStatus.PENDING.value) {
    badges.push('post_status_pending_review');
  }
  if (item.sticky === true) {
    badges.push('post_status_sticky');
  }
  m.badges = badges;
  m.displayState = displayState;
  return m;
}

export function postItemStateToContentItem<A extends RsMenuAction>(
  state: PostItemState,
  remoteId: number,
  nowMs: number,
  nowLabel: string,
  showStatus: boolean = false
): ContentItemUiModel<A> {
  if (state.data !== null && (state.kind === PostItemStateKind.FRESH || state.kind === PostItemStateKind.STALE)) {
    return entityToContentItem<A>(state.data, showStatus, nowMs, nowLabel, ContentDisplayState.NORMAL);
  }
  if (state.data !== null && state.kind === PostItemStateKind.FETCHING_WITH_DATA) {
    return entityToContentItem<A>(state.data, showStatus, nowMs, nowLabel, ContentDisplayState.FETCHING_WITH_DATA);
  }
  if (state.data !== null && state.kind === PostItemStateKind.FAILED_WITH_DATA) {
    return entityToContentItem<A>(state.data, showStatus, nowMs, nowLabel, ContentDisplayState.FAILED_WITH_DATA);
  }
  const blank = new ContentItemUiModel<A>(remoteId, '', '', '');
  blank.displayState = state.kind === PostItemStateKind.FAILED ? ContentDisplayState.ERROR : ContentDisplayState.PLACEHOLDER;
  return blank;
}
