/*
 * Platform and network leaves of the Wikipedia search slice. The benchmark backs them with fixtures; production code
 * reaches the network, SharedPreferences, remote config, analytics clients, browser, snackbars, dialogs and
 * abilities only through these interfaces. Do not change this file.
 */

export interface Cancellable {
  cancel(): void;
}

export type Task = () => void;

/** The main-thread looper. `post` runs after the current work; `postDelayed` after the given main-thread time. */
export interface MainScheduler {
  post(block: Task): void;
  postDelayed(delayMs: number, block: Task): Cancellable;
}

/** A failed request. */
export function apiException(message: string): Error {
  const error = new Error(message);
  error.name = 'ApiException';
  return error;
}

export class SearchPageModel {
  title: string;
  index: number;
  snippet: string | null;
  sectionTitle: string | null;
  description: string | null;
  thumbUrl: string | null;
  redirectFrom: string | null;

  constructor(
    title: string,
    index: number,
    snippet: string | null,
    sectionTitle: string | null,
    description: string | null,
    thumbUrl: string | null,
    redirectFrom: string | null
  ) {
    this.title = title;
    this.index = index;
    this.snippet = snippet;
    this.sectionTitle = sectionTitle;
    this.description = description;
    this.thumbUrl = thumbUrl;
    this.redirectFrom = redirectFrom;
  }
}

export class SearchApiResponse {
  pages: SearchPageModel[];
  continuationOffset: number | null;
  xSearchId: string | null;

  constructor(pages: SearchPageModel[], continuationOffset: number | null, xSearchId: string | null) {
    this.pages = pages;
    this.continuationOffset = continuationOffset;
    this.xSearchId = xSearchId;
  }
}

export class AttributionResponse {
  lastUpdated: string | null;
  totalUnique: number | null;
  referenceCount: number | null;

  constructor(lastUpdated: string | null, totalUnique: number | null, referenceCount: number | null) {
    this.lastUpdated = lastUpdated;
    this.totalUnique = totalUnique;
    this.referenceCount = referenceCount;
  }
}

export class PageResponse {
  title: string;
  revision: number;
  isArticle: boolean;

  constructor(title: string, revision: number, isArticle: boolean) {
    this.title = title;
    this.revision = revision;
    this.isArticle = isArticle;
  }
}

/** Exactly one of `value` and `error` is set. */
export type Callback<T> = (value: T | null, error: Error | null) => void;

/** The wiki's action API and REST API. Requests are asynchronous; callbacks run on the main thread. */
export interface WikiService {
  prefixSearch(languageCode: string, term: string, limit: number, offset: number | null,
    callback: Callback<SearchApiResponse>): void;
  fullTextSearch(languageCode: string, term: string, limit: number, offset: number | null,
    semanticSearchType: string | null, callback: Callback<SearchApiResponse>): void;
  getAttribution(languageCode: string, title: string, callback: Callback<AttributionResponse>): void;
  getPage(languageCode: string, title: string, callback: Callback<PageResponse>): void;
}

/** The default preferences, by preference key. */
export interface PrefsIo {
  getInt(key: string, defaultValue: number): number;
  setInt(key: string, value: number): void;
  getBoolean(key: string, defaultValue: boolean): boolean;
  setBoolean(key: string, value: boolean): void;
  getString(key: string, defaultValue: string | null): string | null;
  setString(key: string, value: string | null): void;
  observeKeys(keys: string[], listener: Task): Cancellable;
}

/** The remote configuration document fetched at startup (`{"androidv1": {...}}`). */
export interface RemoteConfigStore {
  json(): Record<string, Object>;
}

export class Funnel {
  name: string;
  id: string;

  constructor(name: string, id: string) {
    this.name = name;
    this.id = id;
  }
}

/** Test Kitchen (Metrics Platform) instrument. */
export interface Instrument {
  funnel(): Funnel | null;
  setDefaultActionSource(actionSource: string | null): Instrument;
  setDefaultMediaWikiData(dbName: string | null): Instrument;
  startFunnel(name: string): Instrument;
  continueFunnel(funnel: Funnel | null): Instrument;
  setExperiment(name: string, groupName: string): Instrument;
  submitInteraction(
    action: string,
    actionSource?: string | null,
    actionSubtype?: string | null,
    elementId?: string | null,
    pageData?: Record<string, Object | null> | null,
    actionContext?: Record<string, Object | null> | null
  ): void;
}

export interface TestKitchenClient {
  getInstrument(name: string): Instrument;
  submitExperimentExposure(experimentName: string, groupName: string, subjectId: string): void;
}

/** A dialog or bottom sheet currently on screen. */
export interface ShownDialog {}

export interface DialogHost {
  shown(): ShownDialog | null;
  show(dialog: ShownDialog): void;
  dismiss(dialog: ShownDialog): void;
}

export type Extras = Record<string, Object | null>;

/** An activity started by the app, identified by its class name. */
export interface HostedActivity {
  activityName(): string;
  isResumed(): boolean;
  isFinishing(): boolean;
  isChangingConfigurations(): boolean;
  onBackPressed(): void;
  onResume(): void;
  onPause(): void;
  onDestroy(): void;
}

export interface ActivityHost {
  top(): HostedActivity | null;
  launch(activity: HostedActivity): void;
  startActivity(activityName: string, extras: Extras): void;
  startHostedActivity(activity: HostedActivity, extras: Extras): void;
  finish(activity: HostedActivity, resultCode?: number, data?: Extras): void;
  pauseTop(): void;
  resumeTop(): void;
  recreateTop(): void;
}

/** Platform UI: the external browser and snackbars (by string resource key). */
export interface PlatformUi {
  visitInExternalBrowser(uri: string): void;
  showMessage(message: string, actionLabel?: string | null, onAction?: Task | null): void;
  tapSnackbarAction(): void;
}
