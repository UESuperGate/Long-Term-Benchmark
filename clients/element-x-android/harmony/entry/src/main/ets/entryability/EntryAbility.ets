import UIAbility from '@ohos.app.ability.UIAbility';
import Want from '@ohos.app.ability.Want';
import window from '@ohos.window';
import { OidcRedirect } from '../platform/OidcRedirect';
export default class EntryAbility extends UIAbility {
  onNewWant(want:Want):void {if(want.uri)OidcRedirect.receive(want.uri);}
  onWindowStageCreate(stage: window.WindowStage): void { stage.loadContent('pages/Index'); }
  onForeground(): void { AppStorage.setOrCreate('matrixForeground', true); }
  onBackground(): void { AppStorage.setOrCreate('matrixForeground', false); }
}
