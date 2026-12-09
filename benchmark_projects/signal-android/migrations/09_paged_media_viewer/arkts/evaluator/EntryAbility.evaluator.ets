import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { RuntimeHarness } from '../evaluator/RuntimeHarness';

export default class EntryAbility extends UIAbility {
  private pendingAction: string = '';
  private pendingCase: string = '';
  private pendingToken: string = '';
  private windowCreated: boolean = false;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.capture(want);
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.capture(want);
    if (this.windowCreated) {
      this.runPending();
    }
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index');
    this.windowCreated = true;
    this.runPending();
  }

  private capture(want: Want): void {
    const parameters = want.parameters;
    if (parameters === undefined) {
      return;
    }
    if (parameters['ltbCase'] !== undefined) {
      this.pendingCase = String(parameters['ltbCase']);
      AppStorage.setOrCreate('appManagedByHarness', true);
    } else if (parameters['caseKey'] !== undefined) {
      this.pendingCase = String(parameters['caseKey']);
      AppStorage.setOrCreate('appManagedByHarness', true);
    }
    if (parameters['ltbAction'] !== undefined) {
      this.pendingAction = String(parameters['ltbAction']);
    } else if (parameters['caseKey'] !== undefined || parameters['ltbCase'] !== undefined) {
      this.pendingAction = 'single';
    }
    if (parameters['ltbToken'] !== undefined) {
      this.pendingToken = String(parameters['ltbToken']);
    }
  }

  private runPending(): void {
    if (this.pendingAction.length === 0 || this.pendingCase.length === 0) {
      return;
    }
    const action = this.pendingAction;
    const key = this.pendingCase;
    const token = this.pendingToken;
    this.pendingAction = '';
    if (action === 'mount') {
      void RuntimeHarness.mountStep(key, token);
    } else if (action === 'dispatch') {
      void RuntimeHarness.dispatchExternalStep(key, token);
    } else if (action === 'finish') {
      void RuntimeHarness.finishStep(key, token);
    } else {
      void RuntimeHarness.run(key);
    }
  }
}
