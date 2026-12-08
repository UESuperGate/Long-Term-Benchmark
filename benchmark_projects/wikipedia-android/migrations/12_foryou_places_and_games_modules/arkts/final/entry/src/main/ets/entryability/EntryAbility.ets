import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    const parameters = want.parameters;
    if (parameters !== undefined && (parameters['ltbCase'] !== undefined || parameters['ltbManagedByHarness'] === true)) {
      AppStorage.setOrCreate('appManagedByHarness', true);
    }
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index');
  }
}
