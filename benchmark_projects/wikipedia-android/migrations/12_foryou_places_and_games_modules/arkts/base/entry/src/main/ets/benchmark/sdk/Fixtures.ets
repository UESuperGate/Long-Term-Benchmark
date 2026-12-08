/*
 * Fixture-backed implementations of the sdk/Sdk leaves. They record every request and platform call in the effect log.
 * Do not change this file.
 */
import {
  ActivityHost, apiException, Callback, Cancellable, DailyGameHistoryRecord, DailyGameHistoryStore,
  DateProvider, DialogHost, Extras, FeedPageModel, GameHistoryListener, GeoCoordinate, GeoPageModel,
  HostedActivity, Instrument, LocalDateParts, MainScheduler, OnThisDayEventModel, OnThisDayPageModel,
  OnThisDayResponse, PermissionHost, PlatformUi, PrefsIo, ShownDialog, Task, TestKitchenClient, WikiService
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

function strList(value: Object | undefined | null): string[] {
  const items = arr(value);
  const out: string[] = [];
  for (let i = 0; i < items.length; i++) {
    if (typeof items[i] === 'string') {
      out.push(items[i] as string);
    }
  }
  return out;
}

function numList(value: Object | undefined | null): number[] {
  const items = arr(value);
  const out: number[] = [];
  for (let i = 0; i < items.length; i++) {
    if (typeof items[i] === 'number') {
      out.push(items[i] as number);
    }
  }
  return out;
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
  private geoPages: Record<string, Object>;
  private onThisDay: Record<string, Object>;
  private topicArticles: Record<string, Object>;
  private moreLike: Record<string, Object>;
  private deferred: string[];
  private failGeoSearchCalls: number[];
  private failOnThisDayCalls: number[];
  private pending: PendingResponse[] = [];
  private geoCalls: number = 0;
  private onThisDayCalls: number = 0;

  constructor(given: Record<string, Object>, log: EffectLog, clock: FixtureClock) {
    this.log = log;
    this.clock = clock;
    this.server = obj(given['server']) ?? {};
    this.geoPages = obj(this.server['geoPages']) ?? {};
    this.onThisDay = obj(this.server['onThisDay']) ?? {};
    this.topicArticles = obj(this.server['topicArticles']) ?? {};
    this.moreLike = obj(this.server['moreLike']) ?? {};
    this.deferred = strList(this.server['deferred']);
    this.failGeoSearchCalls = numList(this.server['failGeoSearchCalls']);
    this.failOnThisDayCalls = numList(this.server['failOnThisDayCalls']);
  }

  private deliver(api: string, block: Task): void {
    if (this.deferred.indexOf(api) >= 0) {
      this.pending.push(new PendingResponse(api, block));
    } else {
      this.clock.post(block);
    }
  }

  respond(api: string): void {
    const index = this.pending.findIndex((item: PendingResponse) => item.api === api);
    if (index < 0) {
      throw new Error(`no pending ${api} request`);
    }
    const picked = this.pending.splice(index, 1)[0];
    this.clock.post(picked.block);
  }

  private parseFeedPages(raw: Object[] | null): FeedPageModel[] {
    if (raw === null) {
      return [];
    }
    const out: FeedPageModel[] = [];
    for (let i = 0; i < raw.length; i++) {
      const item = obj(raw[i]);
      if (item === null) {
        continue;
      }
      out.push(new FeedPageModel(
        str(item, 'title', ''),
        optStr(item, 'displayTitle'),
        optStr(item, 'description'),
        optStr(item, 'extract'),
        optStr(item, 'thumbUrl'),
        optStr(item, 'sectionTitle')
      ));
    }
    return out;
  }

  getArticlesByTopic(languageCode: string, topicId: string, limit: number, callback: Callback<FeedPageModel[]>): void {
    const row: Row = {
      'name': 'request',
      'api': 'articlesByTopic',
      'language': languageCode,
      'topic': topicId
    };
    this.log.emit(row);
    this.deliver('articlesByTopic', () => {
      if (bool(this.server, 'failArticlesByTopic', false)) {
        callback(null, apiException('articlesByTopic failed'));
      } else {
        const items = this.topicArticles[topicId] !== undefined ? arr(this.topicArticles[topicId]) : null;
        callback(this.parseFeedPages(items), null);
      }
    });
  }

  searchMoreLike(languageCode: string, term: string, limit: number, callback: Callback<FeedPageModel[]>): void {
    const row: Row = {
      'name': 'request',
      'api': 'moreLike',
      'language': languageCode,
      'term': term
    };
    this.log.emit(row);
    this.deliver('moreLike', () => {
      const items = this.moreLike[term] !== undefined ? arr(this.moreLike[term]) : null;
      callback(this.parseFeedPages(items), null);
    });
  }

  getInfoWithExtractsByPageTitles(languageCode: string, titles: string, callback: Callback<FeedPageModel[]>): void {
    const row: Row = {
      'name': 'request',
      'api': 'pageExtracts',
      'language': languageCode,
      'titles': titles
    };
    this.log.emit(row);
    this.deliver('pageExtracts', () => {
      callback([], null);
    });
  }

  private selectGeoArray(languageCode: string, coordinates: string): Object[] {
    if (coordinates.startsWith('51.5007') && this.geoPages['london'] !== undefined) {
      return arr(this.geoPages['london']);
    }
    if (this.geoPages[languageCode] !== undefined) {
      return arr(this.geoPages[languageCode]);
    }
    if (this.geoPages['default'] !== undefined) {
      return arr(this.geoPages['default']);
    }
    return [];
  }

  getGeoSearchWithExtracts(
    languageCode: string,
    coordinates: string,
    radiusMeters: number,
    limit: number,
    callback: Callback<GeoPageModel[]>
  ): void {
    const row: Row = {
      'name': 'request',
      'api': 'geoSearch',
      'language': languageCode,
      'coordinates': coordinates
    };
    this.log.emit(row);
    this.geoCalls += 1;
    const call = this.geoCalls;
    this.deliver('geoSearch', () => {
      if (bool(this.server, 'failGeoSearch', false) || this.failGeoSearchCalls.indexOf(call) >= 0) {
        callback(null, apiException('geoSearch failed'));
        return;
      }
      const items = this.selectGeoArray(languageCode, coordinates);
      const out: GeoPageModel[] = [];
      for (let i = 0; i < items.length; i++) {
        const item = obj(items[i]);
        if (item === null) {
          continue;
        }
        const lat = optNum(item, 'lat');
        const lon = optNum(item, 'lon');
        const coords: GeoCoordinate[] | null = (lat !== null && lon !== null) ? [new GeoCoordinate(lat, lon)] : null;
        out.push(new GeoPageModel(
          str(item, 'title', ''),
          optStr(item, 'displayTitle'),
          optStr(item, 'description'),
          optStr(item, 'extract'),
          optStr(item, 'thumbUrl'),
          coords
        ));
      }
      callback(out, null);
    });
  }

  getOnThisDay(languageCode: string, month: number, day: number, callback: Callback<OnThisDayResponse>): void {
    const row: Row = {
      'name': 'request',
      'api': 'onThisDay',
      'language': languageCode,
      'month': month,
      'day': day
    };
    this.log.emit(row);
    this.onThisDayCalls += 1;
    const call = this.onThisDayCalls;
    this.deliver('onThisDay', () => {
      if (bool(this.server, 'failOnThisDay', false) || this.failOnThisDayCalls.indexOf(call) >= 0) {
        callback(null, apiException('onThisDay failed'));
        return;
      }
      const raw = this.onThisDay[languageCode] !== undefined
        ? arr(this.onThisDay[languageCode])
        : (this.onThisDay['default'] !== undefined ? arr(this.onThisDay['default']) : []);
      const events: OnThisDayEventModel[] = [];
      for (let i = 0; i < raw.length; i++) {
        const evObj = obj(raw[i]);
        if (evObj === null) {
          continue;
        }
        const rawPages = arr(evObj['pages']);
        const pages: OnThisDayPageModel[] = [];
        for (let j = 0; j < rawPages.length; j++) {
          const pObj = obj(rawPages[j]);
          if (pObj === null) {
            continue;
          }
          pages.push(new OnThisDayPageModel(
            str(pObj, 'apiTitle', ''),
            optStr(pObj, 'displayTitle'),
            optStr(pObj, 'description'),
            optStr(pObj, 'thumbnailUrl')
          ));
        }
        events.push(new OnThisDayEventModel(str(evObj, 'text', ''), num(evObj, 'year', 0), pages));
      }
      callback(new OnThisDayResponse(events), null);
    });
  }
}

class PrefListenerEntry implements Cancellable {
  keys: string[];
  listener: Task;
  private all: PrefListenerEntry[];

  constructor(keys: string[], listener: Task, all: PrefListenerEntry[]) {
    this.keys = keys;
    this.listener = listener;
    this.all = all;
  }

  cancel(): void {
    const idx = this.all.indexOf(this);
    if (idx >= 0) {
      this.all.splice(idx, 1);
    }
  }
}

export class FixturePrefs implements PrefsIo {
  values: Record<string, Object>;
  private listeners: PrefListenerEntry[] = [];

  constructor(given: Record<string, Object>) {
    const raw = obj(given['prefs']) ?? {};
    this.values = JSON.parse(JSON.stringify(raw)) as Record<string, Object>;
  }

  private notifyKey(key: string): void {
    const copy = this.listeners.slice();
    for (let i = 0; i < copy.length; i++) {
      if (copy[i].keys.indexOf(key) >= 0) {
        copy[i].listener();
      }
    }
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
    if (value === null) {
      const next: Record<string, Object> = {};
      const existing = Object.keys(this.values);
      for (let i = 0; i < existing.length; i++) {
        const k = existing[i];
        if (k !== key) {
          next[k] = this.values[k];
        }
      }
      this.values = next;
    } else {
      this.values[key] = value;
    }
    this.notifyKey(key);
  }

  getStringSet(key: string, defaultValue: string[]): string[] {
    const v = this.values[key];
    if (!Array.isArray(v)) {
      return defaultValue.slice();
    }
    return strList(v);
  }

  setStringSet(key: string, value: string[]): void {
    const dedup: string[] = [];
    for (let i = 0; i < value.length; i++) {
      if (dedup.indexOf(value[i]) < 0) {
        dedup.push(value[i]);
      }
    }
    this.values[key] = dedup;
    this.notifyKey(key);
  }

  observeKeys(keys: string[], listener: Task): Cancellable {
    const entry = new PrefListenerEntry(keys, listener, this.listeners);
    this.listeners.push(entry);
    return entry;
  }
}

class PermListenerEntry implements Cancellable {
  listener: Task;
  private all: PermListenerEntry[];

  constructor(listener: Task, all: PermListenerEntry[]) {
    this.listener = listener;
    this.all = all;
  }

  cancel(): void {
    const idx = this.all.indexOf(this);
    if (idx >= 0) {
      this.all.splice(idx, 1);
    }
  }
}

export class FixturePermissions implements PermissionHost {
  private locationGranted: boolean;
  private listeners: PermListenerEntry[] = [];

  constructor(given: Record<string, Object>) {
    this.locationGranted = bool(given, 'locationPermission', false);
  }

  hasLocationPermission(): boolean {
    return this.locationGranted;
  }

  setLocationPermission(granted: boolean): void {
    if (this.locationGranted !== granted) {
      this.locationGranted = granted;
      const copy = this.listeners.slice();
      for (let i = 0; i < copy.length; i++) {
        copy[i].listener();
      }
    }
  }

  observeLocationPermission(listener: Task): Cancellable {
    const entry = new PermListenerEntry(listener, this.listeners);
    this.listeners.push(entry);
    return entry;
  }
}

class GameObserverEntry implements Cancellable {
  gameName: number;
  language: string;
  year: number;
  month: number;
  day: number;
  listener: GameHistoryListener;
  private all: GameObserverEntry[];

  constructor(
    gameName: number,
    language: string,
    year: number,
    month: number,
    day: number,
    listener: GameHistoryListener,
    all: GameObserverEntry[]
  ) {
    this.gameName = gameName;
    this.language = language;
    this.year = year;
    this.month = month;
    this.day = day;
    this.listener = listener;
    this.all = all;
  }

  cancel(): void {
    const idx = this.all.indexOf(this);
    if (idx >= 0) {
      this.all.splice(idx, 1);
    }
  }
}

export class FixtureDailyGameHistoryStore implements DailyGameHistoryStore {
  private records: DailyGameHistoryRecord[] = [];
  private observers: GameObserverEntry[] = [];
  private nextId: number = 1;

  constructor(given: Record<string, Object>) {
    const db = obj(given['db']) ?? {};
    const items = arr(db['dailyGameHistory']);
    for (let i = 0; i < items.length; i++) {
      const item = obj(items[i]);
      if (item === null) {
        continue;
      }
      const id = num(item, 'id', this.nextId);
      if (id >= this.nextId) {
        this.nextId = id + 1;
      }
      this.records.push(new DailyGameHistoryRecord(
        id,
        num(item, 'gameName', 0),
        str(item, 'language', 'en'),
        num(item, 'year', 2026),
        num(item, 'month', 7),
        num(item, 'day', 1),
        num(item, 'score', 0),
        num(item, 'playType', 0),
        optStr(item, 'gameData'),
        num(item, 'status', 0),
        num(item, 'currentQuestionIndex', 0)
      ));
    }
  }

  findGameHistoryByDate(
    gameName: number,
    language: string,
    year: number,
    month: number,
    day: number
  ): DailyGameHistoryRecord | null {
    for (let i = 0; i < this.records.length; i++) {
      const r = this.records[i];
      if (r.gameName === gameName && r.language === language &&
        r.year === year && r.month === month && r.day === day) {
        return r;
      }
    }
    return null;
  }

  observeGameHistoryByDate(
    gameName: number,
    language: string,
    year: number,
    month: number,
    day: number,
    listener: GameHistoryListener
  ): Cancellable {
    const entry = new GameObserverEntry(gameName, language, year, month, day, listener, this.observers);
    this.observers.push(entry);
    listener(this.findGameHistoryByDate(gameName, language, year, month, day));
    return entry;
  }

  getGameHistory(gameName: number, language: string): DailyGameHistoryRecord[] {
    const filtered = this.records.filter(
      (r: DailyGameHistoryRecord) => r.gameName === gameName && r.language === language && r.status === 1
    );
    filtered.sort((a: DailyGameHistoryRecord, b: DailyGameHistoryRecord) => {
      if (a.year !== b.year) return b.year - a.year;
      if (a.month !== b.month) return b.month - a.month;
      return b.day - a.day;
    });
    return filtered;
  }

  getTotalGamesPlayed(gameName: number, language: string): number {
    return this.getGameHistory(gameName, language).length;
  }

  getAverageScore(gameName: number, language: string): number | null {
    const items = this.getGameHistory(gameName, language);
    if (items.length === 0) {
      return null;
    }
    let total = 0;
    for (let i = 0; i < items.length; i++) {
      total += items[i].score;
    }
    return total / items.length;
  }

  upsert(record: DailyGameHistoryRecord): number {
    let idx = -1;
    for (let i = 0; i < this.records.length; i++) {
      const r = this.records[i];
      if ((record.id > 0 && r.id === record.id) ||
        (r.gameName === record.gameName && r.language === record.language &&
          r.year === record.year && r.month === record.month && r.day === record.day)) {
        idx = i;
        break;
      }
    }
    const savedId = idx >= 0 ? this.records[idx].id : (record.id > 0 ? record.id : this.nextId++);
    const saved = new DailyGameHistoryRecord(
      savedId,
      record.gameName,
      record.language,
      record.year,
      record.month,
      record.day,
      record.score,
      record.playType,
      record.gameData,
      record.status,
      record.currentQuestionIndex
    );
    if (idx >= 0) {
      this.records[idx] = saved;
    } else {
      this.records.push(saved);
    }
    const copy = this.observers.slice();
    for (let i = 0; i < copy.length; i++) {
      const obs = copy[i];
      if (obs.gameName === saved.gameName && obs.language === saved.language &&
        obs.year === saved.year && obs.month === saved.month && obs.day === saved.day) {
        obs.listener(saved);
      }
    }
    return saved.id;
  }
}

export class FixtureDateProvider implements DateProvider {
  private current: LocalDateParts;

  constructor(given: Record<string, Object>) {
    const t = obj(given['today']);
    this.current = new LocalDateParts(
      t !== null ? num(t, 'year', 2026) : 2026,
      t !== null ? num(t, 'month', 7) : 7,
      t !== null ? num(t, 'day', 1) : 1
    );
  }

  today(): LocalDateParts {
    return this.current;
  }
}

class FixtureInstrument implements Instrument {
  private log: EffectLog;
  private name: string;

  constructor(log: EffectLog, name: string) {
    this.log = log;
    this.name = name;
  }

  submitInteraction(
    action: string,
    actionSource: string | null = null,
    actionSubtype: string | null = null,
    elementId: string | null = null,
    pageData: Record<string, Object | null> | null = null,
    actionContext: Record<string, Object | null> | null = null
  ): void {
    const row: Row = {
      'name': 'interaction',
      'instrument': this.name,
      'action': action,
      'actionSource': actionSource,
      'actionSubtype': actionSubtype,
      'elementId': elementId,
      'pageData': pageData,
      'actionContext': actionContext
    };
    this.log.emit(row);
  }
}

export class FixtureTestKitchen implements TestKitchenClient {
  private log: EffectLog;

  constructor(log: EffectLog) {
    this.log = log;
  }

  getInstrument(name: string): Instrument {
    return new FixtureInstrument(this.log, name);
  }
}

export class FixtureDialogs implements DialogHost {
  private currentShown: ShownDialog | null = null;

  shown(): ShownDialog | null {
    return this.currentShown;
  }

  show(dialog: ShownDialog): void {
    this.currentShown = dialog;
  }

  dismiss(dialog: ShownDialog): void {
    if (this.currentShown === dialog) {
      this.currentShown = null;
    }
  }
}

export class FixtureActivities implements ActivityHost {
  private log: EffectLog;
  private stack: HostedActivity[] = [];
  private topNamedActivity: string | null = null;
  private lastExtras: Extras | null = null;

  constructor(log: EffectLog) {
    this.log = log;
  }

  top(): HostedActivity | null {
    return this.stack.length > 0 ? this.stack[this.stack.length - 1] : null;
  }

  lastLaunchedExtras(): Extras | null {
    return this.lastExtras;
  }

  currentActivityName(): string | null {
    if (this.topNamedActivity !== null) {
      return this.topNamedActivity;
    }
    const t = this.top();
    return t !== null ? t.activityName() : null;
  }

  launch(activity: HostedActivity): void {
    const prev = this.top();
    if (prev !== null) {
      prev.onPause();
    }
    this.stack.push(activity);
    this.topNamedActivity = null;
    activity.onResume();
  }

  startActivity(activityName: string, extras: Extras = {}): void {
    const prev = this.top();
    if (prev !== null) {
      prev.onPause();
    }
    this.topNamedActivity = activityName;
    const keys = Object.keys(extras);
    this.lastExtras = keys.length === 0 ? null : extras;
    const row: Row = { 'name': 'startActivity', 'activity': activityName };
    if (keys.length > 0) {
      row['extras'] = extras;
    }
    this.log.emit(row);
  }

  startHostedActivity(activity: HostedActivity, extras: Extras = {}): void {
    const prev = this.top();
    if (prev !== null) {
      prev.onPause();
    }
    this.stack.push(activity);
    this.topNamedActivity = null;
    const keys = Object.keys(extras);
    this.lastExtras = keys.length === 0 ? null : extras;
    const row: Row = { 'name': 'startActivity', 'activity': activity.activityName() };
    if (keys.length > 0) {
      row['extras'] = extras;
    }
    this.log.emit(row);
    activity.onResume();
  }

  finish(activity: HostedActivity): void {
    const idx = this.stack.indexOf(activity);
    if (idx >= 0) {
      this.stack.splice(idx, 1);
      this.topNamedActivity = null;
      activity.onDestroy();
      const next = this.top();
      if (next !== null) {
        next.onResume();
      }
    }
  }

  popToRoot(): void {
    this.topNamedActivity = null;
    this.lastExtras = null;
    while (this.stack.length > 1) {
      const popped = this.stack.pop()!;
      popped.onDestroy();
    }
    const root = this.top();
    if (root !== null) {
      root.onResume();
    }
  }
}

export class FixtureUi implements PlatformUi {
  private log: EffectLog;
  private activeAction: Task | null = null;

  constructor(log: EffectLog) {
    this.log = log;
  }

  showMessage(message: string, actionLabel: string | null = null, onAction: Task | null = null): void {
    this.activeAction = onAction;
    const row: Row = {
      'name': 'snackbar',
      'message': message,
      'actionLabel': actionLabel
    };
    this.log.emit(row);
  }

  tapSnackbarAction(): void {
    const action = this.activeAction;
    this.activeAction = null;
    if (action !== null) {
      action();
    }
  }
}
