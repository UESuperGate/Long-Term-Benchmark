/*
 * ArkTS port of the SDK-side APIs used by the posts screens in WordPress Android (27.0 -> 27.7):
 * FluxC (SiteModel, PostModel, PostStore, PostSqlUtils, AccountStore, Dispatcher), wordpress-rs
 * (ObservablePostCollection, WpPostsEndpoint, WpMediaEndpoint, WpUsersEndpoint, WpCommentsEndpoint),
 * StatsDataSource, AppPrefsWrapper, WpComWpRsFeatureConfig, BlazeFeatureUtils and platform wrappers.
 */
export enum AuthorFilterSelection {
  EVERYONE = 'EVERYONE',
  ME = 'ME'
}

export class SiteModel {
  static readonly ORIGIN_WPCOM_REST: number = 1;
  static readonly ORIGIN_XMLRPC: number = 2;
  static readonly ORIGIN_APP_PASSWORD: number = 3;

  id: number;
  siteId: number;
  url: string;
  isWpCom: boolean;
  isJetpackConnected: boolean;
  origin: number;
  apiRestUsernamePlain: string | null;
  apiRestPasswordPlain: string | null;
  isSingleUserSite: boolean | null;
  hasCapabilityEditOthersPosts: boolean;
  hasCapabilityPublishPosts: boolean;
  hasCapabilityViewStats: boolean;
  isPhotonCapable: boolean;

  constructor(
    id: number = 1,
    siteId: number = 1,
    url: string = 'https://example.blog',
    isWpCom: boolean = false,
    isJetpackConnected: boolean = false,
    origin: number = SiteModel.ORIGIN_APP_PASSWORD,
    apiRestUsernamePlain: string | null = null,
    apiRestPasswordPlain: string | null = null,
    isSingleUserSite: boolean | null = null,
    hasCapabilityEditOthersPosts: boolean = true,
    hasCapabilityPublishPosts: boolean = true,
    hasCapabilityViewStats: boolean = false,
    isPhotonCapable: boolean = false
  ) {
    this.id = id;
    this.siteId = siteId;
    this.url = url;
    this.isWpCom = isWpCom;
    this.isJetpackConnected = isJetpackConnected;
    this.origin = origin;
    this.apiRestUsernamePlain = apiRestUsernamePlain;
    this.apiRestPasswordPlain = apiRestPasswordPlain;
    this.isSingleUserSite = isSingleUserSite;
    this.hasCapabilityEditOthersPosts = hasCapabilityEditOthersPosts;
    this.hasCapabilityPublishPosts = hasCapabilityPublishPosts;
    this.hasCapabilityViewStats = hasCapabilityViewStats;
    this.isPhotonCapable = isPhotonCapable;
  }

  hasApplicationPassword(): boolean {
    return this.apiRestUsernamePlain !== null &&
      this.apiRestUsernamePlain.length > 0 &&
      this.apiRestPasswordPlain !== null &&
      this.apiRestPasswordPlain.length > 0;
  }

  get isUsingWpComRestApi(): boolean {
    return (this.isWpCom || this.isJetpackConnected) && this.origin === SiteModel.ORIGIN_WPCOM_REST;
  }
}

export class AccountModel {
  userId: number;
  avatarUrl: string | null;
  accessToken: string | null;

  constructor(userId: number = 0, avatarUrl: string | null = null, accessToken: string | null = null) {
    this.userId = userId;
    this.avatarUrl = avatarUrl;
    this.accessToken = accessToken;
  }
}

export interface AccountStore {
  getAccount(): AccountModel | null;
}

export interface AppPrefsWrapper {
  getPostListAuthorSelection(): AuthorFilterSelection;
  setPostListAuthorSelection(selection: AuthorFilterSelection): void;
  getIsContentListCondensed(): boolean;
  setIsContentListCondensed(condensed: boolean): void;
}

export interface WpComWpRsFeatureConfig {
  isEnabled(): boolean;
}

export interface BlazeFeatureUtils {
  isSiteBlazeEligible(site: SiteModel): boolean;
}

export interface DisplayMetricsProvider {
  getDensity(): number;
  getWidthPixels(): number;
  dpToPx(dp: number): number;
}

export interface Cancellable {
  cancel(): void;
}

export class NoopCancellable implements Cancellable {
  cancel(): void {}
}

// --- FluxC ---------------------------------------------------------------------------------------------------

export enum FluxCPostStatus {
  PUBLISHED = 'publish',
  DRAFT = 'draft',
  PENDING = 'pending',
  PRIVATE = 'private',
  SCHEDULED = 'future',
  TRASHED = 'trash'
}

export class PostModel {
  localPostId: number = 0;
  localSiteId: number = 0;
  remotePostId: number = 0;
  title: string = '';
  content: string = '';
  status: string = FluxCPostStatus.DRAFT;
  isPage: boolean = false;
  isLocallyChanged: boolean = false;
  remoteLastModified: string = '';
  categoryIdList: number[] = [];
  postFormat: string = '';
}

export class CauseOfOnPostChanged {
  static readonly KIND_UPDATE: string = 'UPDATE';
  static readonly KIND_DELETE: string = 'DELETE';
  static readonly KIND_RESTORE: string = 'RESTORE';
  static readonly KIND_OTHER: string = 'OTHER';

  kind: string;
  localPostId: number;
  isLocalUpdate: boolean;

  constructor(kind: string, localPostId: number = 0, isLocalUpdate: boolean = false) {
    this.kind = kind;
    this.localPostId = localPostId;
    this.isLocalUpdate = isLocalUpdate;
  }
}

export class OnPostChanged {
  causeOfChange: CauseOfOnPostChanged;
  isError: boolean;

  constructor(causeOfChange: CauseOfOnPostChanged, isError: boolean = false) {
    this.causeOfChange = causeOfChange;
    this.isError = isError;
  }
}

export class OnPostUploaded {
  post: PostModel | null;
  isError: boolean;

  constructor(post: PostModel | null, isError: boolean = false) {
    this.post = post;
    this.isError = isError;
  }
}

export interface PostChangeSubscriber {
  onPostChanged(event: OnPostChanged): void;
  onPostUploaded(event: OnPostUploaded): void;
}

export interface Dispatcher {
  register(subscriber: PostChangeSubscriber): void;
  unregister(subscriber: PostChangeSubscriber): void;
}

export class FluxCResult<T> {
  data: T | null;
  error: string | null;

  constructor(data: T | null, error: string | null) {
    this.data = data;
    this.error = error;
  }
}

export class LegacyPostsPage {
  posts: PostModel[];
  hasMore: boolean;

  constructor(posts: PostModel[], hasMore: boolean) {
    this.posts = posts;
    this.hasMore = hasMore;
  }
}

export type LegacyPostsCallback = (result: FluxCResult<LegacyPostsPage>) => void;

export interface PostStore {
  getPostByRemotePostId(remotePostId: number, site: SiteModel): PostModel | null;
  getPostByLocalPostId(localPostId: number): PostModel | null;
  instantiatePostModel(
    site: SiteModel,
    isPage: boolean,
    title: string,
    content: string,
    status: string,
    categoryIds: number[],
    postFormat: string,
    isLocalDraft: boolean
  ): PostModel;
  fetchPosts(
    site: SiteModel,
    statuses: FluxCPostStatus[],
    offset: number,
    num: number,
    callback: LegacyPostsCallback
  ): Cancellable;
}

export interface PostSqlUtils {
  insertOrUpdatePost(post: PostModel, overwriteLocalChanges: boolean): void;
}

// --- wordpress-rs --------------------------------------------------------------------------------------------

export class RsPostStatus {
  value: string;

  private constructor(value: string) {
    this.value = value;
  }

  static readonly PUBLISH: RsPostStatus = new RsPostStatus('publish');
  static readonly DRAFT: RsPostStatus = new RsPostStatus('draft');
  static readonly PENDING: RsPostStatus = new RsPostStatus('pending');
  static readonly PRIVATE: RsPostStatus = new RsPostStatus('private');
  static readonly FUTURE: RsPostStatus = new RsPostStatus('future');
  static readonly TRASH: RsPostStatus = new RsPostStatus('trash');
  static readonly ANY: RsPostStatus = new RsPostStatus('any');

  static custom(value: string): RsPostStatus {
    return new RsPostStatus(value);
  }
}

export enum WpApiParamOrder {
  ASC = 'ASC',
  DESC = 'DESC'
}

export enum PostCommentStatus {
  OPEN = 'OPEN',
  CLOSED = 'CLOSED'
}

export enum PostEndpointType {
  POSTS = 'POSTS',
  PAGES = 'PAGES'
}

export class PostListFilter {
  status: RsPostStatus[];
  order: WpApiParamOrder;
  search: string | null;
  author: number[];

  constructor(
    status: RsPostStatus[],
    order: WpApiParamOrder = WpApiParamOrder.DESC,
    search: string | null = null,
    author: number[] = []
  ) {
    this.status = status;
    this.order = order;
    this.search = search;
    this.author = author;
  }
}

export class AnyPostWithEditContext {
  id: number;
  titleRaw: string | null;
  titleRendered: string | null;
  excerptRaw: string | null;
  excerptRendered: string | null;
  dateGmtMs: number;
  modifiedGmt: string;
  link: string;
  author: number | null;
  featuredMedia: number | null;
  password: string | null;
  commentStatus: PostCommentStatus;
  status: RsPostStatus;
  sticky: boolean | null;
  parent: number | null;

  constructor(
    id: number,
    titleRaw: string | null,
    titleRendered: string | null,
    excerptRaw: string | null,
    excerptRendered: string | null,
    dateGmtMs: number,
    modifiedGmt: string,
    link: string,
    author: number | null,
    featuredMedia: number | null,
    password: string | null,
    commentStatus: PostCommentStatus,
    status: RsPostStatus,
    sticky: boolean | null,
    parent: number | null = null
  ) {
    this.id = id;
    this.titleRaw = titleRaw;
    this.titleRendered = titleRendered;
    this.excerptRaw = excerptRaw;
    this.excerptRendered = excerptRendered;
    this.dateGmtMs = dateGmtMs;
    this.modifiedGmt = modifiedGmt;
    this.link = link;
    this.author = author;
    this.featuredMedia = featuredMedia;
    this.password = password;
    this.commentStatus = commentStatus;
    this.status = status;
    this.sticky = sticky;
    this.parent = parent;
  }
}

export enum PostItemStateKind {
  FRESH = 'FRESH',
  STALE = 'STALE',
  FETCHING_WITH_DATA = 'FETCHING_WITH_DATA',
  FAILED_WITH_DATA = 'FAILED_WITH_DATA',
  MISSING = 'MISSING',
  FETCHING = 'FETCHING',
  FAILED = 'FAILED'
}

export class PostItemState {
  kind: PostItemStateKind;
  data: AnyPostWithEditContext | null;
  errorMessage: string | null;

  constructor(kind: PostItemStateKind, data: AnyPostWithEditContext | null = null, errorMessage: string | null = null) {
    this.kind = kind;
    this.data = data;
    this.errorMessage = errorMessage;
  }
}

export class PostCollectionItem {
  id: number;
  state: PostItemState;

  constructor(id: number, state: PostItemState) {
    this.id = id;
    this.state = state;
  }
}

export enum CollectionListState {
  IDLE = 'IDLE',
  FETCHING_FIRST_PAGE = 'FETCHING_FIRST_PAGE',
  FETCHING_NEXT_PAGE = 'FETCHING_NEXT_PAGE',
  ERROR = 'ERROR'
}

export class CollectionListInfo {
  state: CollectionListState;
  hasMorePages: boolean;

  constructor(state: CollectionListState, hasMorePages: boolean) {
    this.state = state;
    this.hasMorePages = hasMorePages;
  }
}

export type UnitRequestCallback = (result: WpRequestResult<boolean>) => void;
export type ObserverCallback = () => void;

export interface ObservablePostCollection {
  refresh(callback: UnitRequestCallback): Cancellable;
  loadNextPage(callback: UnitRequestCallback): Cancellable;
  loadItems(): PostCollectionItem[];
  listInfo(): CollectionListInfo | null;
  addDataObserver(observer: ObserverCallback): void;
  addListInfoObserver(observer: ObserverCallback): void;
  close(): void;
}

export enum RequestExecutionErrorReason {
  DeviceIsOfflineError = 'DeviceIsOfflineError',
  NonExistentSiteError = 'NonExistentSiteError',
  ConnectionError = 'ConnectionError',
  HttpTimeoutError = 'HttpTimeoutError',
  GenericError = 'GenericError',
  HttpError = 'HttpError',
  HttpAuthenticationRejectedError = 'HttpAuthenticationRejectedError',
  HttpAuthenticationRequiredError = 'HttpAuthenticationRequiredError'
}

export class WpErrorCode {
  code: string;

  constructor(code: string) {
    this.code = code;
  }

  static readonly Unauthorized: string = 'Unauthorized';
  static readonly ApplicationPasswordNotFound: string = 'ApplicationPasswordNotFound';
  static readonly NoAuthenticatedAppPassword: string = 'NoAuthenticatedAppPassword';
  static readonly PostInvalidPageNumber: string = 'PostInvalidPageNumber';
}

export class RsApiException {
  reason: RequestExecutionErrorReason | null;
  errorCode: WpErrorCode | null;
  statusCode: number | null;
  message: string | null;

  constructor(
    reason: RequestExecutionErrorReason | null = null,
    errorCode: WpErrorCode | null = null,
    statusCode: number | null = null,
    message: string | null = null
  ) {
    this.reason = reason;
    this.errorCode = errorCode;
    this.statusCode = statusCode;
    this.message = message;
  }
}

export class WpRequestResult<T> {
  isSuccess: boolean;
  data: T | null;
  errorMessage: string | null;
  reason: RequestExecutionErrorReason | null;
  errorCode: WpErrorCode | null;
  statusCode: number | null;

  constructor(
    isSuccess: boolean,
    data: T | null = null,
    errorMessage: string | null = null,
    reason: RequestExecutionErrorReason | null = null,
    errorCode: WpErrorCode | null = null,
    statusCode: number | null = null
  ) {
    this.isSuccess = isSuccess;
    this.data = data;
    this.errorMessage = errorMessage;
    this.reason = reason;
    this.errorCode = errorCode;
    this.statusCode = statusCode;
  }
}

export class MediaSizeItem {
  width: number;
  height: number;
  url: string;

  constructor(width: number, height: number, url: string) {
    this.width = width;
    this.height = height;
    this.url = url;
  }
}

export class MediaItem {
  id: number;
  sourceUrl: string;
  width: number;
  height: number;
  sizes: MediaSizeItem[];

  constructor(id: number, sourceUrl: string, width: number, height: number, sizes: MediaSizeItem[]) {
    this.id = id;
    this.sourceUrl = sourceUrl;
    this.width = width;
    this.height = height;
    this.sizes = sizes;
  }
}

export class UserItem {
  id: number;
  name: string;

  constructor(id: number, name: string) {
    this.id = id;
    this.name = name;
  }
}

export class CommentStub {
  id: number;
  postId: number;

  constructor(id: number, postId: number) {
    this.id = id;
    this.postId = postId;
  }
}

export class CommentsBatchResponse {
  comments: CommentStub[];
  total: number | null;

  constructor(comments: CommentStub[], total: number | null) {
    this.comments = comments;
    this.total = total;
  }
}

export type RetrievePostCallback = (result: WpRequestResult<AnyPostWithEditContext>) => void;
export type AuthorIdsCallback = (result: WpRequestResult<number[]>) => void;
export type MediaListCallback = (result: WpRequestResult<MediaItem[]>) => void;
export type UsersListCallback = (result: WpRequestResult<UserItem[]>) => void;
export type CommentsBatchCallback = (result: WpRequestResult<CommentsBatchResponse>) => void;

export interface WpPostsEndpoint {
  getObservablePostMetadataCollectionWithEditContext(
    endpointType: PostEndpointType,
    filter: PostListFilter,
    perPage: number
  ): ObservablePostCollection;
  retrieveWithEditContext(endpointType: PostEndpointType, postId: number, callback: RetrievePostCallback): Cancellable;
  trashPost(endpointType: PostEndpointType, postId: number, callback: UnitRequestCallback): Cancellable;
  deletePostPermanently(endpointType: PostEndpointType, postId: number, callback: UnitRequestCallback): Cancellable;
  updatePost(endpointType: PostEndpointType, postId: number, status: RsPostStatus, callback: UnitRequestCallback): Cancellable;
  listPublishedAuthorIds(postType: string, callback: AuthorIdsCallback): Cancellable;
}

export interface WpMediaEndpoint {
  listWithEditContext(includeIds: number[], perPage: number, callback: MediaListCallback): Cancellable;
}

export interface WpUsersEndpoint {
  listWithViewContext(includeIds: number[], perPage: number, callback: UsersListCallback): Cancellable;
}

export interface WpCommentsEndpoint {
  filterListWithViewContext(postIds: number[], perPage: number, callback: CommentsBatchCallback): Cancellable;
}

export interface WpService {
  posts(): WpPostsEndpoint;
  media(): WpMediaEndpoint;
  users(): WpUsersEndpoint;
  comments(): WpCommentsEndpoint;
}

export interface WpServiceProvider {
  getService(site: SiteModel): WpService;
}

export class PostViewsDataResult {
  isSuccess: boolean;
  totalViews: number | null;
  errorReason: string | null;

  constructor(isSuccess: boolean, totalViews: number | null = null, errorReason: string | null = null) {
    this.isSuccess = isSuccess;
    this.totalViews = totalViews;
    this.errorReason = errorReason;
  }
}

export type PostViewsCallback = (result: PostViewsDataResult) => void;

export interface StatsDataSource {
  fetchPostViews(siteId: number, postId: number, callback: PostViewsCallback): Cancellable;
}

// --- platform ------------------------------------------------------------------------------------------------

export interface NetworkUtilsWrapper {
  isNetworkAvailable(): boolean;
}

export type DelayedTask = () => void;

export interface MainScheduler {
  postDelayed(delayMs: number, task: DelayedTask): Cancellable;
  currentTimeMillis(): number;
}

export type SnackbarAction = () => void;

export class SnackbarMessage {
  message: string;
  args: number[];
  actionLabel: string | null;
  onAction: SnackbarAction | null;

  constructor(
    message: string,
    args: number[] = [],
    actionLabel: string | null = null,
    onAction: SnackbarAction | null = null
  ) {
    this.message = message;
    this.args = args;
    this.actionLabel = actionLabel;
    this.onAction = onAction;
  }
}
