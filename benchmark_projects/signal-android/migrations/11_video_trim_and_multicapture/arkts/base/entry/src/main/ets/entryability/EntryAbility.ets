import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.capture(want);
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.capture(want);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index');
  }

  private capture(want: Want): void {
    const parameters = want.parameters;
    if (parameters !== undefined && parameters['ltbCase'] !== undefined) {
      AppStorage.setOrCreate('appManagedByHarness', true);
    } else if (AppStorage.get<boolean>('appManagedByHarness') === undefined) {
      AppStorage.setOrCreate('appManagedByHarness', false);
    }
  }
}
