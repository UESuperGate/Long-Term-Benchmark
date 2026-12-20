import { Want } from '@kit.AbilityKit';

export class FeatureRuntimeLaunch {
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
      FeatureRuntimeLaunch.caseKey = String(caseParam);
    }
    if (parameters['ltbAction'] !== undefined) {
      FeatureRuntimeLaunch.action = String(parameters['ltbAction']);
    } else if (caseParam !== undefined) {
      FeatureRuntimeLaunch.action = 'single';
    }
    if (parameters['ltbStepIdx'] !== undefined) {
      FeatureRuntimeLaunch.stepIdx = parseInt(String(parameters['ltbStepIdx']), 10);
    }
    if (parameters['ltbToken'] !== undefined) {
      FeatureRuntimeLaunch.token = String(parameters['ltbToken']);
    }
  }
}
