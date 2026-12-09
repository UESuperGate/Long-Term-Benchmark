import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { FeatureRuntimeLaunch } from '../evaluator/FeatureRuntimeLaunch';
import { handleFeatureRuntimeWant } from '../evaluator/FeatureRuntimeEpisode';

export default class EntryAbility extends UIAbility {
  private windowCreated: boolean = false;

  onCreate(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    FeatureRuntimeLaunch.captureWant(want);
  }

  onNewWant(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    FeatureRuntimeLaunch.captureWant(want);
    if (this.windowCreated) {
      void handleFeatureRuntimeWant();
    }
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index');
    this.windowCreated = true;
  }
}
