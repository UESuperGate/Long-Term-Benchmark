import { common, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ReadingPageOwner } from '../integration/ReadingPageIntegration';
import {
  PreparedReadingEpisode,
  prepareReadingEpisode,
  ReadingRuntimeEpisode
} from './ReadingRuntimeEpisode';

function pause(ms: number): Promise<void> {
  return new Promise<void>((resolve: () => void): void => {
    setTimeout(resolve, ms);
  });
}

function emitAck(token: string, status: string): void {
  if (token.length > 0) {
    hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s', `LTB_ACK:${token}:${status}`);
  }
}

function emitChunked(key: string, episode: ReadingRuntimeEpisode): void {
  const encoded = encodeURIComponent(JSON.stringify(episode));
  const chunkSize = 900;
  const total = Math.max(1, Math.ceil(encoded.length / chunkSize));
  for (let index = 0; index < total; index += 1) {
    const chunk = encoded.substring(index * chunkSize, (index + 1) * chunkSize);
    hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s',
      `LTB_RUNTIME_CHUNK:${key}:${index}:${total}:${chunk}`);
  }
}

export class ReadingRuntimeLaunch {
  static caseKey: string = '';
  static action: string = '';
  static token: string = '';
  static stepIdx: number = -1;

  private static pageContext?: common.UIAbilityContext;
  private static pageOwner?: ReadingPageOwner;
  private static activeKey: string = '';
  private static activeEpisode?: PreparedReadingEpisode;

  static captureWant(want: Want): void {
    const parameters = want.parameters;
    if (parameters === undefined) {
      return;
    }
    const caseParam = parameters['ltbCase'] ?? parameters['caseKey'];
    if (caseParam !== undefined) {
      ReadingRuntimeLaunch.caseKey = String(caseParam);
    }
    if (parameters['ltbAction'] !== undefined) {
      ReadingRuntimeLaunch.action = String(parameters['ltbAction']);
    } else if (caseParam !== undefined) {
      ReadingRuntimeLaunch.action = 'single';
    }
    if (parameters['ltbStepIdx'] !== undefined) {
      ReadingRuntimeLaunch.stepIdx = parseInt(String(parameters['ltbStepIdx']), 10);
    }
    if (parameters['ltbToken'] !== undefined) {
      ReadingRuntimeLaunch.token = String(parameters['ltbToken']);
    }
  }

  static async onPageAppear(context: common.UIAbilityContext, owner: ReadingPageOwner): Promise<void> {
    ReadingRuntimeLaunch.pageContext = context;
    ReadingRuntimeLaunch.pageOwner = owner;
    const key = ReadingRuntimeLaunch.caseKey;
    if (key.length === 0) {
      return;
    }
    const action = ReadingRuntimeLaunch.action;
    const token = ReadingRuntimeLaunch.token;
    if (action === 'mount') {
      await ReadingRuntimeLaunch.runMount(key, token);
      return;
    }
    const runtime = await prepareReadingEpisode(context, key);
    await owner.mount(context, { clock: runtime.clock, effects: runtime.effects });
    const episode = await runtime.run(owner);
    emitChunked(key, episode);
    console.info('LTB_RUNTIME:' + encodeURIComponent(JSON.stringify(episode)));
    emitAck(token, 'OK');
  }

  static onNewWant(want: Want): void {
    ReadingRuntimeLaunch.captureWant(want);
    const action = ReadingRuntimeLaunch.action;
    const key = ReadingRuntimeLaunch.caseKey;
    const token = ReadingRuntimeLaunch.token;
    if (key.length === 0 || action.length === 0) {
      return;
    }
    if (action === 'mount') {
      void ReadingRuntimeLaunch.runMount(key, token);
    } else if (action === 'captureBefore') {
      void ReadingRuntimeLaunch.runCaptureBefore(key, token);
    } else if (action === 'dispatch') {
      emitAck(token, 'ERR:dispatch_unsupported_for_real_ui');
    } else if (action === 'finish') {
      void ReadingRuntimeLaunch.runFinish(key, token);
    }
  }

  private static async runMount(key: string, token: string): Promise<void> {
    try {
      const context = ReadingRuntimeLaunch.pageContext;
      const owner = ReadingRuntimeLaunch.pageOwner;
      if (context === undefined || owner === undefined) {
        throw new Error('ReadingPageOwner is not mounted yet');
      }
      const runtime = await prepareReadingEpisode(context, key);
      ReadingRuntimeLaunch.activeKey = key;
      ReadingRuntimeLaunch.activeEpisode = runtime;
      await owner.mount(context, { clock: runtime.clock, effects: runtime.effects });
      await runtime.prepareInitialSurface(owner);
      await pause(80);
      emitAck(token, 'OK');
    } catch (error) {
      const failure = error as Error;
      emitAck(token, 'ERR:' + failure.message);
    }
  }

  private static async runCaptureBefore(key: string, token: string): Promise<void> {
    try {
      const owner = ReadingRuntimeLaunch.pageOwner;
      const runtime = ReadingRuntimeLaunch.activeEpisode;
      if (owner === undefined || runtime === undefined || ReadingRuntimeLaunch.activeKey !== key) {
        throw new Error('active episode mismatch in captureBefore for ' + key);
      }
      await pause(80);
      await runtime.captureBefore(owner);
      emitAck(token, 'OK');
    } catch (error) {
      const failure = error as Error;
      emitAck(token, 'ERR:' + failure.message);
    }
  }

  private static async runFinish(key: string, token: string): Promise<void> {
    try {
      const owner = ReadingRuntimeLaunch.pageOwner;
      const runtime = ReadingRuntimeLaunch.activeEpisode;
      if (owner === undefined || runtime === undefined || ReadingRuntimeLaunch.activeKey !== key) {
        throw new Error('active episode mismatch in finish for ' + key);
      }
      await pause(100);
      const episode = await runtime.finish(owner);
      emitChunked(key, episode);
      emitAck(token, 'OK');
    } catch (error) {
      const failure = error as Error;
      emitAck(token, 'ERR:' + failure.message);
    }
  }
}
