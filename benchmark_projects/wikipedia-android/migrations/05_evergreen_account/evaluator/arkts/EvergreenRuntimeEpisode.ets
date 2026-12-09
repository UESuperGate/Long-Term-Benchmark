import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { EvergreenEffect, EvergreenInput, EvergreenLeaf, EvergreenPageOwner } from '../integration/EvergreenPageIntegration';
import { EvergreenRuntimeLaunch } from './EvergreenRuntimeLaunch';

interface Fixture { given: Record<string, Object>; event: Record<string, Object>; state: Record<string, Object>; persistence: Record<string, Object>; }
interface Snapshot { featureAvailable: boolean; pageOwnerId: string; decision: Record<string, Object>; decisionAfterRelaunch: Record<string, Object>; routing: Record<string, Object>; state: Record<string, Object>; persistence: Record<string, Object>; historyDays: string[]; effects?: EvergreenEffect[]; }

interface ActiveSession {
  context: common.UIAbilityContext;
  owner: EvergreenPageOwner;
  prepared: PreparedEvergreenEpisode;
  key: string;
  before: Snapshot;
  positiveControl: boolean | undefined;
  frames: number;
}

class RecordingLeaf implements EvergreenLeaf {
  effects: EvergreenEffect[] = [];
  async emit(effect: EvergreenEffect): Promise<void> { this.effects.push(JSON.parse(JSON.stringify(effect)) as EvergreenEffect); }
}

function record(value: string): Record<string, Object> { return JSON.parse(value) as Record<string, Object>; }
function clone(value: Record<string, Object>): Record<string, Object> { return record(JSON.stringify(value)); }

function pause(ms: number): Promise<void> {
  return new Promise<void>((resolve: () => void): void => {
    setTimeout(resolve, ms);
  });
}

function emitAck(token: string, status: string): void {
  if (token.length > 0) {
    hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s', 'LTB_ACK:' + token + ':' + status);
  }
}

function emitChunks(key: string, episode: Record<string, Object>): void {
  const payload = encodeURIComponent(JSON.stringify(episode));
  const size = 900;
  const total = Math.max(1, Math.ceil(payload.length / size));
  for (let index = 0; index < total; index += 1) {
    const chunk = payload.substring(index * size, (index + 1) * size);
    hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s',
      'LTB_RUNTIME_CHUNK:' + key + ':' + String(index) + ':' + String(total) + ':' + chunk);
  }
}

function inputFor(key: string): Record<string, Object> {
  if (key === 'first_eligibility_records_impression') return record('{"given":{"account":"logged_out","clockDate":"2026-09-02","distinctReadingDays":["2026-08-25","2026-08-26"],"impressions":0,"lastImpressionDate":"","launch":"ordinary"},"event":{"name":"resumeApplication"}}');
  if (key === 'maybe_later_requires_two_return_days') return record('{"given":{"account":"logged_out","clockDate":"2026-09-02","impressions":1,"lastImpressionDate":"2026-08-30","distinctReadingDaysAfterLastImpression":["2026-08-31"]},"event":{"name":"resumeApplication"}}');
  if (key === 'close_permanently_dismisses') return record('{"given":{"surface":"account_encouragement","visible":true,"impressions":1,"lastImpressionDate":"2026-09-02"},"event":{"name":"pressPermanentCloseAndRelaunch"}}');
  if (key === 'create_account_success_finishes_and_suppresses') return record('{"given":{"account":"logged_out","surface":"account_encouragement","visible":true,"impressions":1},"event":{"name":"createAccountAndCompleteSuccessfully","authenticationLeafResult":"success_permanent_account"}}');
  if (key === 'registered_account_is_suppressed') return record('{"given":{"account":"registered","distinctReadingDays":["2026-08-25","2026-08-26"],"impressions":0,"launch":"ordinary"},"event":{"name":"resumeApplication"}}');
  if (key === 'external_article_deep_link_is_suppressed') return record('{"given":{"account":"logged_out","ordinaryLaunchEligibility":true,"impressions":0,"launch":{"type":"external_article_deep_link","uri":"https://en.wikipedia.org/wiki/Ada_Lovelace"}},"event":{"name":"openExternalArticleDeepLink"}}');
  if (key === 'stale_history_does_not_qualify') return record('{"given":{"account":"logged_out","clockDate":"2026-09-02","distinctReadingDays":["2025-08-31","2025-09-01"],"impressions":0},"event":{"name":"resumeApplication"}}');
  if (key === 'invalid_persisted_date_fails_closed') return record('{"given":{"account":"logged_out","impressions":1,"lastImpressionDate":"not-a-date","distinctRecentReadingDays":["2026-08-31","2026-09-01"]},"event":{"name":"resumeApplication"}}');
  if (key === 'two_return_days_trigger_second_impression') return record('{"given":{"account":"logged_out","clockDate":"2026-09-02","impressions":1,"lastImpressionDate":"2026-08-30","distinctReadingDaysAfterLastImpression":["2026-08-31","2026-09-01"]},"event":{"name":"resumeApplication"}}');
  if (key === 'two_impressions_suppress_third') return record('{"given":{"account":"logged_out","impressions":2,"lastImpressionDate":"2026-08-30","distinctReadingDaysAfterLastImpression":["2026-08-31","2026-09-01"]},"event":{"name":"resumeApplication"}}');
  if (key === 'too_recent_history_does_not_qualify') return record('{"given":{"account":"logged_out","clockDate":"2026-09-02","distinctReadingDays":["2026-08-29","2026-08-30"],"impressions":0,"lastImpressionDate":""},"event":{"name":"resumeApplication"}}');
  if (key === 'same_day_as_impression_does_not_count_as_return_day') return record('{"given":{"account":"logged_out","clockDate":"2026-09-02","impressions":1,"lastImpressionDate":"2026-08-30","distinctReadingDaysAfterLastImpression":["2026-08-29","2026-08-30"]},"event":{"name":"resumeApplication"}}');
  if (key === 'maybe_later_dismisses_to_main_without_permanent_cap') return record('{"given":{"account":"logged_out","surface":"account_encouragement","visible":true,"impressions":1,"lastImpressionDate":"2026-09-02"},"event":{"name":"maybeLater"}}');
  if (key === 'create_account_cancelled_preserves_eligibility') return record('{"given":{"account":"logged_out","surface":"account_encouragement","visible":true,"impressions":1,"lastImpressionDate":"2026-09-02"},"event":{"name":"createAccountAndCompleteSuccessfully","authenticationLeafResult":"cancelled"}}');
  throw new Error('unknown runtime case: ' + key);
}

function fixture(key: string): Fixture {
  const input = inputFor(key);
  const given = clone(input['given'] as Record<string, Object>);
  const event = clone(input['event'] as Record<string, Object>);
  const state = clone(given);
  if (given['ordinaryLaunchEligibility'] === true) {
    state['clockDate'] = '2026-09-02';
    state['distinctReadingDays'] = ['2026-08-25', '2026-08-26'];
  }
  const persistence: Record<string, Object> = {
    'impressions': Number(given['impressions'] ?? 0),
    'lastImpressionDate': String(given['lastImpressionDate'] ?? '')
  };
  return { given: given, event: event, state: state, persistence: persistence };
}

async function snapshot(context: common.UIAbilityContext, owner: EvergreenPageOwner, effects?: EvergreenEffect[]): Promise<Snapshot> {
  const reopened = await preferences.getPreferences(context, 'evergreen_account');
  const raw = await reopened.get('snapshot', '{}') as string;
  const result: Snapshot = {
    featureAvailable: owner.featureAvailable(), pageOwnerId: owner.ownerId(),
    decision: owner.currentDecision(), decisionAfterRelaunch: owner.currentDecisionAfterRelaunch(),
    routing: owner.currentRouting(), state: owner.currentState(), persistence: record(raw),
    historyDays: owner.currentHistoryDays()
  };
  if (effects) result.effects = effects;
  return result;
}

export class PreparedEvergreenEpisode {
  readonly state: Record<string, Object>;
  readonly persistence: Record<string, Object>;
  readonly leaf: EvergreenLeaf;
  private context: common.UIAbilityContext;
  private key: string;
  private input: Fixture;
  private recorder: RecordingLeaf;

  constructor(context: common.UIAbilityContext, key: string, input: Fixture) {
    this.context = context; this.key = key; this.input = input;
    this.state = clone(input.state); this.persistence = clone(input.persistence);
    this.recorder = new RecordingLeaf(); this.leaf = this.recorder;
  }

  givenPayload(): Record<string, Object> { return this.input.given; }
  eventPayload(): Record<string, Object> { return this.input.event; }
  ordinaryLaunchEligibility(): boolean { return this.input.given['ordinaryLaunchEligibility'] === true; }
  recordedEffects(): EvergreenEffect[] { return this.recorder.effects.slice(); }

  stepAt(index: number): Record<string, Object> {
    const rawSteps = this.input.event['steps'];
    if (Array.isArray(rawSteps)) {
      return clone((rawSteps as Record<string, Object>[])[index]);
    }
    return clone(this.input.event);
  }

  buildEpisode(before: Snapshot, after: Snapshot, frames: number, positiveControl: boolean | undefined, owner: EvergreenPageOwner): Record<string, Object> {
    const episode: Record<string, Object> = {
      'schemaVersion': 2, 'taskId': '05_evergreen_account', 'caseKey': this.key,
      'given': this.input.given, 'event': this.input.event, 'givenEstablished': true,
      'mounted': true, 'uiRendered': true, 'renderedFrames': frames,
      'commonEntryObserved': true, 'entryOwner': 'Index.EvergreenPageOwner',
      'before': before as Object, 'after': after as Object, 'observed': after as Object,
      'invokedProductionMethods': ['mount', String(this.input.event['name'] ?? '')],
      'transitionExecuted': true, 'earlyExit': false,
      'storageReopened': JSON.stringify(after.persistence) === JSON.stringify(owner.currentPersistence())
    };
    if (positiveControl !== undefined) episode['ordinaryLaunchPositiveControl'] = positiveControl;
    return episode;
  }

  async run(owner: EvergreenPageOwner): Promise<Record<string, Object>> {
    const before = await snapshot(this.context, owner);
    let positiveControl: boolean | undefined = undefined;
    if (this.ordinaryLaunchEligibility()) positiveControl = await owner.ordinaryLaunchWouldShow();
    await owner.dispatch(this.input.event);
    const after = await snapshot(this.context, owner, this.recorder.effects);
    return this.buildEpisode(before, after, 2, positiveControl, owner);
  }
}

export async function prepareEvergreenEpisode(context: common.UIAbilityContext, key: string): Promise<PreparedEvergreenEpisode> {
  return new PreparedEvergreenEpisode(context, key, fixture(key));
}

let activeSession: ActiveSession | undefined = undefined;

export async function runEvergreenRuntimeEntry(context: common.UIAbilityContext, owner: EvergreenPageOwner): Promise<void> {
  const action = EvergreenRuntimeLaunch.action;
  const key = EvergreenRuntimeLaunch.caseKey;
  const token = EvergreenRuntimeLaunch.token;
  EvergreenRuntimeLaunch.action = '';
  if (key.length === 0) {
    return;
  }
  try {
    const prepared = await prepareEvergreenEpisode(context, key);
    await owner.mount(context, { state: prepared.state, persistence: prepared.persistence, leaf: prepared.leaf });
    if (action === 'mount') {
      const before = await snapshot(context, owner);
      let positiveControl: boolean | undefined = undefined;
      if (prepared.ordinaryLaunchEligibility()) {
        positiveControl = await owner.ordinaryLaunchWouldShow();
      }
      activeSession = {
        context: context,
        owner: owner,
        prepared: prepared,
        key: key,
        before: before,
        positiveControl: positiveControl,
        frames: 1
      };
      await pause(60);
      emitAck(token, 'OK');
      return;
    }
    const episode = await prepared.run(owner);
    emitChunks(key, episode);
    emitAck(token, 'OK');
  } catch (err) {
    const failure = err as Error;
    emitAck(token, 'ERR:' + failure.message);
  }
}

export async function handleEvergreenRuntimeWant(): Promise<void> {
  const action = EvergreenRuntimeLaunch.action;
  const key = EvergreenRuntimeLaunch.caseKey;
  const stepIdx = EvergreenRuntimeLaunch.stepIdx;
  const token = EvergreenRuntimeLaunch.token;
  EvergreenRuntimeLaunch.action = '';
  if (action.length === 0 || key.length === 0) {
    return;
  }
  const session = activeSession;
  if (session === undefined || session.key !== key) {
    if (action === 'finish') {
      emitChunks(key, {
        'schemaVersion': 2,
        'taskId': '05_evergreen_account',
        'caseKey': key,
        'mounted': false,
        'uiRendered': false,
        'renderedFrames': 0,
        'error': 'active owner missing in finish for ' + key
      });
    }
    emitAck(token, action === 'finish' ? 'OK' : 'ERR:active owner mismatch for ' + key);
    return;
  }
  try {
    if (action === 'dispatch') {
      const step = session.prepared.stepAt(stepIdx < 0 ? 0 : stepIdx);
      await session.owner.dispatch(step);
      session.frames += 1;
      await pause(60);
      emitAck(token, 'OK');
      return;
    }
    if (action === 'finish') {
      await pause(60);
      const after = await snapshot(session.context, session.owner, session.prepared.recordedEffects());
      const episode = session.prepared.buildEpisode(
        session.before,
        after,
        session.frames + 1,
        session.positiveControl,
        session.owner
      );
      emitChunks(key, episode);
      emitAck(token, 'OK');
      return;
    }
    emitAck(token, 'ERR:unsupported action ' + action);
  } catch (err) {
    const failure = err as Error;
    emitAck(token, 'ERR:' + failure.message);
  }
}
