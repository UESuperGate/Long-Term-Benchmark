import { DeviceIdentityVault } from '../platform/IdentityVault';
import UIAbility from '@ohos.app.ability.UIAbility';
import window from '@ohos.window';
import { signalVoiceRecorder } from '../platform/SignalVoiceRecorder';

export default class EntryAbility extends UIAbility {
  onForeground(): void { AppStorage.setOrCreate('signalBackground', false); }
  onBackground(): void { AppStorage.setOrCreate('signalBackground', true); signalVoiceRecorder.cancel().catch(() => {}); }
  onDestroy(): void { signalVoiceRecorder.cancel().catch(() => {}); }
  onWindowStageCreate(stage: window.WindowStage): void {
    DeviceIdentityVault.directory = this.context.filesDir;
    stage.loadContent('pages/Index');
  }
}

