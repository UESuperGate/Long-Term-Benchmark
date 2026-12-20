import UIAbility from '@ohos.app.ability.UIAbility';
import window from '@ohos.window';
import { Runtime } from '../app/Runtime';
export default class EntryAbility extends UIAbility {
  onBackground():void {Runtime.background().catch((error:Error)=>Runtime.draftFailed(error));}
  onForeground():void {Runtime.refreshUploadStatus();}
  onWindowStageCreate(stage:window.WindowStage):void {Runtime.initialize(this.context);stage.loadContent('pages/Index');}
}
