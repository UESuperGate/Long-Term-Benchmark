import { Want } from '@kit.AbilityKit';

export class HybridRuntimeLaunch {
  static caseKey: string = '';
  static action: string = '';
  static stepIdx: number = -1;
  static token: string = '';

  static captureWant(want: Want): void {
    const parameters = want.parameters;
    if (parameters === undefined) {
      return;
    }
    const caseParam = parameters['ltbCase'] ?? parameters['caseKey'];
    if (caseParam !== undefined) {
      HybridRuntimeLaunch.caseKey = String(caseParam);
    }
    if (parameters['ltbAction'] !== undefined) {
      HybridRuntimeLaunch.action = String(parameters['ltbAction']);
    } else if (caseParam !== undefined) {
      HybridRuntimeLaunch.action = 'single';
    }
    if (parameters['ltbStepIdx'] !== undefined) {
      HybridRuntimeLaunch.stepIdx = parseInt(String(parameters['ltbStepIdx']), 10);
    }
    if (parameters['ltbToken'] !== undefined) {
      HybridRuntimeLaunch.token = String(parameters['ltbToken']);
    }
  }
}
