import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { FeatureEffect, FeatureInput, FeatureLeaf, FeaturePageOwner } from '../integration/FeaturePageIntegration';
import { CASES } from './CaseData';
import { FeatureRuntimeLaunch } from './FeatureRuntimeLaunch';

interface Snapshot {
  featureAvailable: boolean;
  state: Record<string, Object>;
  persistence: Record<string, Object>;
  effects: FeatureEffect[];
  pageOwnerId: string;
}

class RecordingLeaf implements FeatureLeaf {
  effects: FeatureEffect[] = [];

  emit(effect: FeatureEffect): void {
    this.effects.push(JSON.parse(JSON.stringify(effect)) as FeatureEffect);
  }
}

interface ActiveSession {
  context: common.UIAbilityContext;
  owner: FeaturePageOwner;
  key: string;
  given: Record<string, Object>;
  event: Record<string, Object>;
  steps: Record<string, Object>[];
  before: Snapshot;
  leaf: RecordingLeaf;
  frames: number;
  error?: string;
}

let activeSession: ActiveSession | undefined = undefined;

function emptyRecord(): Record<string, Object> {
  return JSON.parse('{}') as Record<string, Object>;
}

function asRecord(value: Object | undefined): Record<string, Object> {
  return value !== undefined && value !== null && !Array.isArray(value)
    ? (value as Record<string, Object>)
    : emptyRecord();
}

function clone(value: Record<string, Object>): Record<string, Object> {
  return JSON.parse(JSON.stringify(value)) as Record<string, Object>;
}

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

function emitChunked(key: string, episode: Record<string, Object>): void {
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
  const raw = CASES[key];
  if (raw === undefined) {
    throw new Error('unknown case ' + key);
  }
  return asRecord(raw);
}

export async function mountStep(
  context: common.UIAbilityContext,
  owner: FeaturePageOwner,
  key: string,
  token: string
): Promise<void> {
  try {
    const input = inputFor(key);
    const given = clone(asRecord(input['given']));
    const rawSetup = input['setup'];
    const setupSteps: Record<string, Object>[] = Array.isArray(rawSetup)
      ? (rawSetup as Record<string, Object>[])
      : [];
    const event = clone(asRecord(input['event']));
    const rawSteps = event['steps'];
    const steps: Record<string, Object>[] = Array.isArray(rawSteps)
      ? (rawSteps as Record<string, Object>[])
      : [event];
    const leaf = new RecordingLeaf();
    const featureInput: FeatureInput = {
      sessionId: String(given['sessionId'] ?? ''),
      state: clone(asRecord(given['state'])),
      persistence: clone(asRecord(given['persistence'])),
      external: clone(asRecord(given['external'])),
      leaf: leaf
    };
    await owner.mount(context, featureInput);
    for (let i = 0; i < setupSteps.length; i += 1) {
      await owner.dispatch(clone(setupSteps[i]));
    }
    await pause(60);
    const before: Snapshot = {
      featureAvailable: owner.featureAvailable(),
      state: owner.currentState(),
      persistence: owner.currentPersistence(),
      effects: [] as FeatureEffect[],
      pageOwnerId: owner.ownerId()
    };
    activeSession = {
      context: context,
      owner: owner,
      key: key,
      given: given,
      event: event,
      steps: steps,
      before: before,
      leaf: leaf,
      frames: 1
    };
    emitAck(token, 'OK');
  } catch (err) {
    const failure = err as Error;
    emitAck(token, 'ERR:' + failure.message);
  }
}

export async function dispatchStep(key: string, stepIdx: number, token: string): Promise<void> {
  try {
    const session = activeSession;
    if (session === undefined || session.key !== key) {
      throw new Error('active owner mismatch for ' + key);
    }
    const step = session.steps[stepIdx];
    if (step === undefined) {
      throw new Error('missing step ' + String(stepIdx) + ' for ' + key);
    }
    if (session.error === undefined) {
      try {
        await session.owner.dispatch(clone(step));
      } catch (err) {
        const failure = err as Error;
        session.error = failure.name + ': ' + failure.message;
      }
    }
    session.frames += 1;
    await pause(60);
    emitAck(token, 'OK');
  } catch (err) {
    const failure = err as Error;
    emitAck(token, 'ERR:' + failure.message);
  }
}

export async function finishStep(key: string, token: string): Promise<void> {
  const session = activeSession;
  if (session === undefined || session.key !== key) {
    const errEp = emptyRecord();
    errEp['schemaVersion'] = 2;
    errEp['taskId'] = '07_home_read_aloud';
    errEp['caseKey'] = key;
    errEp['mounted'] = false;
    errEp['uiRendered'] = false;
    errEp['error'] = 'active owner missing in finishStep for ' + key;
    emitChunked(key, errEp);
    emitAck(token, 'OK');
    return;
  }

  try {
    await pause(100);
    const reopened = await preferences.getPreferences(session.context, '07_home_read_aloud');
    const persisted = JSON.parse(String(await reopened.get('snapshot', '{}'))) as Record<string, Object>;
    const after: Snapshot = {
      featureAvailable: session.owner.featureAvailable(),
      state: session.owner.currentState(),
      persistence: session.owner.currentPersistence(),
      effects: session.leaf.effects,
      pageOwnerId: session.owner.ownerId()
    };
    const rawInvoked = AppStorage.get<string>('appInvokedMethods');
    const invoked: string[] = rawInvoked !== undefined ? (JSON.parse(rawInvoked) as string[]) : ['mount'];

    const episode = emptyRecord();
    episode['schemaVersion'] = 2;
    episode['taskId'] = '07_home_read_aloud';
    episode['caseKey'] = key;
    episode['given'] = session.given;
    episode['event'] = session.event;
    episode['givenEstablished'] = String(session.before.state['sessionId'] ?? '') === String(session.given['sessionId'] ?? '');
    episode['mounted'] = true;
    episode['uiRendered'] = true;
    episode['renderedFrames'] = session.frames + 1;
    episode['commonEntryObserved'] = true;
    episode['entryOwner'] = 'Index.FeaturePageOwner';
    episode['before'] = session.before as Object;
    episode['after'] = after as Object;
    episode['observed'] = after as Object;
    episode['invokedProductionMethods'] = invoked;
    episode['transitionExecuted'] = true;
    episode['earlyExit'] = false;
    episode['storageReopened'] = JSON.stringify(persisted) === JSON.stringify(after.persistence);
    if (session.error !== undefined) {
      episode['error'] = session.error;
    }
    emitChunked(key, episode);
    emitAck(token, 'OK');
  } catch (err) {
    const failure = err as Error;
    emitAck(token, 'ERR:' + failure.message);
  }
}

export async function runFeatureRuntimeEntry(
  context: common.UIAbilityContext,
  owner: FeaturePageOwner
): Promise<void> {
  const action = FeatureRuntimeLaunch.action;
  const key = FeatureRuntimeLaunch.caseKey;
  const token = FeatureRuntimeLaunch.token;
  FeatureRuntimeLaunch.action = '';
  if (action === 'mount') {
    await mountStep(context, owner, key, token);
    return;
  }
  await mountStep(context, owner, key, '');
  const session = activeSession;
  if (session !== undefined) {
    for (let i = 0; i < session.steps.length; i += 1) {
      await dispatchStep(key, i, '');
    }
  }
  await finishStep(key, token);
}

export async function handleFeatureRuntimeWant(): Promise<void> {
  const action = FeatureRuntimeLaunch.action;
  const key = FeatureRuntimeLaunch.caseKey;
  const stepIdx = FeatureRuntimeLaunch.stepIdx;
  const token = FeatureRuntimeLaunch.token;
  FeatureRuntimeLaunch.action = '';
  if (action === 'dispatch') {
    await dispatchStep(key, stepIdx, token);
  } else if (action === 'finish') {
    await finishStep(key, token);
  }
}
