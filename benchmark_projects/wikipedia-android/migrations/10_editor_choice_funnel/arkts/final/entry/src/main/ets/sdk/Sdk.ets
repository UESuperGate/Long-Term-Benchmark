/*
 * Platform and network leaves of the Wikipedia app slice. The benchmark backs them with fixtures; production code
 * reaches the network, preferences, the remote config, analytics clients, the browser, snackbars, dialogs and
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

export class SectionModel {
  id: number;
  anchor: string;

  constructor(id: number, anchor: string) {
    this.id = id;
    this.anchor = anchor;
  }
}

/**
 * A page load: the page content (mobile-html and its metadata) plus the watch-status query that the page screen sends
 * with it. `userEditCount` is the `userinfo.editcount` of that query, or null when the response has no user info.
 */
export class PageResponse {
  title: string;
  revision: number;
  isArticle: boolean;
  descriptionEditable: boolean;
  sections: SectionModel[];
  userEditCount: number | null;

  constructor(title: string, revision: number, isArticle: boolean, descriptionEditable: boolean, sections: SectionModel[],
    userEditCount: number | null) {
    this.title = title;
    this.revision = revision;
    this.isArticle = isArticle;
    this.descriptionEditable = descriptionEditable;
    this.sections = sections;
    this.userEditCount = userEditCount;
  }
}

/** REST page summary. */
export class PageSummaryResponse {
  title: string;
  revision: number;

  constructor(title: string, revision: number) {
    this.title = title;
    this.revision = revision;
  }
}

/**
 * `action=query&prop=revisions|info&meta=userinfo` for one section. `userEditCount` is null when the response has no
 * user info; `editError` is the code of the first `edit` action error (e.g. `protectedpage`), or null.
 */
export class SectionTextResponse {
  title: string;
  revId: number;
  wikitext: string;
  userEditCount: number | null;
  editError: string | null;

  constructor(title: string, revId: number, wikitext: string, userEditCount: number | null, editError: string | null) {
    this.title = title;
    this.revId = revId;
    this.wikitext = wikitext;
    this.userEditCount = userEditCount;
    this.editError = editError;
  }
}

/** `action=edit` response. */
export class EditResponse {
  editSucceeded: boolean;
  newRevId: number;
  code: string | null;
  info: string | null;

  constructor(editSucceeded: boolean, newRevId: number, code: string | null, info: string | null) {
    this.editSucceeded = editSucceeded;
    this.newRevId = newRevId;
    this.code = code;
    this.info = info;
  }
}

/** Exactly one of `value` and `error` is set. */
export type Callback<T> = (value: T | null, error: Error | null) => void;

/** The wiki's action API and REST API. Requests are asynchronous; callbacks run on the main thread. */
export interface WikiService {
  getPage(title: string, callback: Callback<PageResponse>): void;
  getPageSummary(title: string, forceNetwork: boolean, callback: Callback<PageSummaryResponse>): void;
  getWikiTextForSectionWithInfo(title: string, section: number | null, callback: Callback<SectionTextResponse>): void;
  postEditSubmit(title: string, section: string | null, summary: string, text: string, baseRevId: number,
    callback: Callback<EditResponse>): void;
}

/** The default preferences, by preference key. */
export interface PrefsIo {
  getInt(key: string, defaultValue: number): number;
  setInt(key: string, value: number): void;
  getBoolean(key: string, defaultValue: boolean): boolean;
  setBoolean(key: string, value: boolean): void;
}

/** The remote configuration document fetched at startup (`{"androidv1": {...}}`). */
export interface RemoteConfigStore {
  json(): Record<string, Object>;
}

/** Test Kitchen (Metrics Platform) instrument. */
export interface Instrument {
  submitInteraction(action: string, actionSource?: string | null, elementId?: string | null,
    actionContext?: Record<string, Object> | null): void;
}

export interface TestKitchenClient {
  getInstrument(name: string): Instrument;
}

/** Event Platform: submits one event body to a stream. */
export interface EventPlatformClient {
  submit(stream: string, body: Record<string, Object | null>): void;
}

/** The account the app is using. `userIdForWiki` is the `UserID` cookie of the wiki (0 when absent). */
export interface AccountSession {
  isLoggedIn(): boolean;
  isTemporaryAccount(): boolean;
  userIdForWiki(authority: string): number;
}

/** A dialog or popup currently on screen. */
export interface ShownDialog {
  dialogKind(): string;
}

export interface DialogHost {
  shown(): ShownDialog | null;
  show(dialog: ShownDialog): void;
  dismiss(dialog: ShownDialog): void;
}

/** An ability (activity) started by the app, identified by its class name. */
export interface HostedActivity {
  activityName(): string;
  onBackPressed(): void;
}

export type Extras = Record<string, Object | null>;
export type ResultCallback = (resultCode: number, data: Extras) => void;

export interface ActivityHost {
  top(): HostedActivity | null;

  /** Starts an ability that the app does not port (e.g. the description editor); `extras` are its want parameters. */
  startActivity(activityName: string, extras: Extras): void;

  /** Starts `activity` and delivers its result to `onResult` when it finishes. */
  startActivityForResult(activity: HostedActivity, extras: Extras, onResult: ResultCallback): void;

  finish(activity: HostedActivity, resultCode: number, data: Extras): void;
}

/** Platform UI: the external browser and snackbars (by string resource key). */
export interface PlatformUi {
  visitInExternalBrowser(uri: string): void;
  showMessage(message: string): void;
}
