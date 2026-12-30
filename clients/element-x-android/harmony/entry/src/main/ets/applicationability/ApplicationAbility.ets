import { Configuration, ConfigurationConstant, AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

const DOMAIN = 0x0000;

export default class ApplicationAbility extends UIAbility {
  private mainWindow?: window.Window;

  private updateSystemBars(mode?: ConfigurationConstant.ColorMode): void {
    const argb = this.context.resourceManager.getColorSync($r('app.color.compound_text_primary').id);
    const color = '#' + (argb & 0xFFFFFF).toString(16).padStart(6, '0');
    if (!this.mainWindow) { return; }
    this.mainWindow.setWindowSystemBarProperties({
      statusBarContentColor: color,
      navigationBarContentColor: color
    }).catch((error: Error) => {
      hilog.warn(DOMAIN, 'Element', 'System bars: %{public}s', error.message);
    });
  }

  onConfigurationUpdate(config: Configuration): void {
    this.updateSystemBars(config.colorMode);
  }

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Main window is created, set main page for this ability
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');

    this.mainWindow = windowStage.getMainWindowSync();
    this.updateSystemBars(this.context.config.colorMode);
    windowStage.loadContent('pages/HomeTransRootIndex', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
    });
  }

  onWindowStageDestroy(): void {
    this.mainWindow = undefined;
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    // Ability has brought to foreground
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    // Ability has back to background
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }
}
