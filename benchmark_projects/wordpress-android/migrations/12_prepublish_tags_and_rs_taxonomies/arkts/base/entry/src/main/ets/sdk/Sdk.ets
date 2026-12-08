export enum TermEndpointType {
  CATEGORIES = 'CATEGORIES',
  TAGS = 'TAGS',
}

export enum TermContext {
  VIEW = 'VIEW',
  EDIT = 'EDIT',
}

export class SiteModel {
  static readonly ORIGIN_WPCOM_REST: number = 1;
  static readonly ORIGIN_XMLRPC: number = 2;
  static readonly ORIGIN_APP_PASSWORD: number = 3;

  id: number;
  siteId: number;
  url: string;
  role: string;
  isWpCom: boolean;
  isJetpackConnected: boolean;
  origin: number;
  apiRestUsernamePlain: string | null;
  apiRestPasswordPlain: string | null;
  hasCapabilityManageCategories: boolean;
  hasCapabilityPublishPosts: boolean;

  constructor(
    id: number = 1,
    siteId: number = 1,
    url: string = 'https://example.blog',
    role: string = 'administrator',
    isWpCom: boolean = false,
    isJetpackConnected: boolean = false,
    origin: number = SiteModel.ORIGIN_APP_PASSWORD,
    apiRestUsernamePlain: string | null = null,
    apiRestPasswordPlain: string | null = null,
    hasCapabilityManageCategories: boolean = true,
    hasCapabilityPublishPosts: boolean = true,
  ) {
    this.id = id;
    this.siteId = siteId;
    this.url = url;
    this.role = role;
    this.isWpCom = isWpCom;
    this.isJetpackConnected = isJetpackConnected;
    this.origin = origin;
    this.apiRestUsernamePlain = apiRestUsernamePlain;
    this.apiRestPasswordPlain = apiRestPasswordPlain;
    this.hasCapabilityManageCategories = hasCapabilityManageCategories;
    this.hasCapabilityPublishPosts = hasCapabilityPublishPosts;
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

export class TermModel {
  id: number;
  localSiteId: number;
  remoteTermId: number;
  taxonomy: string;
  name: string;
  slug: string;
  description: string;
  parentRemoteId: number;
  isHierarchical: boolean;
  postCount: number;

  constructor(
    id: number = 0,
    localSiteId: number = 0,
    remoteTermId: number = 0,
    taxonomy: string = '',
    name: string = '',
    slug: string = '',
    description: string = '',
    parentRemoteId: number = 0,
    isHierarchical: boolean = false,
    postCount: number = 0,
  ) {
    this.id = id;
    this.localSiteId = localSiteId;
    this.remoteTermId = remoteTermId;
    this.taxonomy = taxonomy;
    this.name = name;
    this.slug = slug;
    this.description = description;
    this.parentRemoteId = parentRemoteId;
    this.isHierarchical = isHierarchical;
    this.postCount = postCount;
  }

  cloneWithId(newId: number): TermModel {
    return new TermModel(
      newId,
      this.localSiteId,
      this.remoteTermId,
      this.taxonomy,
      this.name,
      this.slug,
      this.description,
      this.parentRemoteId,
      this.isHierarchical,
      this.postCount,
    );
  }
}

export class TermsModel {
  terms: TermModel[];

  constructor(terms: TermModel[] = []) {
    this.terms = terms;
  }
}

export class PostModel {
  localPostId: number;
  localSiteId: number;
  remotePostId: number;
  title: string;
  content: string;
  status: string;
  isPage: boolean;
  categoryIdList: number[];
  tagNameList: string[];
  tagIdList: number[];

  constructor(
    localPostId: number = 0,
    localSiteId: number = 0,
    remotePostId: number = 0,
    title: string = '',
    content: string = '',
    status: string = 'draft',
    isPage: boolean = false,
    categoryIdList: number[] = [],
    tagNameList: string[] = [],
    tagIdList: number[] = [],
  ) {
    this.localPostId = localPostId;
    this.localSiteId = localSiteId;
    this.remotePostId = remotePostId;
    this.title = title;
    this.content = content;
    this.status = status;
    this.isPage = isPage;
    this.categoryIdList = categoryIdList;
    this.tagNameList = tagNameList;
    this.tagIdList = tagIdList;
  }
}

export class TermListParams {
  perPage: number;
  page: number;
  search: string | null;
  context: TermContext;

  constructor(
    perPage: number = 100,
    page: number = 1,
    search: string | null = null,
    context: TermContext = TermContext.VIEW,
  ) {
    this.perPage = perPage;
    this.page = page;
    this.search = search;
    this.context = context;
  }
}

export class AnyTerm {
  id: number;
  count: number;
  description: string;
  link: string;
  name: string;
  slug: string;
  taxonomy: string;
  parent: number | null;

  constructor(
    id: number,
    count: number = 0,
    description: string = '',
    link: string = '',
    name: string = '',
    slug: string = '',
    taxonomy: string = '',
    parent: number | null = null,
  ) {
    this.id = id;
    this.count = count;
    this.description = description;
    this.link = link;
    this.name = name;
    this.slug = slug;
    this.taxonomy = taxonomy;
    this.parent = parent;
  }
}

export class TermsListResponse {
  data: AnyTerm[];
  nextPageParams: TermListParams | null;

  constructor(data: AnyTerm[], nextPageParams: TermListParams | null = null) {
    this.data = data;
    this.nextPageParams = nextPageParams;
  }
}

export class TermDeleteResponse {
  deleted: boolean;
  previous: AnyTerm | null;

  constructor(deleted: boolean, previous: AnyTerm | null = null) {
    this.deleted = deleted;
    this.previous = previous;
  }
}

export class WpRequestResult<T> {
  kind: 'Success' | 'WpError' | 'UnknownError';
  response: T | null;
  errorCode: string;
  errorMessage: string;
  statusCode: number;

  private constructor(
    kind: 'Success' | 'WpError' | 'UnknownError',
    response: T | null,
    errorCode: string,
    errorMessage: string,
    statusCode: number,
  ) {
    this.kind = kind;
    this.response = response;
    this.errorCode = errorCode;
    this.errorMessage = errorMessage;
    this.statusCode = statusCode;
  }

  static success<T>(response: T): WpRequestResult<T> {
    return new WpRequestResult<T>('Success', response, '', '', 200);
  }

  static wpError<T>(errorCode: string, errorMessage: string, statusCode: number = 400): WpRequestResult<T> {
    return new WpRequestResult<T>('WpError', null, errorCode, errorMessage, statusCode);
  }

  static unknownError<T>(statusCode: number, message: string = ''): WpRequestResult<T> {
    return new WpRequestResult<T>('UnknownError', null, '', message, statusCode);
  }
}

export enum TaxonomyErrorType {
  UNAUTHORIZED = 'UNAUTHORIZED',
  GENERIC_ERROR = 'GENERIC_ERROR',
}

export class TaxonomyError {
  type: TaxonomyErrorType;
  message: string;

  constructor(type: TaxonomyErrorType, message: string = '') {
    this.type = type;
    this.message = message;
  }
}

export enum TaxonomyAction {
  FETCH_CATEGORIES = 'FETCH_CATEGORIES',
  FETCH_TAGS = 'FETCH_TAGS',
  FETCHED_TERMS = 'FETCHED_TERMS',
  PUSH_TERM = 'PUSH_TERM',
  PUSHED_TERM = 'PUSHED_TERM',
  DELETE_TERM = 'DELETE_TERM',
  DELETED_TERM = 'DELETED_TERM',
  REMOVE_TERM = 'REMOVE_TERM',
  UPDATE_TERM = 'UPDATE_TERM',
}

export class OnTaxonomyChanged {
  rowsAffected: number;
  causeOfChange: TaxonomyAction | null;
  taxonomy: string | null;
  error: TaxonomyError | null;

  constructor(
    rowsAffected: number,
    causeOfChange: TaxonomyAction | null,
    taxonomy: string | null = null,
    error: TaxonomyError | null = null,
  ) {
    this.rowsAffected = rowsAffected;
    this.causeOfChange = causeOfChange;
    this.taxonomy = taxonomy;
    this.error = error;
  }

  get isError(): boolean {
    return this.error !== null;
  }
}

export class OnTermUploaded {
  term: TermModel | null;
  error: TaxonomyError | null;

  constructor(term: TermModel | null, error: TaxonomyError | null = null) {
    this.term = term;
    this.error = error;
  }

  get isError(): boolean {
    return this.error !== null;
  }
}

export class FetchTermsResponsePayload {
  terms: TermsModel | null;
  site: SiteModel | null;
  taxonomy: string;
  complete: boolean;
  error: TaxonomyError | null;

  constructor(
    terms: TermsModel | null,
    site: SiteModel | null,
    taxonomy: string,
    complete: boolean = true,
    error: TaxonomyError | null = null,
  ) {
    this.terms = terms;
    this.site = site;
    this.taxonomy = taxonomy;
    this.complete = complete;
    this.error = error;
  }

  get isError(): boolean {
    return this.error !== null;
  }
}

export class RemoteTermPayload {
  term: TermModel;
  site: SiteModel;
  error: TaxonomyError | null;

  constructor(term: TermModel, site: SiteModel, error: TaxonomyError | null = null) {
    this.term = term;
    this.site = site;
    this.error = error;
  }

  get isError(): boolean {
    return this.error !== null;
  }
}

export interface TaxonomySubscriber {
  onTaxonomyChanged(event: OnTaxonomyChanged): void;
  onTermUploaded(event: OnTermUploaded): void;
}

export interface TaxonomyActionHandler {
  onFetchTerms(site: SiteModel, taxonomyName: string): void;
  onFetchedTerms(payload: FetchTermsResponsePayload): void;
  onPushTerm(site: SiteModel, term: TermModel): void;
  onPushedTerm(payload: RemoteTermPayload): void;
  onDeleteTerm(site: SiteModel, term: TermModel): void;
  onDeletedTerm(payload: RemoteTermPayload): void;
}

export interface Dispatcher {
  register(subscriber: TaxonomySubscriber): void;
  unregister(subscriber: TaxonomySubscriber): void;
  registerHandler(handler: TaxonomyActionHandler): void;
  dispatchFetchCategories(site: SiteModel): void;
  dispatchFetchTags(site: SiteModel): void;
  dispatchFetchedTerms(payload: FetchTermsResponsePayload): void;
  dispatchPushTerm(site: SiteModel, term: TermModel): void;
  dispatchPushedTerm(payload: RemoteTermPayload): void;
  dispatchDeleteTerm(site: SiteModel, term: TermModel): void;
  dispatchDeletedTerm(payload: RemoteTermPayload): void;
  emitTaxonomyChanged(event: OnTaxonomyChanged): void;
  emitTermUploaded(event: OnTermUploaded): void;
}

export interface TaxonomySqlUtils {
  insertOrUpdateTerm(term: TermModel): number;
  clearTaxonomyForSite(site: SiteModel, taxonomyName: string): void;
  getTermsForSite(site: SiteModel, taxonomyName: string): TermModel[];
  getTermByRemoteId(site: SiteModel, remoteTermId: number, taxonomyName: string): TermModel | null;
  removeTerm(term: TermModel): number;
  getAllTerms(): TermModel[];
}

export interface Cancellable {
  cancel(): void;
}

export class NoopCancellable implements Cancellable {
  cancel(): void {}
}

export type TermsListCallback = (result: WpRequestResult<TermsListResponse>) => void;
export type TermCreateCallback = (result: WpRequestResult<AnyTerm>) => void;
export type TermDeleteCallback = (result: WpRequestResult<TermDeleteResponse>) => void;
export type PostUpdateCallback = (result: WpRequestResult<number>) => void;
export type DelayedTask = () => void;

export interface WpTermsEndpoint {
  listWithEditContext(
    site: SiteModel,
    endpointType: TermEndpointType,
    params: TermListParams,
    callback: TermsListCallback,
  ): Cancellable;

  listWithViewContext(
    site: SiteModel,
    endpointType: TermEndpointType,
    params: TermListParams,
    callback: TermsListCallback,
  ): Cancellable;

  create(
    site: SiteModel,
    endpointType: TermEndpointType,
    name: string,
    parentId: number | null,
    callback: TermCreateCallback,
  ): Cancellable;

  delete(
    site: SiteModel,
    endpointType: TermEndpointType,
    termId: number,
    callback: TermDeleteCallback,
  ): Cancellable;
}

export interface WpPostsEndpoint {
  updatePost(
    site: SiteModel,
    postId: number,
    categoryIds: number[],
    tagIds: number[],
    tagNames: string[],
    status: string,
    callback: PostUpdateCallback,
  ): Cancellable;
}

export interface WpApiClientProvider {
  getWpApiClient(site: SiteModel): WpTermsEndpoint;
}

export interface NetworkUtilsWrapper {
  isNetworkAvailable(): boolean;
}

export interface MainScheduler {
  currentTimeMillis(): number;
  postDelayed(delayMs: number, task: DelayedTask): Cancellable;
}

export interface AnalyticsTrackerWrapper {
  track(statName: string): void;
}

export interface SnackbarRouter {
  showSnackbar(message: string): void;
}

export interface ToastRouter {
  showToast(message: string): void;
}

export interface PostSyncObserver {
  onPostTagsUpdated(tagsCsv: string): void;
}
