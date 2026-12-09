import { common, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ExplorePageOwner } from '../integration/ExplorePageIntegration';
import {
  ExploreRuntimeEpisode,
  PreparedExploreEpisode,
  prepareExploreEpisode
} from './ExploreRuntimeEpisode';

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

function emitChunked(key: string, episode: ExploreRuntimeEpisode): void {
  const encoded = encodeURIComponent(JSON.stringify(episode));
  const chunkSize = 900;
  const total = Math.max(1, Math.ceil(encoded.length / chunkSize));
  for (let index = 0; index < total; index += 1) {
    const chunk = encoded.substring(index * chunkSize, (index + 1) * chunkSize);
    hilog.info(0x0000, 'LTB_RUNTIME', '%{public}s',
      `LTB_RUNTIME_CHUNK:${key}:${index}:${total}:${chunk}`);
  }
}

export class ExploreRuntimeLaunch {
  static caseKey: string = '';
  static action: string = '';
  static phase: string = '';
  static stepIdx: number = -1;
  static token: string = '';

  private static pageContext?: common.UIAbilityContext;
  private static pageOwner?: ExplorePageOwner;
  private static activeKey: string = '';
  private static activeEpisode?: PreparedExploreEpisode;

  static captureWant(want: Want): void {
    const parameters = want.parameters;
    if (parameters === undefined) {
      return;
    }
    const caseParam = parameters['ltbCase'] ?? parameters['caseKey'];
    if (caseParam !== undefined) {
      ExploreRuntimeLaunch.caseKey = String(caseParam);
    }
    if (parameters['ltbAction'] !== undefined) {
      ExploreRuntimeLaunch.action = String(parameters['ltbAction']);
    } else if (caseParam !== undefined) {
      ExploreRuntimeLaunch.action = 'single';
    }
    if (parameters['ltbPhase'] !== undefined) {
      ExploreRuntimeLaunch.phase = String(parameters['ltbPhase']);
    }
    if (parameters['ltbStepIdx'] !== undefined) {
      ExploreRuntimeLaunch.stepIdx = parseInt(String(parameters['ltbStepIdx']), 10);
    }
    if (parameters['ltbToken'] !== undefined) {
      ExploreRuntimeLaunch.token = String(parameters['ltbToken']);
    }
  }

  static async onPageAppear(context: common.UIAbilityContext, owner: ExplorePageOwner): Promise<void> {
    ExploreRuntimeLaunch.pageContext = context;
    ExploreRuntimeLaunch.pageOwner = owner;
    const key = ExploreRuntimeLaunch.caseKey;
    if (key.length === 0) {
      return;
    }
    const action = ExploreRuntimeLaunch.action;
    const token = ExploreRuntimeLaunch.token;
    if (action === 'mount') {
      await ExploreRuntimeLaunch.runMount(key, token);
      return;
    }
    const runtime = await prepareExploreEpisode(context, key);
    await owner.mount(context, { state: runtime.state, persistence: runtime.persistence, leaf: runtime.leaf });
    const episode = await runtime.run(owner);
    emitChunked(key, episode);
    console.info('LTB_RUNTIME:' + encodeURIComponent(JSON.stringify(episode)));
    emitAck(token, 'OK');
  }

  static onNewWant(want: Want): void {
    ExploreRuntimeLaunch.captureWant(want);
    const action = ExploreRuntimeLaunch.action;
    const key = ExploreRuntimeLaunch.caseKey;
    const token = ExploreRuntimeLaunch.token;
    const phase = ExploreRuntimeLaunch.phase;
    const stepIdx = ExploreRuntimeLaunch.stepIdx;
    if (key.length === 0 || action.length === 0) {
      return;
    }
    if (action === 'mount') {
      void ExploreRuntimeLaunch.runMount(key, token);
    } else if (action === 'dispatch') {
      void ExploreRuntimeLaunch.runDispatch(key, phase, stepIdx, token);
    } else if (action === 'captureBefore') {
      void ExploreRuntimeLaunch.runCaptureBefore(key, token);
    } else if (action === 'finish') {
      void ExploreRuntimeLaunch.runFinish(key, token);
    }
  }

  private static async runMount(key: string, token: string): Promise<void> {
    try {
      const context = ExploreRuntimeLaunch.pageContext;
      const owner = ExploreRuntimeLaunch.pageOwner;
      if (context === undefined || owner === undefined) {
        throw new Error('ExplorePageOwner is not mounted yet');
      }
      const runtime = await prepareExploreEpisode(context, key);
      ExploreRuntimeLaunch.activeKey = key;
      ExploreRuntimeLaunch.activeEpisode = runtime;
      await owner.mount(context, { state: runtime.state, persistence: runtime.persistence, leaf: runtime.leaf });
      await runtime.prepareInitialSurface(owner);
      await pause(80);
      emitAck(token, 'OK');
    } catch (error) {
      const failure = error as Error;
      emitAck(token, 'ERR:' + failure.message);
    }
  }

  private static async runDispatch(key: string, phase: string, stepIdx: number, token: string): Promise<void> {
    try {
      const owner = ExploreRuntimeLaunch.pageOwner;
      const runtime = ExploreRuntimeLaunch.activeEpisode;
      if (owner === undefined || runtime === undefined || ExploreRuntimeLaunch.activeKey !== key) {
        throw new Error('active episode mismatch in dispatch for ' + key);
      }
      if (phase === 'setup') {
        await runtime.dispatchSetupStep(owner, stepIdx);
      } else {
        await runtime.dispatchEventStep(owner, stepIdx);
      }
      await pause(60);
      emitAck(token, 'OK');
    } catch (error) {
      const failure = error as Error;
      emitAck(token, 'ERR:' + failure.message);
    }
  }

  private static async runCaptureBefore(key: string, token: string): Promise<void> {
    try {
      const owner = ExploreRuntimeLaunch.pageOwner;
      const runtime = ExploreRuntimeLaunch.activeEpisode;
      if (owner === undefined || runtime === undefined || ExploreRuntimeLaunch.activeKey !== key) {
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
      const owner = ExploreRuntimeLaunch.pageOwner;
      const runtime = ExploreRuntimeLaunch.activeEpisode;
      if (owner === undefined || runtime === undefined || ExploreRuntimeLaunch.activeKey !== key) {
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
