/*
 * Fixture-backed implementations of the sdk/Sdk leaves. They record every request and platform call in the effect log.
 * Do not change this file.
 */
import {
  ActivityHost, apiException, AttributionResponse, Callback, Cancellable, DialogHost, Extras, Funnel,
  HostedActivity, Instrument, MainScheduler, PageResponse, PlatformUi, PrefsIo, RemoteConfigStore,
  SearchApiResponse, SearchPageModel, ShownDialog, Task, TestKitchenClient, WikiService
} from '../../sdk/Sdk';

export type Row = Record<string, Object | null>;

export class EffectLog {
  rows: Row[] = [];

  emit(row: Row): void {
    this.rows.push(row);
  }

  clear(): void {
    this.rows = [];
  }
}

function obj(value: Object | undefined | null): Record<string, Object> | null {
  return value !== undefined && value !== null && typeof value === 'object' && !Array.isArray(value)
    ? value as Record<string, Object> : null;
}

function arr(value: Object | undefined | null): Object[] {
  return Array.isArray(value) ? value as Object[] : [];
}

function str(json: Record<string, Object>, key: string, fallback: string): string {
  const v = json[key];
  return typeof v === 'string' ? v : fallback;
}

function optStr(json: Record<string, Object>, key: string): string | null {
  const v = json[key];
  return typeof v === 'string' ? v : null;
}

function num(json: Record<string, Object>, key: string, fallback: number): number {
  const v = json[key];
  return typeof v === 'number' ? v : fallback;
}

function optNum(json: Record<string, Object>, key: string): number | null {
  const v = json[key];
  return typeof v === 'number' ? v : null;
}

function bool(json: Record<string, Object>, key: string, fallback: boolean): boolean {
  const v = json[key];
  return typeof v === 'boolean' ? v : fallback;
}

class ClockTask implements Cancellable {
  time: number;
  seq: number;
  block: Task;
  cancelled: boolean = false;

  constructor(time: number, seq: number, block: Task) {
    this.time = time;
    this.seq = seq;
    this.block = block;
  }

  cancel(): void {
    this.cancelled = true;
  }
}

/** The main thread: a virtual clock with a FIFO queue of due tasks. */
export class FixtureClock implements MainScheduler {
  now: number = 0;
  private seq: number = 0;
  private tasks: ClockTask[] = [];

  post(block: Task): void {
    this.postDelayed(0, block);
  }

  postDelayed(delayMs: number, block: Task): Cancellable {
    const task = new ClockTask(this.now + delayMs, this.seq++, block);
    this.tasks.push(task);
    return task;
  }

  private runDue(limit: number): void {
    while (true) {
      let next: ClockTask | null = null;
      for (let i = 0; i < this.tasks.length; i++) {
        const task = this.tasks[i];
        if (!task.cancelled && task.time <= limit &&
          (next === null || task.time < next.time || (task.time === next.time && task.seq < next.seq))) {
          next = task;
        }
      }
      if (next === null) {
        break;
      }
      const picked: ClockTask = next;
      this.tasks = this.tasks.filter((t: ClockTask) => t !== picked);
      this.now = Math.max(this.now, picked.time);
      picked.block();
    }
    this.tasks = this.tasks.filter((t: ClockTask) => !t.cancelled);
  }

  /** Runs everything that is due now (the main thread becomes idle). */
  runUntilIdle(): void {
    this.runDue(this.now);
  }

  advance(ms: number): void {
    const target = this.now + ms;
    this.runDue(target);
    this.now = target;
    this.runUntilIdle();
  }
}

class PendingResponse {
  api: string;
  block: Task;

  constructor(api: string, block: Task) {
    this.api = api;
    this.block = block;
  }
}

export class FixtureServer implements WikiService {
  private log: EffectLog;
  private clock: FixtureClock;
  private server: Record<string, Object>;
  private pages: Record<string, Object>;
  private lexicalPages: Record<string, Object>;
  private prefixPages: Record<string, Object>;
  private fullTextPages: Record<string, Object>;
  private semanticResults: Record<string, Object>;
  private attributions: Record<string, Object>;
  private deferred: string[];
  private failSemanticCalls: number[];
  private failAttributionTitles: string[];
  private pending: PendingResponse[] = [];
  private semanticCalls: number = 0;

  constructor(given: Record<string, Object>, log: EffectLog, clock: FixtureClock) {
    this.log = log;
    this.clock = clock;
    this.server = obj(given['server']) ?? {};
    this.pages = obj(this.server['pages']) ?? {};
    this.lexicalPages = obj(this.server['lexicalPages']) ?? {};
    this.prefixPages = obj(this.server['prefixPages']) ?? {};
    this.fullTextPages = obj(this.server['fullTextPages']) ?? {};
    this.semanticResults = obj(this.server['semanticResults']) ?? {};
    this.attributions = obj(this.server['attributions']) ?? {};
    this.deferred = arr(this.server['deferred']) as string[];
    this.failSemanticCalls = arr(this.server['failSemanticCalls']) as number[];
    this.failAttributionTitles = arr(this.server['failAttributionTitles']) as string[];
  }

  private deliver(api: string, block: Task): void {
    if (this.deferred.includes(api)) {
      this.pending.push(new PendingResponse(api, block));
    } else {
      this.clock.post(block);
    }
  }

  /** The server answers the oldest pending request of `api`. */
  respond(api: string): void {
    const index = this.pending.findIndex((p: PendingResponse) => p.api === api);
    if (index < 0) {
      throw new Error(`no pending ${api} request`);
    }
    const response = this.pending.splice(index, 1)[0];
    this.clock.post(response.block);
  }

  private parsePages(raw: Object | undefined | null): SearchPageModel[] {
    if (!Array.isArray(raw)) {
      return [];
    }
    const items = raw as Object[];
    const result: SearchPageModel[] = [];
    for (let i = 0; i < items.length; i++) {
      const item = obj(items[i]);
      if (item !== null) {
        result.push(new SearchPageModel(
          str(item, 'title', ''),
          num(item, 'index', i + 1),
          optStr(item, 'snippet'),
          optStr(item, 'sectionTitle'),
          optStr(item, 'description'),
          optStr(item, 'thumbUrl'),
          optStr(item, 'redirectFrom')
        ));
      }
    }
    return result;
  }

  prefixSearch(languageCode: string, term: string, limit: number, offset: number | null,
    callback: Callback<SearchApiResponse>): void {
    const row: Row = {};
    row['name'] = 'request';
    row['api'] = 'prefixSearch';
    row['language'] = languageCode;
    row['query'] = term;
    this.log.emit(row);
    this.deliver('prefixSearch', () => {
      if (bool(this.server, 'failPrefixSearch', false)) {
        callback(null, apiException('prefix search failed'));
        return;
      }
      const raw = this.prefixPages[term] !== undefined ? this.prefixPages[term] : this.lexicalPages[term];
      const searchId = str(this.server, 'prefixSearchId', '');
      callback(new SearchApiResponse(this.parsePages(raw), null, searchId), null);
    });
  }

  fullTextSearch(languageCode: string, term: string, limit: number, offset: number | null,
    semanticSearchType: string | null, callback: Callback<SearchApiResponse>): void {
    const row: Row = {};
    row['name'] = 'request';
    row['api'] = 'fullTextSearch';
    row['language'] = languageCode;
    row['query'] = term;
    row['semanticSearchType'] = semanticSearchType;
    this.log.emit(row);
    if (semanticSearchType !== null) {
      this.semanticCalls++;
      const call = this.semanticCalls;
      this.deliver('semanticSearch', () => {
        if (bool(this.server, 'failSemanticSearch', false) || this.failSemanticCalls.includes(call)) {
          callback(null, apiException('semantic search failed'));
          return;
        }
        const raw = this.semanticResults[term];
        const searchId = str(this.server, 'semanticSearchId', '');
        callback(new SearchApiResponse(this.parsePages(raw), null, searchId), null);
      });
    } else {
      this.deliver('fullTextSearch', () => {
        if (bool(this.server, 'failFullTextSearch', false)) {
          callback(null, apiException('full text search failed'));
          return;
        }
        const raw = this.fullTextPages[term];
        const searchId = str(this.server, 'fullTextSearchId', '');
        callback(new SearchApiResponse(this.parsePages(raw), null, searchId), null);
      });
    }
  }

  getAttribution(languageCode: string, title: string, callback: Callback<AttributionResponse>): void {
    const row: Row = {};
    row['name'] = 'request';
    row['api'] = 'attribution';
    row['language'] = languageCode;
    row['title'] = title;
    this.log.emit(row);
    this.deliver('attribution', () => {
      if (this.failAttributionTitles.includes(title)) {
        callback(null, apiException('attribution failed'));
        return;
      }
      const item = obj(this.attributions[title]);
      if (item === null) {
        callback(new AttributionResponse(null, null, null), null);
        return;
      }
      callback(new AttributionResponse(
        optStr(item, 'lastUpdated'),
        optNum(item, 'totalUnique'),
        optNum(item, 'referenceCount')
      ), null);
    });
  }

  getPage(languageCode: string, title: string, callback: Callback<PageResponse>): void {
    const row: Row = {};
    row['name'] = 'request';
    row['api'] = 'page';
    row['language'] = languageCode;
    row['title'] = title;
    this.log.emit(row);
    const page = obj(this.pages[title]);
    this.deliver('page', () => {
      if (page === null || bool(page, 'failPage', false)) {
        callback(null, apiException('missingtitle'));
        return;
      }
      callback(new PageResponse(title, num(page, 'revision', 1), bool(page, 'isArticle', true)), null);
    });
  }
}

class PrefListenerEntry {
  keys: string[];
  listener: Task;

  constructor(keys: string[], listener: Task) {
    this.keys = keys;
    this.listener = listener;
  }
}

class PrefObserverHandle implements Cancellable {
  private listeners: PrefListenerEntry[];
  private entry: PrefListenerEntry;

  constructor(listeners: PrefListenerEntry[], entry: PrefListenerEntry) {
    this.listeners = listeners;
    this.entry = entry;
  }

  cancel(): void {
    const idx = this.listeners.indexOf(this.entry);
    if (idx >= 0) {
      this.listeners.splice(idx, 1);
    }
  }
}

export class FixturePrefs implements PrefsIo {
  values: Record<string, Object | null>;
  private listeners: PrefListenerEntry[] = [];

  constructor(given: Record<string, Object>) {
    const prefs = obj(given['prefs']) ?? {};
    this.values = JSON.parse(JSON.stringify(prefs)) as Record<string, Object | null>;
  }

  private notifyKey(key: string): void {
    const snapshot = this.listeners.slice();
    for (let i = 0; i < snapshot.length; i++) {
      const entry = snapshot[i];
      if (entry.keys.includes(key)) {
        entry.listener();
      }
    }
  }

  has(key: string): boolean {
    return this.values[key] !== undefined && this.values[key] !== null;
  }

  getInt(key: string, defaultValue: number): number {
    const v = this.values[key];
    return typeof v === 'number' ? v : defaultValue;
  }

  setInt(key: string, value: number): void {
    this.values[key] = value;
    this.notifyKey(key);
  }

  getBoolean(key: string, defaultValue: boolean): boolean {
    const v = this.values[key];
    return typeof v === 'boolean' ? v : defaultValue;
  }

  setBoolean(key: string, value: boolean): void {
    this.values[key] = value;
    this.notifyKey(key);
  }

  getString(key: string, defaultValue: string | null): string | null {
    const v = this.values[key];
    return typeof v === 'string' ? v : defaultValue;
  }

  setString(key: string, value: string | null): void {
    this.values[key] = value;
    this.notifyKey(key);
  }

  observeKeys(keys: string[], listener: Task): Cancellable {
    const entry = new PrefListenerEntry(keys, listener);
    this.listeners.push(entry);
    return new PrefObserverHandle(this.listeners, entry);
  }
}

export class FixtureRemoteConfig implements RemoteConfigStore {
  private document: Record<string, Object>;

  constructor(given: Record<string, Object>) {
    this.document = obj(given['remoteConfig']) ?? {};
  }

  json(): Record<string, Object> {
    return this.document;
  }
}

class FunnelGenerator {
  private seq: number = 0;

  next(name: string): Funnel {
    this.seq++;
    return new Funnel(name, `${name}-${this.seq}`);
  }
}

class FixtureInstrument implements Instrument {
  private log: EffectLog;
  private name: string;
  private funnelGen: FunnelGenerator;
  private defaultActionSource: string | null = null;
  private defaultWikiDb: string | null = null;
  private experimentName: string | null = null;
  private experimentGroup: string | null = null;
  private currentFunnel: Funnel | null = null;

  constructor(log: EffectLog, name: string, funnelGen: FunnelGenerator) {
    this.log = log;
    this.name = name;
    this.funnelGen = funnelGen;
  }

  funnel(): Funnel | null {
    return this.currentFunnel;
  }

  setDefaultActionSource(actionSource: string | null): Instrument {
    this.defaultActionSource = actionSource;
    return this;
  }

  setDefaultMediaWikiData(dbName: string | null): Instrument {
    this.defaultWikiDb = dbName;
    return this;
  }

  startFunnel(name: string): Instrument {
    this.currentFunnel = this.funnelGen.next(name);
    return this;
  }

  continueFunnel(funnel: Funnel | null): Instrument {
    this.currentFunnel = funnel;
    return this;
  }

  setExperiment(name: string, groupName: string): Instrument {
    this.experimentName = name;
    this.experimentGroup = groupName;
    return this;
  }

  submitInteraction(
    action: string,
    actionSource?: string | null,
    actionSubtype?: string | null,
    elementId?: string | null,
    pageData?: Record<string, Object | null> | null,
    actionContext?: Record<string, Object | null> | null
  ): void {
    let expRow: Row | null = null;
    if (this.experimentName !== null && this.experimentGroup !== null) {
      expRow = {};
      expRow['name'] = this.experimentName;
      expRow['group'] = this.experimentGroup;
    }
    const resolvedSource = actionSource !== undefined && actionSource !== null ? actionSource : this.defaultActionSource;
    const row: Row = {};
    row['name'] = 'interaction';
    row['instrument'] = this.name;
    row['action'] = action;
    row['actionSource'] = resolvedSource;
    row['actionSubtype'] = actionSubtype !== undefined ? actionSubtype : null;
    row['elementId'] = elementId !== undefined ? elementId : null;
    row['wiki'] = this.defaultWikiDb;
    row['experiment'] = expRow;
    row['funnel'] = this.currentFunnel !== null ? this.currentFunnel.id : null;
    row['pageData'] = pageData !== undefined ? pageData : null;
    row['actionContext'] = actionContext !== undefined ? actionContext : null;
    this.log.emit(row);
  }
}

export class FixtureTestKitchen implements TestKitchenClient {
  private log: EffectLog;
  private funnelGen: FunnelGenerator = new FunnelGenerator();

  constructor(log: EffectLog) {
    this.log = log;
  }

  getInstrument(name: string): Instrument {
    return new FixtureInstrument(this.log, name, this.funnelGen);
  }

  submitExperimentExposure(experimentName: string, groupName: string, subjectId: string): void {
    const row: Row = {};
    row['name'] = 'experimentExposure';
    row['experiment'] = experimentName;
    row['group'] = groupName;
    row['subjectId'] = subjectId;
    this.log.emit(row);
  }
}

export class FixtureDialogs implements DialogHost {
  private current: ShownDialog | null = null;

  shown(): ShownDialog | null {
    return this.current;
  }

  show(dialog: ShownDialog): void {
    this.current = dialog;
  }

  dismiss(dialog: ShownDialog): void {
    if (this.current === dialog) {
      this.current = null;
    }
  }
}

export class ExternalActivity implements HostedActivity {
  private name: string;
  private host: FixtureActivities;
  private resumed: boolean = true;

  constructor(name: string, host: FixtureActivities) {
    this.name = name;
    this.host = host;
  }

  activityName(): string {
    return this.name;
  }

  isResumed(): boolean {
    return this.resumed;
  }

  isFinishing(): boolean {
    return false;
  }

  isChangingConfigurations(): boolean {
    return false;
  }

  onBackPressed(): void {
    this.host.finish(this, 0, {});
  }

  onResume(): void {
    this.resumed = true;
  }

  onPause(): void {
    this.resumed = false;
  }

  onDestroy(): void {}
}

export class FixtureActivities implements ActivityHost {
  private log: EffectLog;
  private stack: HostedActivity[] = [];

  constructor(log: EffectLog) {
    this.log = log;
  }

  top(): HostedActivity | null {
    return this.stack.length > 0 ? this.stack[this.stack.length - 1] : null;
  }

  launch(activity: HostedActivity): void {
    const prev = this.top();
    if (prev !== null) {
      prev.onPause();
    }
    this.stack.push(activity);
    activity.onResume();
  }

  startActivity(activityName: string, extras: Extras): void {
    const row: Row = {};
    row['name'] = 'startActivity';
    row['activity'] = activityName;
    row['extras'] = extras;
    this.log.emit(row);
    const prev = this.top();
    if (prev !== null) {
      prev.onPause();
    }
    this.stack.push(new ExternalActivity(activityName, this));
  }

  startHostedActivity(activity: HostedActivity, extras: Extras): void {
    const row: Row = {};
    row['name'] = 'startActivity';
    row['activity'] = activity.activityName();
    row['extras'] = extras;
    this.log.emit(row);
    const prev = this.top();
    if (prev !== null) {
      prev.onPause();
    }
    this.stack.push(activity);
    activity.onResume();
  }

  finish(activity: HostedActivity, resultCode: number = 0, data: Extras = {}): void {
    const index = this.stack.indexOf(activity);
    if (index < 0) {
      return;
    }
    const wasTop = index === this.stack.length - 1;
    activity.onPause();
    const row: Row = {};
    row['name'] = 'finishActivity';
    row['activity'] = activity.activityName();
    row['resultCode'] = resultCode;
    row['data'] = data;
    this.log.emit(row);
    this.stack.splice(index, 1);
    activity.onDestroy();
    if (wasTop) {
      const nextTop = this.top();
      if (nextTop !== null) {
        nextTop.onResume();
      }
    }
  }

  pauseTop(): void {
    const t = this.top();
    if (t !== null) {
      t.onPause();
    }
  }

  resumeTop(): void {
    const t = this.top();
    if (t !== null) {
      t.onResume();
    }
  }

  recreateTop(): void {
    const t = this.top();
    if (t !== null) {
      t.onPause();
      t.onDestroy();
    }
  }
}

export class FixtureUi implements PlatformUi {
  private log: EffectLog;
  private pendingAction: Task | null = null;

  constructor(log: EffectLog) {
    this.log = log;
  }

  visitInExternalBrowser(uri: string): void {
    const row: Row = {};
    row['name'] = 'externalBrowser';
    row['uri'] = uri;
    this.log.emit(row);
  }

  showMessage(message: string, actionLabel?: string | null, onAction?: Task | null): void {
    this.pendingAction = onAction !== undefined ? onAction : null;
    const row: Row = {};
    row['name'] = 'snackbar';
    row['message'] = message;
    row['actionLabel'] = actionLabel !== undefined ? actionLabel : null;
    this.log.emit(row);
  }

  tapSnackbarAction(): void {
    const action = this.pendingAction;
    this.pendingAction = null;
    if (action !== null) {
      action();
    }
  }
}
