/*
 * Fixture-backed leaves standing in for the WordPress REST API (FluxC and wordpress-rs), WP.com stats,
 * preferences, feature flags, network state and the main-thread clock. Production code only sees the
 * interfaces from sdk/Sdk. Every request is appended to the effect log when sent.
 */
import {
  AccountModel, AccountStore, AnyPostWithEditContext, AppPrefsWrapper, AuthorFilterSelection,
  AuthorIdsCallback, BlazeFeatureUtils, Cancellable, CollectionListInfo, CollectionListState,
  CommentsBatchCallback, CommentsBatchResponse, CommentStub, DelayedTask, Dispatcher, DisplayMetricsProvider,
  FluxCPostStatus, FluxCResult, LegacyPostsCallback, LegacyPostsPage, MainScheduler, MediaItem, MediaListCallback,
  MediaSizeItem, NetworkUtilsWrapper, ObservablePostCollection, ObserverCallback, OnPostChanged, OnPostUploaded,
  PostChangeSubscriber, PostCollectionItem, PostCommentStatus, PostEndpointType, PostItemState, PostItemStateKind,
  PostListFilter, PostModel, PostSqlUtils, PostStore, PostViewsCallback, PostViewsDataResult,
  RequestExecutionErrorReason, RetrievePostCallback, RsPostStatus, SiteModel, StatsDataSource,
  UnitRequestCallback, UserItem, UsersListCallback, WpApiParamOrder, WpCommentsEndpoint, WpComWpRsFeatureConfig,
  WpErrorCode, WpMediaEndpoint, WpPostsEndpoint, WpRequestResult, WpService, WpServiceProvider, WpUsersEndpoint
} from '../../sdk/Sdk';

export class EffectLog {
  rows: Record<string, Object | null>[] = [];

  emit(row: Record<string, Object | null>): void {
    this.rows.push(row);
  }
}

function strVal(obj: Record<string, Object>, key: string, fallback: string = ''): string {
  const v = obj[key];
  return typeof v === 'string' ? v : fallback;
}

function numVal(obj: Record<string, Object>, key: string, fallback: number = 0): number {
  const v = obj[key];
  return typeof v === 'number' ? v : fallback;
}

function boolVal(obj: Record<string, Object>, key: string, fallback: boolean = false): boolean {
  const v = obj[key];
  return typeof v === 'boolean' ? v : fallback;
}

function toNumArray(raw: Object | undefined): number[] {
  if (!Array.isArray(raw)) {
    return [];
  }
  const arr = raw as Object[];
  const out: number[] = [];
  for (let i = 0; i < arr.length; i++) {
    if (typeof arr[i] === 'number') {
      out.push(arr[i] as number);
    }
  }
  return out;
}

function toStrArray(raw: Object | undefined): string[] {
  if (!Array.isArray(raw)) {
    return [];
  }
  const arr = raw as Object[];
  const out: string[] = [];
  for (let i = 0; i < arr.length; i++) {
    if (typeof arr[i] === 'string') {
      out.push(arr[i] as string);
    }
  }
  return out;
}

class ServerPost {
  id: number;
  title: string;
  excerpt: string;
  status: string;
  dateGmtMs: number;
  modifiedGmt: string;
  link: string;
  authorId: number;
  featuredMediaId: number;
  sticky: boolean;
  hasPassword: boolean;
  commentsOpen: boolean;

  constructor(json: Record<string, Object>, defaultDateMs: number) {
    const id = numVal(json, 'id');
    this.id = id;
    this.title = strVal(json, 'title', `Post ${id}`);
    this.excerpt = strVal(json, 'excerpt', '');
    this.status = strVal(json, 'status', 'publish');
    this.dateGmtMs = numVal(json, 'dateGmtMs', defaultDateMs);
    this.modifiedGmt = strVal(json, 'modifiedGmt', '2026-11-24T12:00:00Z');
    this.link = strVal(json, 'link', `https://example.blog/post-${id}/`);
    this.authorId = numVal(json, 'authorId', 0);
    this.featuredMediaId = numVal(json, 'featuredMediaId', 0);
    this.sticky = boolVal(json, 'sticky', false);
    this.hasPassword = boolVal(json, 'hasPassword', false);
    this.commentsOpen = boolVal(json, 'commentsOpen', true);
  }
}

class ServerComment {
  id: number;
  postId: number;
  status: string;

  constructor(json: Record<string, Object>) {
    this.id = numVal(json, 'id');
    this.postId = numVal(json, 'postId');
    this.status = strVal(json, 'status', 'approved');
  }
}

class ListFailure {
  message: string | null;
  reason: RequestExecutionErrorReason | null;
  errorCode: WpErrorCode | null;

  constructor(message: string | null, reason: RequestExecutionErrorReason | null, errorCode: WpErrorCode | null) {
    this.message = message;
    this.reason = reason;
    this.errorCode = errorCode;
  }
}

class PendingRequest implements Cancellable {
  deliver: DelayedTask;
  cancelled: boolean = false;

  constructor(deliver: DelayedTask) {
    this.deliver = deliver;
  }

  cancel(): void {
    this.cancelled = true;
  }
}

class Timer implements Cancellable {
  at: number;
  task: DelayedTask;
  cancelled: boolean = false;

  constructor(at: number, task: DelayedTask) {
    this.at = at;
    this.task = task;
  }

  cancel(): void {
    this.cancelled = true;
  }
}

function rsStatusFromString(value: string): RsPostStatus {
  switch (value) {
    case 'publish':
      return RsPostStatus.PUBLISH;
    case 'draft':
      return RsPostStatus.DRAFT;
    case 'pending':
      return RsPostStatus.PENDING;
    case 'private':
      return RsPostStatus.PRIVATE;
    case 'future':
      return RsPostStatus.FUTURE;
    case 'trash':
      return RsPostStatus.TRASH;
    default:
      return RsPostStatus.custom(value);
  }
}

class FixturePostCollection implements ObservablePostCollection {
  private server: FixtureServer;
  private filter: PostListFilter;
  private perPage: number;
  private closed: boolean = false;
  private dataObservers: ObserverCallback[] = [];
  private listInfoObservers: ObserverCallback[] = [];
  private items: PostCollectionItem[] = [];
  private currentPage: number = 0;
  private info: CollectionListInfo = new CollectionListInfo(CollectionListState.IDLE, false);

  constructor(server: FixtureServer, filter: PostListFilter, perPage: number) {
    this.server = server;
    this.filter = filter;
    this.perPage = perPage;
  }

  private notifyData(): void {
    if (this.closed) {
      return;
    }
    const list = this.dataObservers.slice();
    for (let i = 0; i < list.length; i++) {
      list[i]();
    }
  }

  private notifyListInfo(): void {
    if (this.closed) {
      return;
    }
    const list = this.listInfoObservers.slice();
    for (let i = 0; i < list.length; i++) {
      list[i]();
    }
  }

  refresh(callback: UnitRequestCallback): Cancellable {
    this.server.emitListPosts(this.filter, 1);
    this.info = new CollectionListInfo(CollectionListState.FETCHING_FIRST_PAGE, this.info.hasMorePages);
    this.notifyListInfo();
    const failure = this.server.consumeNextListFailure();
    return this.server.enqueue(() => {
      if (this.closed) {
        return;
      }
      if (failure !== null) {
        this.info = new CollectionListInfo(CollectionListState.ERROR, this.info.hasMorePages);
        this.notifyListInfo();
        callback(this.server.failAsBoolResult(failure));
        return;
      }
      const matching = this.server.queryPosts(this.filter);
      const size = Math.min(this.perPage, this.server.getPageSize());
      const slice = matching.slice(0, size);
      const pageItems: PostCollectionItem[] = [];
      for (let i = 0; i < slice.length; i++) {
        pageItems.push(new PostCollectionItem(slice[i].id, new PostItemState(PostItemStateKind.FRESH, this.server.toEntity(slice[i]))));
      }
      const hasMore = this.server.getReportTotalUnknown() ? pageItems.length === size : size < matching.length;
      this.items = pageItems;
      this.currentPage = 1;
      this.info = new CollectionListInfo(CollectionListState.IDLE, hasMore);
      this.notifyData();
      this.notifyListInfo();
      callback(new WpRequestResult<boolean>(true, true));
    });
  }

  loadNextPage(callback: UnitRequestCallback): Cancellable {
    const nextPage = this.currentPage + 1;
    this.server.emitListPosts(this.filter, nextPage);
    this.info = new CollectionListInfo(CollectionListState.FETCHING_NEXT_PAGE, this.info.hasMorePages);
    this.notifyListInfo();
    const failure = this.server.consumeNextListFailure();
    return this.server.enqueue(() => {
      if (this.closed) {
        return;
      }
      if (failure !== null) {
        this.info = new CollectionListInfo(CollectionListState.ERROR, this.info.hasMorePages);
        this.notifyListInfo();
        callback(this.server.failAsBoolResult(failure));
        return;
      }
      const matching = this.server.queryPosts(this.filter);
      const size = Math.min(this.perPage, this.server.getPageSize());
      const from = (nextPage - 1) * size;
      if (from >= matching.length) {
        this.info = new CollectionListInfo(CollectionListState.IDLE, false);
        this.notifyListInfo();
        callback(new WpRequestResult<boolean>(false, null, 'invalid page', null, new WpErrorCode(WpErrorCode.PostInvalidPageNumber)));
        return;
      }
      const existingIds: number[] = this.items.map((item: PostCollectionItem) => item.id);
      const slice = matching.slice(from, from + size);
      const pageItems: PostCollectionItem[] = [];
      for (let i = 0; i < slice.length; i++) {
        if (!existingIds.includes(slice[i].id)) {
          pageItems.push(new PostCollectionItem(slice[i].id, new PostItemState(PostItemStateKind.FRESH, this.server.toEntity(slice[i]))));
        }
      }
      const hasMore = this.server.getReportTotalUnknown() ? pageItems.length === size : from + size < matching.length;
      this.items = this.items.concat(pageItems);
      this.currentPage = nextPage;
      this.info = new CollectionListInfo(CollectionListState.IDLE, hasMore);
      this.notifyData();
      this.notifyListInfo();
      callback(new WpRequestResult<boolean>(true, true));
    });
  }

  loadItems(): PostCollectionItem[] {
    return this.items;
  }

  listInfo(): CollectionListInfo | null {
    return this.info;
  }

  addDataObserver(observer: ObserverCallback): void {
    this.dataObservers.push(observer);
  }

  addListInfoObserver(observer: ObserverCallback): void {
    this.listInfoObservers.push(observer);
  }

  close(): void {
    this.closed = true;
    this.dataObservers = [];
    this.listInfoObservers = [];
  }
}

class FixturePostsEndpoint implements WpPostsEndpoint {
  private server: FixtureServer;

  constructor(server: FixtureServer) {
    this.server = server;
  }

  getObservablePostMetadataCollectionWithEditContext(_endpointType: PostEndpointType, filter: PostListFilter, perPage: number): ObservablePostCollection {
    return new FixturePostCollection(this.server, filter, perPage);
  }

  retrieveWithEditContext(_endpointType: PostEndpointType, postId: number, callback: RetrievePostCallback): Cancellable {
    return this.server.retrievePost(postId, callback);
  }

  trashPost(_endpointType: PostEndpointType, postId: number, callback: UnitRequestCallback): Cancellable {
    return this.server.trashPost(postId, callback);
  }

  deletePostPermanently(_endpointType: PostEndpointType, postId: number, callback: UnitRequestCallback): Cancellable {
    return this.server.deletePost(postId, callback);
  }

  updatePost(_endpointType: PostEndpointType, postId: number, status: RsPostStatus, callback: UnitRequestCallback): Cancellable {
    return this.server.updatePost(postId, status, callback);
  }

  listPublishedAuthorIds(postType: string, callback: AuthorIdsCallback): Cancellable {
    return this.server.listPublishedAuthorIds(postType, callback);
  }
}

class FixtureMediaEndpoint implements WpMediaEndpoint {
  private server: FixtureServer;

  constructor(server: FixtureServer) {
    this.server = server;
  }

  listWithEditContext(includeIds: number[], perPage: number, callback: MediaListCallback): Cancellable {
    return this.server.listMedia(includeIds, perPage, callback);
  }
}

class FixtureUsersEndpoint implements WpUsersEndpoint {
  private server: FixtureServer;

  constructor(server: FixtureServer) {
    this.server = server;
  }

  listWithViewContext(includeIds: number[], perPage: number, callback: UsersListCallback): Cancellable {
    return this.server.listUsers(includeIds, perPage, callback);
  }
}

class FixtureCommentsEndpoint implements WpCommentsEndpoint {
  private server: FixtureServer;

  constructor(server: FixtureServer) {
    this.server = server;
  }

  filterListWithViewContext(postIds: number[], perPage: number, callback: CommentsBatchCallback): Cancellable {
    return this.server.filterComments(postIds, perPage, callback);
  }
}

class FixtureService implements WpService {
  private postsEp: WpPostsEndpoint;
  private mediaEp: WpMediaEndpoint;
  private usersEp: WpUsersEndpoint;
  private commentsEp: WpCommentsEndpoint;

  constructor(server: FixtureServer) {
    this.postsEp = new FixturePostsEndpoint(server);
    this.mediaEp = new FixtureMediaEndpoint(server);
    this.usersEp = new FixtureUsersEndpoint(server);
    this.commentsEp = new FixtureCommentsEndpoint(server);
  }

  posts(): WpPostsEndpoint {
    return this.postsEp;
  }

  media(): WpMediaEndpoint {
    return this.mediaEp;
  }

  users(): WpUsersEndpoint {
    return this.usersEp;
  }

  comments(): WpCommentsEndpoint {
    return this.commentsEp;
  }
}

export class FixtureServer implements WpServiceProvider, PostStore, PostSqlUtils, AccountStore, AppPrefsWrapper,
  WpComWpRsFeatureConfig, BlazeFeatureUtils, DisplayMetricsProvider, Dispatcher, StatsDataSource,
  NetworkUtilsWrapper, MainScheduler {

  private log: EffectLog;
  private pageSize: number;
  private deferResponses: boolean;
  private reportTotalUnknown: boolean;
  private commentBatchLimit: number;
  private failingPostIds: number[];
  private failingMediaIds: number[];
  private failingCommentCountPostIds: number[];
  private posts: ServerPost[] = [];
  private mediaItems: Map<number, MediaItem> = new Map<number, MediaItem>();
  private users: Map<number, UserItem> = new Map<number, UserItem>();
  private publishedAuthorIds: number[] | null = null;
  private comments: ServerComment[] = [];
  private viewCounts: Map<number, number> = new Map<number, number>();
  private networkAvailable: boolean;
  private nextListFailure: ListFailure | null = null;
  private enabledFlags: string[];
  private accountModel: AccountModel | null = null;
  private authorSelection: AuthorFilterSelection = AuthorFilterSelection.EVERYONE;
  private condensed: boolean = false;
  private fluxcPosts: PostModel[] = [];
  private nextLocalPostId: number = 1;
  private subscribers: PostChangeSubscriber[] = [];
  private pending: PendingRequest[] = [];
  private now: number;
  private timers: Timer[] = [];
  private service: FixtureService;

  constructor(given: Record<string, Object>, log: EffectLog) {
    this.log = log;
    const config = given['server'] !== undefined ? given['server'] as Record<string, Object> : {} as Record<string, Object>;
    this.pageSize = numVal(config, 'pageSize', 20);
    this.deferResponses = boolVal(config, 'deferResponses', false);
    this.reportTotalUnknown = boolVal(config, 'reportTotalUnknown', false);
    this.commentBatchLimit = numVal(config, 'commentBatchLimit', 100);
    this.failingPostIds = toNumArray(config['failingPostIds']);
    this.failingMediaIds = toNumArray(config['failingMediaIds']);
    this.failingCommentCountPostIds = toNumArray(config['failingCommentCountPostIds']);
    this.now = numVal(given, 'nowMs', 1764000000000);
    this.networkAvailable = given['network'] !== false;
    this.enabledFlags = toStrArray(given['featureFlags']);

    if (Array.isArray(config['posts'])) {
      const rawPosts = config['posts'] as Object[];
      for (let i = 0; i < rawPosts.length; i++) {
        this.posts.push(new ServerPost(rawPosts[i] as Record<string, Object>, this.now - 3600000));
      }
    }
    if (Array.isArray(config['media'])) {
      const rawMedia = config['media'] as Object[];
      for (let i = 0; i < rawMedia.length; i++) {
        const m = rawMedia[i] as Record<string, Object>;
        const sizes: MediaSizeItem[] = [];
        if (Array.isArray(m['sizes'])) {
          const rawSizes = m['sizes'] as Object[];
          for (let j = 0; j < rawSizes.length; j++) {
            const s = rawSizes[j] as Record<string, Object>;
            sizes.push(new MediaSizeItem(numVal(s, 'width'), numVal(s, 'height'), strVal(s, 'url')));
          }
        }
        const item = new MediaItem(numVal(m, 'id'), strVal(m, 'sourceUrl'), numVal(m, 'width', 1200), numVal(m, 'height', 800), sizes);
        this.mediaItems.set(item.id, item);
      }
    }
    if (Array.isArray(config['users'])) {
      const rawUsers = config['users'] as Object[];
      for (let i = 0; i < rawUsers.length; i++) {
        const u = rawUsers[i] as Record<string, Object>;
        const user = new UserItem(numVal(u, 'id'), strVal(u, 'name'));
        this.users.set(user.id, user);
      }
    }
    if (Array.isArray(config['publishedAuthorIds'])) {
      this.publishedAuthorIds = toNumArray(config['publishedAuthorIds']);
    }
    if (Array.isArray(config['comments'])) {
      const rawComments = config['comments'] as Object[];
      for (let i = 0; i < rawComments.length; i++) {
        this.comments.push(new ServerComment(rawComments[i] as Record<string, Object>));
      }
    }
    if (config['viewCounts'] !== undefined && config['viewCounts'] !== null) {
      const vc = config['viewCounts'] as Record<string, Object>;
      const keys = Object.keys(vc);
      for (let i = 0; i < keys.length; i++) {
        const k = keys[i];
        const val = vc[k];
        if (typeof val === 'number') {
          this.viewCounts.set(Number(k), val);
        }
      }
    }
    if (given['account'] !== undefined && given['account'] !== null) {
      const acc = given['account'] as Record<string, Object>;
      const avatar = typeof acc['avatarUrl'] === 'string' && (acc['avatarUrl'] as string).length > 0 ? acc['avatarUrl'] as string : null;
      const token = typeof acc['accessToken'] === 'string' && (acc['accessToken'] as string).length > 0 ? acc['accessToken'] as string : null;
      this.accountModel = new AccountModel(numVal(acc, 'userId', 0), avatar, token);
    }
    if (given['preferences'] !== undefined && given['preferences'] !== null) {
      const prefs = given['preferences'] as Record<string, Object>;
      const sel = strVal(prefs, 'postListAuthorSelection', 'EVERYONE');
      this.authorSelection = sel === 'ME' ? AuthorFilterSelection.ME : AuthorFilterSelection.EVERYONE;
      this.condensed = boolVal(prefs, 'isContentListCondensed', false);
    }
    this.service = new FixtureService(this);
  }

  getPageSize(): number {
    return this.pageSize;
  }

  getReportTotalUnknown(): boolean {
    return this.reportTotalUnknown;
  }

  getAccount(): AccountModel | null {
    return this.accountModel;
  }

  getPostListAuthorSelection(): AuthorFilterSelection {
    return this.authorSelection;
  }

  setPostListAuthorSelection(selection: AuthorFilterSelection): void {
    this.authorSelection = selection;
  }

  getIsContentListCondensed(): boolean {
    return this.condensed;
  }

  setIsContentListCondensed(condensed: boolean): void {
    this.condensed = condensed;
  }

  isEnabled(): boolean {
    return this.enabledFlags.includes('android_wp_rs_wpcom');
  }

  isSiteBlazeEligible(site: SiteModel): boolean {
    return site.isWpCom;
  }

  getDensity(): number {
    return 2.0;
  }

  getWidthPixels(): number {
    return 1080;
  }

  dpToPx(dp: number): number {
    return Math.floor(dp * 2.0);
  }

  register(subscriber: PostChangeSubscriber): void {
    if (!this.subscribers.includes(subscriber)) {
      this.subscribers.push(subscriber);
    }
  }

  unregister(subscriber: PostChangeSubscriber): void {
    this.subscribers = this.subscribers.filter((s: PostChangeSubscriber) => s !== subscriber);
  }

  emitOnPostChanged(event: OnPostChanged): void {
    const list = this.subscribers.slice();
    for (let i = 0; i < list.length; i++) {
      list[i].onPostChanged(event);
    }
  }

  emitOnPostUploaded(event: OnPostUploaded): void {
    const list = this.subscribers.slice();
    for (let i = 0; i < list.length; i++) {
      list[i].onPostUploaded(event);
    }
  }

  enqueue(deliver: DelayedTask): Cancellable {
    const req = new PendingRequest(deliver);
    if (this.deferResponses) {
      this.pending.push(req);
    } else {
      deliver();
    }
    return req;
  }

  respond(index: number): void {
    this.pending = this.pending.filter((r: PendingRequest) => !r.cancelled);
    if (index < 0 || index >= this.pending.length) {
      throw new Error(`no pending request #${index}`);
    }
    const req = this.pending.splice(index, 1)[0];
    req.deliver();
  }

  respondAll(): void {
    while (true) {
      this.pending = this.pending.filter((r: PendingRequest) => !r.cancelled);
      if (this.pending.length === 0) {
        return;
      }
      const req = this.pending.shift() as PendingRequest;
      req.deliver();
    }
  }

  failNextList(message: string | null, reasonName: string | null, errorCodeName: string | null): void {
    const reason = reasonName !== null && reasonName.length > 0 ? reasonName as RequestExecutionErrorReason : null;
    const code = errorCodeName !== null && errorCodeName.length > 0 ? new WpErrorCode(errorCodeName) : null;
    this.nextListFailure = new ListFailure(message, reason, code);
  }

  consumeNextListFailure(): ListFailure | null {
    const f = this.nextListFailure;
    this.nextListFailure = null;
    return f;
  }

  failAsBoolResult(failure: ListFailure): WpRequestResult<boolean> {
    if (failure.reason !== null) {
      return new WpRequestResult<boolean>(false, null, failure.message, failure.reason, null, null);
    }
    if (failure.errorCode !== null) {
      return new WpRequestResult<boolean>(false, null, failure.message ?? 'error', null, failure.errorCode, null);
    }
    return new WpRequestResult<boolean>(false, null, failure.message ?? 'request_failed_message', null, null, null);
  }

  insertPost(json: Record<string, Object>): void {
    this.posts.unshift(new ServerPost(json, this.now - 3600000));
  }

  setNetwork(available: boolean): void {
    this.networkAvailable = available;
  }

  isNetworkAvailable(): boolean {
    return this.networkAvailable;
  }

  currentTimeMillis(): number {
    return this.now;
  }

  postDelayed(delayMs: number, task: DelayedTask): Cancellable {
    const timer = new Timer(this.now + delayMs, task);
    this.timers.push(timer);
    return timer;
  }

  advance(ms: number): void {
    const target = this.now + ms;
    while (true) {
      let next: Timer | null = null;
      for (let i = 0; i < this.timers.length; i++) {
        const t = this.timers[i];
        if (!t.cancelled && t.at <= target && (next === null || t.at < next.at)) {
          next = t;
        }
      }
      if (next === null) {
        break;
      }
      const chosen = next;
      this.timers = this.timers.filter((t: Timer) => t !== chosen);
      this.now = chosen.at;
      chosen.task();
    }
    this.now = target;
    this.timers = this.timers.filter((t: Timer) => !t.cancelled);
  }

  emitListPosts(filter: PostListFilter, page: number): void {
    const row: Record<string, Object | null> = {};
    row['name'] = 'listPosts';
    row['status'] = filter.status.map((s: RsPostStatus) => s.value);
    row['order'] = filter.order as string;
    row['search'] = filter.search;
    row['authorIds'] = filter.author;
    row['page'] = page;
    this.log.emit(row);
  }

  queryPosts(filter: PostListFilter): ServerPost[] {
    const statusValues = filter.status.map((s: RsPostStatus) => s.value);
    const search = filter.search !== null ? filter.search.trim().toLowerCase() : '';
    const filtered = this.posts.filter((post: ServerPost) => {
      const statusOk = statusValues.length === 0 || statusValues.includes('any') || statusValues.includes(post.status);
      const authorOk = filter.author.length === 0 || filter.author.includes(post.authorId);
      const searchOk = search.length === 0 || post.title.toLowerCase().includes(search) || post.excerpt.toLowerCase().includes(search);
      return statusOk && authorOk && searchOk;
    });
    filtered.sort((a: ServerPost, b: ServerPost) => {
      if (filter.order === WpApiParamOrder.ASC) {
        if (a.dateGmtMs !== b.dateGmtMs) {
          return a.dateGmtMs - b.dateGmtMs;
        }
        return a.id - b.id;
      }
      if (a.dateGmtMs !== b.dateGmtMs) {
        return b.dateGmtMs - a.dateGmtMs;
      }
      return b.id - a.id;
    });
    return filtered;
  }

  toEntity(post: ServerPost): AnyPostWithEditContext {
    return new AnyPostWithEditContext(
      post.id,
      post.title,
      post.title,
      post.excerpt,
      post.excerpt,
      post.dateGmtMs,
      post.modifiedGmt,
      post.link,
      post.authorId === 0 ? null : post.authorId,
      post.featuredMediaId === 0 ? null : post.featuredMediaId,
      post.hasPassword ? 'secret' : null,
      post.commentsOpen ? PostCommentStatus.OPEN : PostCommentStatus.CLOSED,
      rsStatusFromString(post.status),
      post.sticky,
      null
    );
  }

  retrievePost(postId: number, callback: RetrievePostCallback): Cancellable {
    const row: Record<string, Object | null> = {};
    row['name'] = 'retrievePost';
    row['postId'] = postId;
    this.log.emit(row);
    return this.enqueue(() => {
      const post = this.posts.find((p: ServerPost) => p.id === postId);
      if (post === undefined || this.failingPostIds.includes(postId)) {
        callback(new WpRequestResult<AnyPostWithEditContext>(false, null, 'post_not_found'));
      } else {
        callback(new WpRequestResult<AnyPostWithEditContext>(true, this.toEntity(post)));
      }
    });
  }

  trashPost(postId: number, callback: UnitRequestCallback): Cancellable {
    const row: Record<string, Object | null> = {};
    row['name'] = 'trashPost';
    row['postId'] = postId;
    this.log.emit(row);
    return this.enqueue(() => {
      const post = this.posts.find((p: ServerPost) => p.id === postId);
      if (post === undefined || this.failingPostIds.includes(postId)) {
        callback(new WpRequestResult<boolean>(false, null, 'rest_cannot_delete'));
      } else {
        post.status = 'trash';
        callback(new WpRequestResult<boolean>(true, true));
      }
    });
  }

  deletePost(postId: number, callback: UnitRequestCallback): Cancellable {
    const row: Record<string, Object | null> = {};
    row['name'] = 'deletePost';
    row['postId'] = postId;
    this.log.emit(row);
    return this.enqueue(() => {
      const exists = this.posts.some((p: ServerPost) => p.id === postId);
      if (!exists || this.failingPostIds.includes(postId)) {
        callback(new WpRequestResult<boolean>(false, null, 'rest_cannot_delete'));
      } else {
        this.posts = this.posts.filter((p: ServerPost) => p.id !== postId);
        callback(new WpRequestResult<boolean>(true, true));
      }
    });
  }

  updatePost(postId: number, status: RsPostStatus, callback: UnitRequestCallback): Cancellable {
    const row: Record<string, Object | null> = {};
    row['name'] = 'updatePost';
    row['postId'] = postId;
    row['status'] = status.value;
    this.log.emit(row);
    return this.enqueue(() => {
      const post = this.posts.find((p: ServerPost) => p.id === postId);
      if (post === undefined || this.failingPostIds.includes(postId)) {
        callback(new WpRequestResult<boolean>(false, null, 'rest_cannot_edit'));
      } else {
        post.status = status.value;
        callback(new WpRequestResult<boolean>(true, true));
      }
    });
  }

  listPublishedAuthorIds(postType: string, callback: AuthorIdsCallback): Cancellable {
    const row: Record<string, Object | null> = {};
    row['name'] = 'fetchPublishedAuthors';
    row['postType'] = postType;
    this.log.emit(row);
    return this.enqueue(() => {
      if (this.publishedAuthorIds !== null) {
        callback(new WpRequestResult<number[]>(true, this.publishedAuthorIds.slice()));
        return;
      }
      const ids: number[] = [];
      for (let i = 0; i < this.posts.length; i++) {
        const p = this.posts[i];
        if (p.status === 'publish' && p.authorId !== 0 && !ids.includes(p.authorId)) {
          ids.push(p.authorId);
        }
      }
      callback(new WpRequestResult<number[]>(true, ids));
    });
  }

  listMedia(includeIds: number[], _perPage: number, callback: MediaListCallback): Cancellable {
    const row: Record<string, Object | null> = {};
    row['name'] = 'fetchMedia';
    row['mediaIds'] = includeIds.slice();
    this.log.emit(row);
    return this.enqueue(() => {
      const allFail = includeIds.length > 0 && includeIds.every((id: number) => this.failingMediaIds.includes(id));
      if (allFail) {
        callback(new WpRequestResult<MediaItem[]>(false, null, 'media_error'));
        return;
      }
      const items: MediaItem[] = [];
      for (let i = 0; i < includeIds.length; i++) {
        const id = includeIds[i];
        if (!this.failingMediaIds.includes(id)) {
          const item = this.mediaItems.get(id);
          if (item !== undefined) {
            items.push(item);
          }
        }
      }
      callback(new WpRequestResult<MediaItem[]>(true, items));
    });
  }

  listUsers(includeIds: number[], _perPage: number, callback: UsersListCallback): Cancellable {
    const row: Record<string, Object | null> = {};
    row['name'] = 'fetchUsers';
    row['userIds'] = includeIds.slice();
    this.log.emit(row);
    return this.enqueue(() => {
      const items: UserItem[] = [];
      for (let i = 0; i < includeIds.length; i++) {
        const user = this.users.get(includeIds[i]);
        if (user !== undefined) {
          items.push(user);
        }
      }
      callback(new WpRequestResult<UserItem[]>(true, items));
    });
  }

  filterComments(postIds: number[], perPage: number, callback: CommentsBatchCallback): Cancellable {
    const row: Record<string, Object | null> = {};
    if (postIds.length === 1 && perPage === 1) {
      row['name'] = 'fetchPostCommentCount';
      row['postId'] = postIds[0];
    } else {
      row['name'] = 'fetchCommentCounts';
      row['postIds'] = postIds.slice();
    }
    this.log.emit(row);
    return this.enqueue(() => {
      if (postIds.some((id: number) => this.failingCommentCountPostIds.includes(id))) {
        callback(new WpRequestResult<CommentsBatchResponse>(false, null, 'comments_error'));
        return;
      }
      const matching = this.comments.filter((c: ServerComment) => c.status === 'approved' && postIds.includes(c.postId));
      const limit = Math.min(perPage, this.commentBatchLimit);
      const stubs: CommentStub[] = [];
      for (let i = 0; i < matching.length && i < limit; i++) {
        stubs.push(new CommentStub(matching[i].id, matching[i].postId));
      }
      callback(new WpRequestResult<CommentsBatchResponse>(true, new CommentsBatchResponse(stubs, matching.length)));
    });
  }

  getService(_site: SiteModel): WpService {
    return this.service;
  }

  fetchPostViews(siteId: number, postId: number, callback: PostViewsCallback): Cancellable {
    const row: Record<string, Object | null> = {};
    row['name'] = 'fetchPostViews';
    row['siteId'] = siteId;
    row['postId'] = postId;
    this.log.emit(row);
    return this.enqueue(() => {
      const count = this.viewCounts.get(postId);
      if (count !== undefined) {
        callback(new PostViewsDataResult(true, count, null));
      } else {
        callback(new PostViewsDataResult(false, null, 'not_available'));
      }
    });
  }

  getPostByRemotePostId(remotePostId: number, site: SiteModel): PostModel | null {
    const found = this.fluxcPosts.find((p: PostModel) => p.remotePostId === remotePostId && p.localSiteId === site.id);
    return found !== undefined ? found : null;
  }

  getPostByLocalPostId(localPostId: number): PostModel | null {
    const found = this.fluxcPosts.find((p: PostModel) => p.localPostId === localPostId);
    return found !== undefined ? found : null;
  }

  instantiatePostModel(
    site: SiteModel,
    isPage: boolean,
    title: string,
    content: string,
    status: string,
    categoryIds: number[],
    postFormat: string,
    isLocalDraft: boolean
  ): PostModel {
    const model = new PostModel();
    model.localPostId = this.nextLocalPostId++;
    model.localSiteId = site.id;
    model.remotePostId = 0;
    model.title = title;
    model.content = content;
    model.status = status;
    model.isPage = isPage;
    model.isLocallyChanged = isLocalDraft;
    model.categoryIdList = categoryIds;
    model.postFormat = postFormat;
    return model;
  }

  insertOrUpdatePost(post: PostModel, overwriteLocalChanges: boolean): void {
    let idx = -1;
    for (let i = 0; i < this.fluxcPosts.length; i++) {
      const candidate = this.fluxcPosts[i];
      if ((post.localPostId !== 0 && candidate.localPostId === post.localPostId) ||
        (post.remotePostId !== 0 && candidate.remotePostId === post.remotePostId && candidate.localSiteId === post.localSiteId)) {
        idx = i;
        break;
      }
    }
    if (idx >= 0) {
      const existing = this.fluxcPosts[idx];
      if (!existing.isLocallyChanged || overwriteLocalChanges) {
        if (post.localPostId === 0) {
          post.localPostId = existing.localPostId;
        }
        this.fluxcPosts[idx] = post;
      }
    } else {
      if (post.localPostId === 0) {
        post.localPostId = this.nextLocalPostId++;
      }
      this.fluxcPosts.push(post);
    }
  }

  fetchPosts(
    site: SiteModel,
    statuses: FluxCPostStatus[],
    offset: number,
    num: number,
    callback: LegacyPostsCallback
  ): Cancellable {
    const row: Record<string, Object | null> = {};
    row['name'] = 'fluxcFetchPosts';
    row['statuses'] = statuses.map((s: FluxCPostStatus) => s as string);
    row['offset'] = offset;
    this.log.emit(row);
    return this.enqueue(() => {
      const statusSet = statuses.map((s: FluxCPostStatus) => s as string);
      const matching = this.posts.filter((p: ServerPost) => statusSet.includes(p.status));
      matching.sort((a: ServerPost, b: ServerPost) => a.dateGmtMs !== b.dateGmtMs ? b.dateGmtMs - a.dateGmtMs : b.id - a.id);
      const slice = matching.slice(offset, offset + Math.min(num, this.pageSize));
      const models: PostModel[] = [];
      for (let i = 0; i < slice.length; i++) {
        const p = slice[i];
        const m = new PostModel();
        m.localSiteId = site.id;
        m.remotePostId = p.id;
        m.title = p.title;
        m.content = p.excerpt;
        m.status = p.status;
        m.remoteLastModified = p.modifiedGmt;
        models.push(m);
      }
      callback(new FluxCResult<LegacyPostsPage>(new LegacyPostsPage(models, offset + models.length < matching.length), null));
    });
  }
}
