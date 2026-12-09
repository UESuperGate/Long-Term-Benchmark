import { Want } from '@kit.AbilityKit';

export class EvergreenRuntimeLaunch {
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
      EvergreenRuntimeLaunch.caseKey = String(caseParam);
    }
    if (parameters['ltbAction'] !== undefined) {
      EvergreenRuntimeLaunch.action = String(parameters['ltbAction']);
    } else if (caseParam !== undefined) {
      EvergreenRuntimeLaunch.action = 'single';
    }
    if (parameters['ltbStepIdx'] !== undefined) {
      EvergreenRuntimeLaunch.stepIdx = parseInt(String(parameters['ltbStepIdx']), 10);
    }
    if (parameters['ltbToken'] !== undefined) {
      EvergreenRuntimeLaunch.token = String(parameters['ltbToken']);
    }
  }
}
