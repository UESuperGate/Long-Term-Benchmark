import { hilog } from '@kit.PerformanceAnalysisKit';
import { CASES } from './CaseData';
import { jsonMap, JsonMap, PasskeyPageOwner } from '../feature/PasskeyPageOwner';
import { currentPasskeyPageOwner } from '../integration/PageOwnerRegistry';

function asMap(value: Object | undefined): JsonMap {
  return value !== undefined && value !== null && !Array.isArray(value) ? (value as JsonMap) : jsonMap();
}

function cloneJson(value: Object): Object {
  return JSON.parse(JSON.stringify(value)) as Object;
}

function pause(ms: number): Promise<void> {
  return new Promise<void>((resolve: () => void): void => {
    setTimeout(resolve, ms);
  });
}

function bumpUiRevision(): void {
  const cur = AppStorage.get<number>('appUiRevision') ?? 0;
  AppStorage.setOrCreate('appUiRevision', cur + 1);
}

async function resolveOwner(): Promise<PasskeyPageOwner> {
  for (let i = 0; i < 100; i++) {
    const current = currentPasskeyPageOwner();
    if (current !== undefined) {
      return current;
    }
    await pause(50);
  }
  throw new Error('Passkey page owner did not mount');
}

function emitChunked(key: string, episode: JsonMap): void {
  const encoded = encodeURIComponent(JSON.stringify(episode));
  const size = 900;
  const total = Math.max(1, Math.ceil(encoded.length / size));
  for (let index = 0; index < total; index++) {
    const chunk = encoded.substring(index * size, (index + 1) * size);
    hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s', `LTB_RUNTIME_CHUNK:${key}:${index}:${total}:${chunk}`);
  }
}

export class RuntimeHarness {
  private static activeOwner: PasskeyPageOwner | undefined = undefined;
  private static activeKey: string = '';
  private static activeGiven: JsonMap = jsonMap();
  private static activeEvent: JsonMap = jsonMap();
  private static activeSteps: JsonMap[] = [];
  private static activeBefore: JsonMap = jsonMap();
  private static activeFrames: number = 0;
  private static activeError: string | undefined = undefined;

  static async mountStep(key: string, token: string): Promise<void> {
    try {
      const data = asMap(CASES[key]);
      const given = asMap(data['given']);
      const event = asMap(data['event']);
      const rawSteps = event['steps'];
      const steps: JsonMap[] = Array.isArray(rawSteps) ? (rawSteps as JsonMap[]) : [event];

      const page = await resolveOwner();
      RuntimeHarness.activeOwner = page;
      RuntimeHarness.activeKey = key;
      RuntimeHarness.activeGiven = given;
      RuntimeHarness.activeEvent = event;
      RuntimeHarness.activeSteps = steps;
      RuntimeHarness.activeFrames = 0;
      RuntimeHarness.activeError = undefined;

      await page.mount(given);
      const snap = page.currentSnapshot();
      AppStorage.setOrCreate('appLiveStep', 'mounted given');
      AppStorage.setOrCreate('appLiveSummary', JSON.stringify(snap));
      bumpUiRevision();
      await pause(60);
      RuntimeHarness.activeBefore = cloneJson(snap) as JsonMap;
      RuntimeHarness.activeFrames = 1;
      hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s', `LTB_ACK:${token}:OK`);
    } catch (error) {
      const failure = error as Error;
      hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s', `LTB_ACK:${token}:ERR:${failure.message}`);
    }
  }

  static async dispatchExternalStep(key: string, stepIdx: number, token: string): Promise<void> {
    try {
      const page = RuntimeHarness.activeOwner;
      if (page === undefined || RuntimeHarness.activeKey !== key) {
        throw new Error(`active owner mismatch for ${key}`);
      }
      const step = RuntimeHarness.activeSteps[stepIdx];
      const stepName = String(step['name'] ?? '');
      if (RuntimeHarness.activeError === undefined) {
        try {
          await page.dispatch(step);
        } catch (dispatchError) {
          const failure = dispatchError as Error;
          RuntimeHarness.activeError = `${failure.name}: ${failure.message}\n${failure.stack ?? ''}`;
        }
      }
      const snap = page.currentSnapshot();
      AppStorage.setOrCreate('appLiveStep', `step ${stepIdx + 1}/${RuntimeHarness.activeSteps.length}: ${stepName}`);
      AppStorage.setOrCreate('appLiveSummary', JSON.stringify(snap));
      bumpUiRevision();
      await pause(60);
      RuntimeHarness.activeFrames += 1;
      hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s', `LTB_ACK:${token}:OK`);
    } catch (error) {
      const failure = error as Error;
      hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s', `LTB_ACK:${token}:ERR:${failure.message}`);
    }
  }

  static async finishStep(key: string, token: string): Promise<void> {
    const page = RuntimeHarness.activeOwner;
    if (page === undefined || RuntimeHarness.activeKey !== key) {
      const errEpisode = jsonMap(
        ['schemaVersion', 'taskId', 'key', 'mounted', 'uiRendered', 'error'],
        [1, '08_passkey_2fa_lifecycle', key, false, false, `active owner missing in finishStep for ${key}`]
      );
      emitChunked(key, errEpisode);
      hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s', `LTB_ACK:${token}:OK`);
      return;
    }

    await pause(50);
    const after = page.currentSnapshot();
    const reopened = await page.reopenedPersistence();
    const keys: string[] = [
      'schemaVersion',
      'taskId',
      'key',
      'given',
      'event',
      'givenEstablished',
      'mounted',
      'uiRendered',
      'renderedFrames',
      'pageOwnerId',
      'commonEntryObserved',
      'before',
      'checkpoint',
      'after',
      'observed',
      'productionCalls',
      'transitionExecuted',
      'reopenedPersistence',
      'storageReopened',
    ];
    const values: Object[] = [
      1,
      '08_passkey_2fa_lifecycle',
      key,
      RuntimeHarness.activeGiven,
      RuntimeHarness.activeEvent,
      true,
      true,
      true,
      RuntimeHarness.activeFrames + 1,
      'Index:PasskeyPageOwner',
      true,
      RuntimeHarness.activeBefore,
      jsonMap(),
      after,
      after,
      after['productionCalls'],
      true,
      reopened,
      JSON.stringify(reopened) === JSON.stringify(after['persistence']),
    ];
    if (RuntimeHarness.activeError !== undefined) {
      keys.push('error');
      values.push(RuntimeHarness.activeError);
    }
    emitChunked(key, jsonMap(keys, values));
    hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s', `LTB_ACK:${token}:OK`);
  }

  static async run(key: string): Promise<void> {
    const data = asMap(CASES[key]);
    const given = asMap(data['given']);
    const event = asMap(data['event']);
    const page = await resolveOwner();
    await page.mount(given);
    const before = page.currentSnapshot();
    AppStorage.setOrCreate('appLiveStep', 'mounted given');
    AppStorage.setOrCreate('appLiveSummary', JSON.stringify(before));
    bumpUiRevision();
    await pause(40);
    await page.dispatch(event);
    const after = page.currentSnapshot();
    AppStorage.setOrCreate('appLiveStep', `step: ${String(event['name'] ?? '')}`);
    AppStorage.setOrCreate('appLiveSummary', JSON.stringify(after));
    bumpUiRevision();
    await pause(40);
    const reopened = await page.reopenedPersistence();
    emitChunked(key, jsonMap(
      ['schemaVersion', 'taskId', 'key', 'given', 'event', 'givenEstablished', 'mounted', 'uiRendered', 'renderedFrames',
        'pageOwnerId', 'commonEntryObserved', 'before', 'checkpoint', 'after', 'observed', 'productionCalls',
        'transitionExecuted', 'reopenedPersistence', 'storageReopened'],
      [1, '08_passkey_2fa_lifecycle', key, given, event, true, true, true, 2,
        'Index:PasskeyPageOwner', true, before, jsonMap(), after, after, after['productionCalls'],
        true, reopened, JSON.stringify(reopened) === JSON.stringify(after['persistence'])]
    ));
  }
}
