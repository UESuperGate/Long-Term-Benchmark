/*
 * Fixture-backed leaves standing in for the WordPress REST API (FluxC and wordpress-rs),
 * TaxonomySqlUtils DB persistence, Dispatcher event bus, network state, analytics, and MainScheduler.
 */
import {
  AnalyticsTrackerWrapper, AnyTerm, Cancellable, DelayedTask, Dispatcher, FetchTermsResponsePayload,
  MainScheduler, NetworkUtilsWrapper, OnTaxonomyChanged, OnTermUploaded, PostSyncObserver, PostUpdateCallback,
  RemoteTermPayload, SiteModel, SnackbarRouter, TaxonomyActionHandler, TaxonomySqlUtils, TaxonomySubscriber,
  TermContext, TermCreateCallback, TermDeleteCallback, TermDeleteResponse, TermEndpointType, TermListParams,
  TermModel, TermsListCallback, TermsListResponse, ToastRouter, WpApiClientProvider, WpPostsEndpoint,
  WpRequestResult, WpTermsEndpoint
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

class ServerTerm {
  id: number;
  name: string;
  slug: string;
  parent: number;
  count: number;

  constructor(id: number, name: string, slug: string, parent: number, count: number) {
    this.id = id;
    this.name = name;
    this.slug = slug;
    this.parent = parent;
    this.count = count;
  }
}

class SiteTermBucket {
  categories: ServerTerm[];
  tags: ServerTerm[];

  constructor(categories: ServerTerm[] = [], tags: ServerTerm[] = []) {
    this.categories = categories;
    this.tags = tags;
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

export class FixtureServer implements
  WpApiClientProvider,
  WpTermsEndpoint,
  WpPostsEndpoint,
  TaxonomySqlUtils,
  Dispatcher,
  NetworkUtilsWrapper,
  MainScheduler,
  AnalyticsTrackerWrapper,
  SnackbarRouter,
  ToastRouter,
  PostSyncObserver {

  private log: EffectLog;
  private pageSize: number = 20;
  private deferResponses: boolean = false;
  private requireEditCap: boolean = true;
  private networkAvailable: boolean = true;
  private now: number = 1764000000000;

  private failingFetchPages: number[] = [];
  private fetchErrorStatusCode: number | null = null;
  private failingCreateTerm: boolean = false;
  private createErrorStatusCode: number | null = null;
  private failingDeleteTermIds: number[] = [];
  private forbiddenDeleteTermIds: number[] = [];
  private deleteReturnsFalseTermIds: number[] = [];
  private failingPostSync: boolean = false;

  private defaultSiteId: number = 1;
  private buckets: Map<number, SiteTermBucket> = new Map<number, SiteTermBucket>();
  private dbTerms: TermModel[] = [];
  private nextAutoId: number = 1;

  private subscribers: TaxonomySubscriber[] = [];
  private handlers: TaxonomyActionHandler[] = [];
  private pending: PendingRequest[] = [];
  private timers: Timer[] = [];

  constructor(given: Record<string, Object>, log: EffectLog) {
    this.log = log;
    this.networkAvailable = boolVal(given, 'network', true);
    this.now = numVal(given, 'nowMs', 1764000000000);
    const siteObj = given['site'] as Record<string, Object> | undefined;
    if (siteObj !== undefined && siteObj !== null) {
      this.defaultSiteId = numVal(siteObj, 'id', 1);
    }

    const config = (given['server'] as Record<string, Object> | undefined) ?? {};
    const rawPageSize = numVal(config, 'pageSize', 20);
    this.pageSize = rawPageSize >= 1 ? rawPageSize : 1;
    this.deferResponses = boolVal(config, 'deferResponses', false);
    this.requireEditCap = boolVal(config, 'requireEditCapabilityForEditContext', true);

    this.failingFetchPages = toNumArray(config['failingFetchPages']);
    if (typeof config['fetchErrorStatusCode'] === 'number') {
      this.fetchErrorStatusCode = config['fetchErrorStatusCode'] as number;
    }
    this.failingCreateTerm = boolVal(config, 'failingCreateTerm', false);
    if (typeof config['createErrorStatusCode'] === 'number') {
      this.createErrorStatusCode = config['createErrorStatusCode'] as number;
    }
    this.failingDeleteTermIds = toNumArray(config['failingDeleteTermIds']);
    this.forbiddenDeleteTermIds = toNumArray(config['forbiddenDeleteTermIds']);
    this.deleteReturnsFalseTermIds = toNumArray(config['deleteReturnsFalseTermIds']);
    this.failingPostSync = boolVal(config, 'failingPostSync', false);

    this.buckets.set(
      this.defaultSiteId,
      new SiteTermBucket(
        this.parseServerTerms(config['categories']),
        this.parseServerTerms(config['tags']),
      ),
    );

    const siteMap = config['siteTermsBySiteId'] as Record<string, Object> | undefined;
    if (siteMap !== undefined && siteMap !== null) {
      const keys = Object.keys(siteMap);
      for (let i = 0; i < keys.length; i++) {
        const key = keys[i];
        const sid = Number.parseInt(key, 10);
        if (Number.isNaN(sid)) {
          continue;
        }
        const entry = siteMap[key] as Record<string, Object>;
        this.buckets.set(
          sid,
          new SiteTermBucket(
            this.parseServerTerms(entry['categories']),
            this.parseServerTerms(entry['tags']),
          ),
        );
      }
    }

    const rawLocalTerms = given['localTerms'];
    if (Array.isArray(rawLocalTerms)) {
      const arr = rawLocalTerms as Object[];
      for (let i = 0; i < arr.length; i++) {
        const t = arr[i] as Record<string, Object>;
        const lid = numVal(t, 'id', this.nextAutoId);
        if (lid >= this.nextAutoId) {
          this.nextAutoId = lid + 1;
        }
        this.dbTerms.push(
          new TermModel(
            lid,
            numVal(t, 'localSiteId', this.defaultSiteId),
            numVal(t, 'remoteTermId', 0),
            strVal(t, 'taxonomy', 'category'),
            strVal(t, 'name', ''),
            strVal(t, 'slug', ''),
            strVal(t, 'description', ''),
            numVal(t, 'parentRemoteId', 0),
            boolVal(t, 'isHierarchical', false),
            numVal(t, 'postCount', 0),
          ),
        );
      }
    }
  }

  private parseServerTerms(raw: Object | undefined): ServerTerm[] {
    if (!Array.isArray(raw)) {
      return [];
    }
    const arr = raw as Object[];
    const out: ServerTerm[] = [];
    for (let i = 0; i < arr.length; i++) {
      const o = arr[i] as Record<string, Object>;
      const id = numVal(o, 'id');
      const name = strVal(o, 'name', `Term ${id}`);
      const slug = strVal(o, 'slug', name.toLowerCase().split(' ').join('-'));
      out.push(new ServerTerm(id, name, slug, numVal(o, 'parent', 0), numVal(o, 'count', 1)));
    }
    return out;
  }

  private bucketFor(site: SiteModel, endpointType: TermEndpointType): ServerTerm[] {
    let bucket = this.buckets.get(site.id);
    if (bucket === undefined) {
      bucket = new SiteTermBucket();
      this.buckets.set(site.id, bucket);
    }
    return endpointType === TermEndpointType.CATEGORIES ? bucket.categories : bucket.tags;
  }

  private taxonomyName(endpointType: TermEndpointType): string {
    return endpointType === TermEndpointType.CATEGORIES ? 'category' : 'post_tag';
  }

  getWpApiClient(site: SiteModel): WpTermsEndpoint {
    return this;
  }

  listWithEditContext(
    site: SiteModel,
    endpointType: TermEndpointType,
    params: TermListParams,
    callback: TermsListCallback,
  ): Cancellable {
    const tax = this.taxonomyName(endpointType);
    const row: Record<string, Object | null> = {};
    row['name'] = 'fetchTerms';
    row['siteId'] = site.id;
    row['taxonomy'] = tax;
    row['context'] = 'edit';
    row['page'] = params.page;
    this.log.emit(row);
    return this.dispatch(() => {
      if (this.requireEditCap && !site.hasCapabilityManageCategories) {
        callback(
          WpRequestResult.wpError<TermsListResponse>(
            'rest_forbidden_context',
            'Sorry, you are not allowed to edit terms in this taxonomy.',
            403,
          ),
        );
      } else {
        callback(this.serveTermPage(site, endpointType, params));
      }
    });
  }

  listWithViewContext(
    site: SiteModel,
    endpointType: TermEndpointType,
    params: TermListParams,
    callback: TermsListCallback,
  ): Cancellable {
    const tax = this.taxonomyName(endpointType);
    const row: Record<string, Object | null> = {};
    row['name'] = 'fetchTerms';
    row['siteId'] = site.id;
    row['taxonomy'] = tax;
    row['context'] = 'view';
    row['page'] = params.page;
    this.log.emit(row);
    return this.dispatch(() => {
      callback(this.serveTermPage(site, endpointType, params));
    });
  }

  private serveTermPage(
    site: SiteModel,
    endpointType: TermEndpointType,
    params: TermListParams,
  ): WpRequestResult<TermsListResponse> {
    if (this.fetchErrorStatusCode !== null) {
      return WpRequestResult.wpError<TermsListResponse>('rest_forbidden', 'Unauthorized', this.fetchErrorStatusCode);
    }
    if (this.failingFetchPages.indexOf(params.page) >= 0) {
      return WpRequestResult.wpError<TermsListResponse>('request_failed', 'Failed to fetch terms', 500);
    }
    const tax = this.taxonomyName(endpointType);
    const search = params.search !== null ? params.search.trim().toLowerCase() : '';
    const source = this.bucketFor(site, endpointType);
    const filtered: ServerTerm[] = [];
    for (let i = 0; i < source.length; i++) {
      const item = source[i];
      if (search.length === 0 || item.name.toLowerCase().indexOf(search) >= 0 || item.slug.toLowerCase().indexOf(search) >= 0) {
        filtered.push(item);
      }
    }
    const start = Math.max(0, (params.page - 1) * this.pageSize);
    const end = Math.min(filtered.length, start + this.pageSize);
    const mapped: AnyTerm[] = [];
    for (let i = start; i < end; i++) {
      const t = filtered[i];
      mapped.push(
        new AnyTerm(
          t.id,
          t.count,
          '',
          `${site.url}/${tax}/${t.slug}/`,
          t.name,
          t.slug,
          tax,
          endpointType === TermEndpointType.CATEGORIES ? t.parent : null,
        ),
      );
    }
    const next = end < filtered.length
      ? new TermListParams(params.perPage, params.page + 1, params.search, params.context)
      : null;
    return WpRequestResult.success<TermsListResponse>(new TermsListResponse(mapped, next));
  }

  create(
    site: SiteModel,
    endpointType: TermEndpointType,
    name: string,
    parentId: number | null,
    callback: TermCreateCallback,
  ): Cancellable {
    const tax = this.taxonomyName(endpointType);
    const row: Record<string, Object | null> = {};
    row['name'] = 'createTerm';
    row['siteId'] = site.id;
    row['taxonomy'] = tax;
    row['termName'] = name;
    row['parentId'] = parentId !== null ? parentId : 0;
    this.log.emit(row);
    return this.dispatch(() => {
      if (this.createErrorStatusCode !== null) {
        callback(WpRequestResult.wpError<AnyTerm>('rest_cannot_create', 'Cannot create term', this.createErrorStatusCode));
        return;
      }
      if (this.failingCreateTerm) {
        callback(WpRequestResult.wpError<AnyTerm>('create_failed', 'Failed to create term', 500));
        return;
      }
      const list = this.bucketFor(site, endpointType);
      let maxId = 0;
      for (let i = 0; i < list.length; i++) {
        if (list[i].id > maxId) {
          maxId = list[i].id;
        }
      }
      const newId = maxId + 1;
      const trimmed = name.trim();
      const slug = trimmed.toLowerCase().split(' ').join('-');
      const created = new ServerTerm(newId, trimmed, slug, parentId !== null ? parentId : 0, 0);
      list.push(created);
      callback(
        WpRequestResult.success<AnyTerm>(
          new AnyTerm(
            created.id,
            0,
            '',
            `${site.url}/${tax}/${slug}/`,
            created.name,
            created.slug,
            tax,
            endpointType === TermEndpointType.CATEGORIES ? created.parent : null,
          ),
        ),
      );
    });
  }

  delete(
    site: SiteModel,
    endpointType: TermEndpointType,
    termId: number,
    callback: TermDeleteCallback,
  ): Cancellable {
    const tax = this.taxonomyName(endpointType);
    const row: Record<string, Object | null> = {};
    row['name'] = 'deleteTerm';
    row['siteId'] = site.id;
    row['taxonomy'] = tax;
    row['termId'] = termId;
    this.log.emit(row);
    return this.dispatch(() => {
      if (this.forbiddenDeleteTermIds.indexOf(termId) >= 0) {
        callback(WpRequestResult.wpError<TermDeleteResponse>('rest_cannot_delete', 'Forbidden', 403));
        return;
      }
      if (this.failingDeleteTermIds.indexOf(termId) >= 0) {
        callback(WpRequestResult.wpError<TermDeleteResponse>('delete_failed', 'Failed deleting term', 500));
        return;
      }
      const list = this.bucketFor(site, endpointType);
      let foundIdx = -1;
      for (let i = 0; i < list.length; i++) {
        if (list[i].id === termId) {
          foundIdx = i;
          break;
        }
      }
      if (foundIdx < 0) {
        callback(WpRequestResult.wpError<TermDeleteResponse>('rest_term_invalid', 'Term does not exist.', 404));
        return;
      }
      const found = list[foundIdx];
      const prev = new AnyTerm(
        found.id,
        found.count,
        '',
        '',
        found.name,
        found.slug,
        tax,
        endpointType === TermEndpointType.CATEGORIES ? found.parent : null,
      );
      if (this.deleteReturnsFalseTermIds.indexOf(termId) >= 0) {
        callback(WpRequestResult.success<TermDeleteResponse>(new TermDeleteResponse(false, prev)));
        return;
      }
      list.splice(foundIdx, 1);
      callback(WpRequestResult.success<TermDeleteResponse>(new TermDeleteResponse(true, prev)));
    });
  }

  updatePost(
    site: SiteModel,
    postId: number,
    categoryIds: number[],
    tagIds: number[],
    tagNames: string[],
    status: string,
    callback: PostUpdateCallback,
  ): Cancellable {
    const row: Record<string, Object | null> = {};
    row['name'] = 'publishPost';
    row['postId'] = postId;
    row['status'] = status;
    row['categoryIds'] = categoryIds.slice();
    row['tagNames'] = tagNames.slice();
    this.log.emit(row);
    return this.dispatch(() => {
      if (this.failingPostSync) {
        callback(WpRequestResult.wpError<number>('post_sync_failed', 'Failed syncing post', 500));
      } else {
        callback(WpRequestResult.success<number>(postId));
      }
    });
  }

  // --- TaxonomySqlUtils ------------------------------------------------------------------------------

  insertOrUpdateTerm(term: TermModel): number {
    let idx = -1;
    for (let i = 0; i < this.dbTerms.length; i++) {
      const existing = this.dbTerms[i];
      if ((term.id > 0 && existing.id === term.id) ||
        (existing.remoteTermId === term.remoteTermId &&
          existing.localSiteId === term.localSiteId &&
          existing.taxonomy === term.taxonomy)) {
        idx = i;
        break;
      }
    }
    if (idx >= 0) {
      const preservedId = this.dbTerms[idx].id;
      this.dbTerms[idx] = term.cloneWithId(preservedId);
      return 1;
    }
    let assignedId: number;
    if (term.id > 0) {
      if (term.id >= this.nextAutoId) {
        this.nextAutoId = term.id + 1;
      }
      assignedId = term.id;
    } else {
      assignedId = this.nextAutoId;
      this.nextAutoId += 1;
    }
    this.dbTerms.push(term.cloneWithId(assignedId));
    return 1;
  }

  clearTaxonomyForSite(site: SiteModel, taxonomyName: string): void {
    const kept: TermModel[] = [];
    for (let i = 0; i < this.dbTerms.length; i++) {
      const t = this.dbTerms[i];
      if (!(t.localSiteId === site.id && t.taxonomy === taxonomyName)) {
        kept.push(t);
      }
    }
    this.dbTerms = kept;
  }

  getTermsForSite(site: SiteModel, taxonomyName: string): TermModel[] {
    const result: TermModel[] = [];
    for (let i = 0; i < this.dbTerms.length; i++) {
      const t = this.dbTerms[i];
      if (t.localSiteId === site.id && t.taxonomy === taxonomyName) {
        result.push(t.cloneWithId(t.id));
      }
    }
    result.sort((a: TermModel, b: TermModel): number => a.id - b.id);
    return result;
  }

  getTermByRemoteId(site: SiteModel, remoteTermId: number, taxonomyName: string): TermModel | null {
    for (let i = 0; i < this.dbTerms.length; i++) {
      const t = this.dbTerms[i];
      if (t.localSiteId === site.id && t.remoteTermId === remoteTermId && t.taxonomy === taxonomyName) {
        return t.cloneWithId(t.id);
      }
    }
    return null;
  }

  removeTerm(term: TermModel): number {
    const before = this.dbTerms.length;
    const kept: TermModel[] = [];
    for (let i = 0; i < this.dbTerms.length; i++) {
      const existing = this.dbTerms[i];
      const matches = (term.id > 0 && existing.id === term.id) ||
        (existing.remoteTermId === term.remoteTermId &&
          existing.localSiteId === term.localSiteId &&
          existing.taxonomy === term.taxonomy);
      if (!matches) {
        kept.push(existing);
      }
    }
    this.dbTerms = kept;
    return before - this.dbTerms.length;
  }

  getAllTerms(): TermModel[] {
    const copy: TermModel[] = [];
    for (let i = 0; i < this.dbTerms.length; i++) {
      const t = this.dbTerms[i];
      copy.push(t.cloneWithId(t.id));
    }
    copy.sort((a: TermModel, b: TermModel): number => a.id - b.id);
    return copy;
  }

  // --- Dispatcher ------------------------------------------------------------------------------------

  register(subscriber: TaxonomySubscriber): void {
    if (this.subscribers.indexOf(subscriber) < 0) {
      this.subscribers.push(subscriber);
    }
  }

  unregister(subscriber: TaxonomySubscriber): void {
    const idx = this.subscribers.indexOf(subscriber);
    if (idx >= 0) {
      this.subscribers.splice(idx, 1);
    }
  }

  registerHandler(handler: TaxonomyActionHandler): void {
    if (this.handlers.indexOf(handler) < 0) {
      this.handlers.push(handler);
    }
  }

  dispatchFetchCategories(site: SiteModel): void {
    const list = this.handlers.slice();
    for (let i = 0; i < list.length; i++) {
      list[i].onFetchTerms(site, 'category');
    }
  }

  dispatchFetchTags(site: SiteModel): void {
    const list = this.handlers.slice();
    for (let i = 0; i < list.length; i++) {
      list[i].onFetchTerms(site, 'post_tag');
    }
  }

  dispatchFetchedTerms(payload: FetchTermsResponsePayload): void {
    const list = this.handlers.slice();
    for (let i = 0; i < list.length; i++) {
      list[i].onFetchedTerms(payload);
    }
  }

  dispatchPushTerm(site: SiteModel, term: TermModel): void {
    const list = this.handlers.slice();
    for (let i = 0; i < list.length; i++) {
      list[i].onPushTerm(site, term);
    }
  }

  dispatchPushedTerm(payload: RemoteTermPayload): void {
    const list = this.handlers.slice();
    for (let i = 0; i < list.length; i++) {
      list[i].onPushedTerm(payload);
    }
  }

  dispatchDeleteTerm(site: SiteModel, term: TermModel): void {
    const list = this.handlers.slice();
    for (let i = 0; i < list.length; i++) {
      list[i].onDeleteTerm(site, term);
    }
  }

  dispatchDeletedTerm(payload: RemoteTermPayload): void {
    const list = this.handlers.slice();
    for (let i = 0; i < list.length; i++) {
      list[i].onDeletedTerm(payload);
    }
  }

  emitTaxonomyChanged(event: OnTaxonomyChanged): void {
    const list = this.subscribers.slice();
    for (let i = 0; i < list.length; i++) {
      list[i].onTaxonomyChanged(event);
    }
  }

  emitTermUploaded(event: OnTermUploaded): void {
    const list = this.subscribers.slice();
    for (let i = 0; i < list.length; i++) {
      list[i].onTermUploaded(event);
    }
  }

  // --- Network, Clock & Effects ----------------------------------------------------------------------

  private dispatch(deliver: DelayedTask): Cancellable {
    const req = new PendingRequest(deliver);
    if (this.deferResponses) {
      this.pending.push(req);
    } else {
      deliver();
    }
    return req;
  }

  private prunePending(): void {
    this.pending = this.pending.filter((item: PendingRequest): boolean => !item.cancelled);
  }

  respond(index: number): void {
    this.prunePending();
    if (index < 0 || index >= this.pending.length) {
      throw new Error(`no pending request #${index}`);
    }
    const item = this.pending.splice(index, 1)[0];
    item.deliver();
  }

  respondAll(): void {
    while (true) {
      this.prunePending();
      if (this.pending.length === 0) {
        return;
      }
      const item = this.pending.shift()!;
      item.deliver();
    }
  }

  configure(patch: Record<string, Object>): void {
    if (patch['failingFetchPages'] !== undefined) {
      this.failingFetchPages = toNumArray(patch['failingFetchPages']);
    }
    if (patch['fetchErrorStatusCode'] !== undefined) {
      this.fetchErrorStatusCode = typeof patch['fetchErrorStatusCode'] === 'number'
        ? (patch['fetchErrorStatusCode'] as number)
        : null;
    }
    if (patch['failingCreateTerm'] !== undefined) {
      this.failingCreateTerm = boolVal(patch, 'failingCreateTerm', false);
    }
    if (patch['failingDeleteTermIds'] !== undefined) {
      this.failingDeleteTermIds = toNumArray(patch['failingDeleteTermIds']);
    }
    if (patch['forbiddenDeleteTermIds'] !== undefined) {
      this.forbiddenDeleteTermIds = toNumArray(patch['forbiddenDeleteTermIds']);
    }
    if (patch['deleteReturnsFalseTermIds'] !== undefined) {
      this.deleteReturnsFalseTermIds = toNumArray(patch['deleteReturnsFalseTermIds']);
    }
    if (patch['failingPostSync'] !== undefined) {
      this.failingPostSync = boolVal(patch, 'failingPostSync', false);
    }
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
      let bestIdx = -1;
      for (let i = 0; i < this.timers.length; i++) {
        const t = this.timers[i];
        if (!t.cancelled && t.at <= target) {
          if (bestIdx < 0 || t.at < this.timers[bestIdx].at) {
            bestIdx = i;
          }
        }
      }
      if (bestIdx < 0) {
        break;
      }
      const next = this.timers.splice(bestIdx, 1)[0];
      this.now = next.at;
      next.task();
    }
    this.now = target;
    this.timers = this.timers.filter((t: Timer): boolean => !t.cancelled);
  }

  track(statName: string): void {
    const row: Record<string, Object | null> = {};
    row['name'] = 'analytics';
    row['stat'] = statName;
    this.log.emit(row);
  }

  showSnackbar(message: string): void {
    const row: Record<string, Object | null> = {};
    row['name'] = 'showSnackbar';
    row['message'] = message;
    this.log.emit(row);
  }

  showToast(message: string): void {
    const row: Record<string, Object | null> = {};
    row['name'] = 'showToast';
    row['message'] = message;
    this.log.emit(row);
  }

  onPostTagsUpdated(tagsCsv: string): void {
    const row: Record<string, Object | null> = {};
    row['name'] = 'updatePostTags';
    row['tags'] = tagsCsv;
    this.log.emit(row);
  }

  emitFinishWithSelection(selectedIds: number[]): void {
    const row: Record<string, Object | null> = {};
    row['name'] = 'finishWithSelection';
    row['selectedIds'] = selectedIds.slice();
    this.log.emit(row);
  }
}
