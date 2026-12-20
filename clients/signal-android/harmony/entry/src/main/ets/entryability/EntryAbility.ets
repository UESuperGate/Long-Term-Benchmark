import UIAbility from '@ohos.app.ability.UIAbility';
import window from '@ohos.window';
import { signalVoiceRecorder } from '../platform/SignalVoiceRecorder';

export default class EntryAbility extends UIAbility {
  onBackground(): void { signalVoiceRecorder.cancel().catch(() => {}); }
  onDestroy(): void { signalVoiceRecorder.cancel().catch(() => {}); }
  onWindowStageCreate(stage: window.WindowStage): void {
    stage.loadContent('pages/Index');
  }
}
