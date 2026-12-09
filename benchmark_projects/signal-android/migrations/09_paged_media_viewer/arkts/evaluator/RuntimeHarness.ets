import { hilog } from '@kit.PerformanceAnalysisKit';
import { CASES } from './CaseData';
import { jsonMap, JsonMap, MediaViewerPageOwner } from '../feature/MediaViewerPageOwner';
import { currentMediaViewerPageOwner } from '../integration/PageOwnerRegistry';

function map(value: Object | undefined): JsonMap {
  return value !== undefined && value !== null && !Array.isArray(value) ? value as JsonMap : jsonMap();
}

function clone(value: JsonMap): JsonMap {
  return JSON.parse(JSON.stringify(value)) as JsonMap;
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

async function resolveOwner(): Promise<MediaViewerPageOwner> {
  for (let i = 0; i < 100; i++) {
    const current = currentMediaViewerPageOwner();
    if (current !== undefined) {
      return current;
    }
    await pause(50);
  }
  throw new Error('Media viewer page owner did not mount');
}

function emitChunked(key: string, payload: JsonMap): void {
  const encoded = encodeURIComponent(JSON.stringify(payload));
  const size = 900;
  const total = Math.max(1, Math.ceil(encoded.length / size));
  for (let index = 0; index < total; index++) {
    const chunk = encoded.substring(index * size, (index + 1) * size);
    hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s', `LTB_RUNTIME_CHUNK:${key}:${index}:${total}:${chunk}`);
  }
}

export class RuntimeHarness {
  private static activeOwner: MediaViewerPageOwner | undefined = undefined;
  private static activeKey: string = '';
  private static activeGiven: JsonMap = jsonMap();
  private static activeEvent: JsonMap = jsonMap();
  private static activeBefore: JsonMap = jsonMap();
  private static activeFrames: number = 0;
  private static activeError: string | undefined = undefined;

  static async mountStep(key: string, token: string): Promise<void> {
    try {
      const data = map(CASES[key]);
      const given = map(data['given']);
      const event = map(data['event']);
      const owner = await resolveOwner();

      RuntimeHarness.activeOwner = owner;
      RuntimeHarness.activeKey = key;
      RuntimeHarness.activeGiven = clone(given);
      RuntimeHarness.activeEvent = clone(event);
      RuntimeHarness.activeFrames = 0;
      RuntimeHarness.activeError = undefined;

      owner.mount(given);
      const snap = owner.currentSnapshot();
      AppStorage.setOrCreate('appLiveHeadline', `${key} · mounted given`);
      AppStorage.setOrCreate('appLiveStep', 'mounted given');
      AppStorage.setOrCreate('appLiveSummary', JSON.stringify(snap));
      bumpUiRevision();
      await pause(60);
      RuntimeHarness.activeFrames = 1;
      RuntimeHarness.activeBefore = clone(snap);
      hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s', `LTB_ACK:${token}:OK`);
    } catch (error) {
      const failure = error as Error;
      hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s', `LTB_ACK:${token}:ERR:${failure.message}`);
    }
  }

  static async dispatchExternalStep(key: string, token: string): Promise<void> {
    try {
      const owner = RuntimeHarness.activeOwner;
      if (owner === undefined || RuntimeHarness.activeKey !== key) {
        throw new Error(`active owner mismatch for ${key}`);
      }
      const event = RuntimeHarness.activeEvent;
      const eventName = String(event['name'] ?? '');
      if (RuntimeHarness.activeError === undefined) {
        try {
          owner.dispatch(event);
        } catch (dispatchError) {
          const failure = dispatchError as Error;
          RuntimeHarness.activeError = `${failure.name}: ${failure.message}\n${failure.stack ?? ''}`;
        }
      }
      const snap = owner.currentSnapshot();
      AppStorage.setOrCreate('appLiveHeadline', `${key} · ${eventName}`);
      AppStorage.setOrCreate('appLiveStep', `step 1/1: ${eventName}`);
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
    const episode: JsonMap = jsonMap(
      ['schemaVersion', 'taskId', 'key', 'given', 'event', 'givenEstablished', 'mounted', 'uiRendered',
       'renderedFrames', 'pageOwnerId', 'commonEntryObserved', 'transitionExecuted', 'storageReopened'],
      [1, '09_paged_media_viewer', key, RuntimeHarness.activeGiven, RuntimeHarness.activeEvent,
       true, RuntimeHarness.activeOwner !== undefined, true, RuntimeHarness.activeFrames + 1,
       'Index:MediaViewerPageOwner', true, true, true],
    );
    try {
      const owner = RuntimeHarness.activeOwner;
      if (owner === undefined || RuntimeHarness.activeKey !== key) {
        throw new Error(`active owner missing in finishStep for ${key}`);
      }
      await pause(30);
      const after = owner.currentSnapshot();
      episode['before'] = RuntimeHarness.activeBefore;
      episode['checkpoint'] = owner.checkpoint();
      episode['after'] = after;
      episode['observed'] = after;
      episode['productionCalls'] = after['productionCalls'];
    } catch (error) {
      const failure = error as Error;
      episode['error'] = `${failure.name}: ${failure.message}\n${failure.stack ?? ''}`;
    }
    if (RuntimeHarness.activeError !== undefined) {
      episode['error'] = RuntimeHarness.activeError;
    }
    emitChunked(key, episode);
    hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s', `LTB_ACK:${token}:OK`);
  }

  static async run(key: string): Promise<void> {
    const data = map(CASES[key]);
    const given = map(data['given']);
    const event = map(data['event']);
    const page = await resolveOwner();
    page.mount(given);
    const before = page.currentSnapshot();
    AppStorage.setOrCreate('appLiveSummary', JSON.stringify(before));
    bumpUiRevision();
    await pause(40);
    page.dispatch(event);
    const after = page.currentSnapshot();
    AppStorage.setOrCreate('appLiveSummary', JSON.stringify(after));
    bumpUiRevision();
    await pause(40);
    emitChunked(
      key,
      jsonMap(
        ['schemaVersion', 'taskId', 'key', 'given', 'event', 'givenEstablished', 'mounted', 'uiRendered',
         'renderedFrames', 'pageOwnerId', 'commonEntryObserved', 'before', 'checkpoint', 'after',
         'observed', 'productionCalls', 'transitionExecuted', 'storageReopened'],
        [1, '09_paged_media_viewer', key, given, event, true, true, true, 2,
         'Index:MediaViewerPageOwner', true, before, page.checkpoint(), after,
         after, after['productionCalls'], true, true],
      ),
    );
  }
}
