import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import {
  captureBeforeStep,
  clearSetupEffectsStep,
  dispatchEventStep,
  dispatchSetupStep,
  finishStep,
  mountStep,
  prepareSemanticCase,
  runSemanticCase
} from '../evaluator/SemanticProbe';
import { DomainPageRuntime } from '../pages/DomainPageOwner';

export default class EntryAbility extends UIAbility {
  private pendingAction: string = '';
  private pendingCase: string = '';
  private pendingStepIdx: number = -1;
  private pendingToken: string = '';
  private windowCreated: boolean = false;
  private prepared: boolean = false;

  onCreate(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    this.capture(want);
  }

  onNewWant(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    this.capture(want);
    if (this.windowCreated) {
      void this.runPending();
    }
  }

  onWindowStageCreate(stage: window.WindowStage): void {
    if (this.pendingCase.length > 0 && !this.prepared) {
      prepareSemanticCase(this.context, this.pendingCase);
      this.prepared = true;
    } else if (this.pendingCase.length === 0) {
      DomainPageRuntime.configureDefault(this.context);
    }
    stage.loadContent('pages/Index', () => {
      this.windowCreated = true;
      void this.runPending();
    });
  }

  private capture(want: Want): void {
    const parameters = want.parameters;
    if (parameters === undefined) {
      return;
    }
    if (parameters['semanticCase'] !== undefined) {
      this.pendingCase = String(parameters['semanticCase']);
      AppStorage.setOrCreate('appManagedByHarness', true);
    }
    if (parameters['semanticAction'] !== undefined) {
      this.pendingAction = String(parameters['semanticAction']);
    } else if (parameters['semanticCase'] !== undefined) {
      this.pendingAction = 'single';
    }
    if (parameters['semanticStepIdx'] !== undefined) {
      this.pendingStepIdx = parseInt(String(parameters['semanticStepIdx']), 10);
    }
    if (parameters['semanticToken'] !== undefined) {
      this.pendingToken = String(parameters['semanticToken']);
    }
  }

  private async runPending(): Promise<void> {
    if (this.pendingAction.length === 0 || this.pendingCase.length === 0) {
      return;
    }
    const action = this.pendingAction;
    const key = this.pendingCase;
    const stepIdx = this.pendingStepIdx;
    const token = this.pendingToken;
    this.pendingAction = '';
    if (action === 'mount') {
      await mountStep(key, token);
    } else if (action === 'clearSetupEffects') {
      await clearSetupEffectsStep(key, token);
    } else if (action === 'dispatchSetup') {
      await dispatchSetupStep(key, stepIdx, token);
    } else if (action === 'captureBefore') {
      await captureBeforeStep(key, token);
    } else if (action === 'dispatchEvent') {
      await dispatchEventStep(key, token);
    } else if (action === 'finish') {
      await finishStep(key, token);
    } else {
      await runSemanticCase(key, token);
    }
  }
}
