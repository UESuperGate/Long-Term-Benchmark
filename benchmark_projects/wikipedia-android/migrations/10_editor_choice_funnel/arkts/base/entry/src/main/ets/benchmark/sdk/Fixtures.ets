/*
 * Fixture-backed implementations of the sdk/Sdk leaves. They record every request and platform call in the effect log.
 * Do not change this file.
 */
import {
  AccountSession, ActivityHost, apiException, Callback, Cancellable, DialogHost, EditResponse, EventPlatformClient,
  Extras, HostedActivity, Instrument, MainScheduler, PageResponse, PageSummaryResponse, PlatformUi, PrefsIo,
  RemoteConfigStore, ResultCallback, SectionModel, SectionTextResponse, ShownDialog, Task, TestKitchenClient, WikiService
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

function num(json: Record<string, Object>, key: string, fallback: number): number {
  const v = json[key];
  return typeof v === 'number' ? v : fallback;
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
      for (const task of this.tasks) {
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
  private account: FixtureAccount;
  private server: Record<string, Object>;
  private pages: Record<string, Object>;
  private deferred: string[];
  private failSummaryCalls: number[];
  private editResponses: Object[];
  private pending: PendingResponse[] = [];
  private summaryIndex: Map<string, number> = new Map<string, number>();
  private summaryCalls: number = 0;
  private editCalls: number = 0;

  constructor(given: Record<string, Object>, log: EffectLog, clock: FixtureClock, account: FixtureAccount) {
    this.log = log;
    this.clock = clock;
    this.account = account;
    this.server = obj(given['server']) ?? {};
    this.pages = obj(this.server['pages']) ?? {};
    this.deferred = arr(this.server['deferred']) as string[];
    this.failSummaryCalls = arr(this.server['failSummaryCalls']) as number[];
    this.editResponses = arr(this.server['editResponses']);
  }

  private userEditCount(): number | null {
    const count = this.server['userEditCount'];
    return this.account.isLoggedIn() && typeof count === 'number' ? count : null;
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

  getPage(title: string, callback: Callback<PageResponse>): void {
    const row: Row = { 'name': 'request', 'api': 'page', 'title': title };
    this.log.emit(row);
    const page = obj(this.pages[title]);
    this.deliver('page', () => {
      if (page === null) {
        callback(null, apiException('missingtitle'));
        return;
      }
      const raw = page['sections'];
      const sections: SectionModel[] = Array.isArray(raw)
        ? (raw as Record<string, Object>[]).map((s: Record<string, Object>) => new SectionModel(num(s, 'id', 0), str(s, 'anchor', '')))
        : [new SectionModel(0, '')];
      callback(new PageResponse(title, num(page, 'revision', 1), bool(page, 'isArticle', true),
        bool(page, 'descriptionEditable', true), sections, this.userEditCount()), null);
    });
  }

  getPageSummary(title: string, forceNetwork: boolean, callback: Callback<PageSummaryResponse>): void {
    const row: Row = { 'name': 'request', 'api': 'summary', 'title': title };
    this.log.emit(row);
    this.summaryCalls++;
    const call = this.summaryCalls;
    const page = obj(this.pages[title]);
    const revisions = page !== null ? arr(page['summaryRevisions']) as number[] : [];
    const index = this.summaryIndex.get(title) ?? 0;
    this.summaryIndex.set(title, index + 1);
    this.deliver('summary', () => {
      if (this.failSummaryCalls.includes(call)) {
        callback(null, apiException('summary request failed'));
      } else if (page === null) {
        callback(null, apiException('missingtitle'));
      } else {
        const revision = revisions.length > 0 ? revisions[Math.min(index, revisions.length - 1)] : num(page, 'revision', 1);
        callback(new PageSummaryResponse(title, revision), null);
      }
    });
  }

  getWikiTextForSectionWithInfo(title: string, section: number | null, callback: Callback<SectionTextResponse>): void {
    const row: Row = { 'name': 'request', 'api': 'sectionText', 'title': title, 'section': section };
    this.log.emit(row);
    const page = obj(this.pages[title]);
    this.deliver('sectionText', () => {
      if (page === null || bool(page, 'failSectionText', false)) {
        callback(null, apiException('section text request failed'));
        return;
      }
      const editError = page['editError'];
      callback(new SectionTextResponse(title, num(page, 'revision', 1), str(page, 'wikitext', `Text of ${title}`),
        this.userEditCount(), typeof editError === 'string' ? editError : null), null);
    });
  }

  postEditSubmit(title: string, section: string | null, summary: string, text: string, baseRevId: number,
    callback: Callback<EditResponse>): void {
    const row: Row = { 'name': 'request', 'api': 'edit', 'title': title, 'section': section, 'baseRevId': baseRevId, 'text': text };
    this.log.emit(row);
    let response: Record<string, Object>;
    if (this.editResponses.length === 0) {
      const success: Record<string, Object> = { 'result': 'Success', 'newRevId': baseRevId + 1 };
      response = success;
    } else {
      response = obj(this.editResponses[Math.min(this.editCalls, this.editResponses.length - 1)]) ?? {};
    }
    this.editCalls++;
    this.deliver('edit', () => {
      const result = str(response, 'result', '');
      if (result === 'Success') {
        callback(new EditResponse(true, num(response, 'newRevId', 0), null, null), null);
      } else if (result === 'NetworkError') {
        callback(null, apiException('network error'));
      } else {
        callback(new EditResponse(false, 0, str(response, 'code', ''), str(response, 'info', '')), null);
      }
    });
  }
}

export class FixturePrefs implements PrefsIo {
  values: Record<string, Object>;

  constructor(given: Record<string, Object>) {
    const prefs = obj(given['prefs']) ?? {};
    this.values = JSON.parse(JSON.stringify(prefs)) as Record<string, Object>;
  }

  has(key: string): boolean {
    return this.values[key] !== undefined;
  }

  getInt(key: string, defaultValue: number): number {
    return num(this.values, key, defaultValue);
  }

  setInt(key: string, value: number): void {
    this.values[key] = value;
  }

  getBoolean(key: string, defaultValue: boolean): boolean {
    return bool(this.values, key, defaultValue);
  }

  setBoolean(key: string, value: boolean): void {
    this.values[key] = value;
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

class FixtureInstrument implements Instrument {
  private log: EffectLog;
  private name: string;

  constructor(log: EffectLog, name: string) {
    this.log = log;
    this.name = name;
  }

  submitInteraction(action: string, actionSource?: string | null, elementId?: string | null,
    actionContext?: Record<string, Object> | null): void {
    const row: Row = {
      'name': 'interaction', 'instrument': this.name, 'action': action, 'actionSource': actionSource ?? null,
      'elementId': elementId ?? null, 'actionContext': actionContext ?? null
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

export class FixtureEventPlatform implements EventPlatformClient {
  private log: EffectLog;

  constructor(log: EffectLog) {
    this.log = log;
  }

  submit(stream: string, body: Record<string, Object | null>): void {
    const row: Row = { 'name': 'event', 'stream': stream, 'body': JSON.parse(JSON.stringify(body)) as Object };
    this.log.emit(row);
  }
}

export class FixtureAccount implements AccountSession {
  private loggedIn: boolean;
  private temporary: boolean;
  private userId: number;

  constructor(given: Record<string, Object>) {
    const account = obj(given['account']) ?? {};
    this.loggedIn = bool(account, 'loggedIn', false);
    this.temporary = bool(account, 'temporary', false);
    this.userId = num(account, 'userId', 0);
  }

  isLoggedIn(): boolean {
    return this.loggedIn;
  }

  isTemporaryAccount(): boolean {
    return this.temporary;
  }

  userIdForWiki(authority: string): number {
    return this.userId;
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

/** An ability the slice does not port; back closes it. */
class ExternalActivity implements HostedActivity {
  private name: string;
  private host: FixtureActivities;

  constructor(name: string, host: FixtureActivities) {
    this.name = name;
    this.host = host;
  }

  activityName(): string {
    return this.name;
  }

  onBackPressed(): void {
    const data: Extras = {};
    this.host.finish(this, 0, data);
  }
}

class StackEntry {
  activity: HostedActivity;
  onResult: ResultCallback | null;

  constructor(activity: HostedActivity, onResult: ResultCallback | null) {
    this.activity = activity;
    this.onResult = onResult;
  }
}

export class FixtureActivities implements ActivityHost {
  private log: EffectLog;
  private stack: StackEntry[] = [];

  constructor(log: EffectLog) {
    this.log = log;
  }

  top(): HostedActivity | null {
    return this.stack.length > 0 ? this.stack[this.stack.length - 1].activity : null;
  }

  launch(activity: HostedActivity): void {
    this.stack.push(new StackEntry(activity, null));
  }

  startActivity(activityName: string, extras: Extras): void {
    const row: Row = { 'name': 'startActivity', 'activity': activityName, 'extras': extras };
    this.log.emit(row);
    this.stack.push(new StackEntry(new ExternalActivity(activityName, this), null));
  }

  startActivityForResult(activity: HostedActivity, extras: Extras, onResult: ResultCallback): void {
    const row: Row = { 'name': 'startActivity', 'activity': activity.activityName(), 'extras': extras };
    this.log.emit(row);
    this.stack.push(new StackEntry(activity, onResult));
  }

  finish(activity: HostedActivity, resultCode: number, data: Extras): void {
    const index = this.stack.findIndex((e: StackEntry) => e.activity === activity);
    if (index < 0) {
      return;
    }
    const row: Row = { 'name': 'finishActivity', 'activity': activity.activityName(), 'resultCode': resultCode, 'data': data };
    this.log.emit(row);
    const entry = this.stack.splice(index, 1)[0];
    if (entry.onResult !== null) {
      entry.onResult(resultCode, data);
    }
  }
}

export class FixtureUi implements PlatformUi {
  private log: EffectLog;

  constructor(log: EffectLog) {
    this.log = log;
  }

  visitInExternalBrowser(uri: string): void {
    const row: Row = { 'name': 'externalBrowser', 'uri': uri };
    this.log.emit(row);
  }

  showMessage(message: string): void {
    const row: Row = { 'name': 'snackbar', 'message': message };
    this.log.emit(row);
  }
}
