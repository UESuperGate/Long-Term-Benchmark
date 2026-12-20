import UIAbility from '@ohos.app.ability.UIAbility';
import window from '@ohos.window';
import fs from '@ohos.file.fs';
import hilog from '@ohos.hilog';
import { Runtime } from '../app/Runtime';

export default class EntryAbility extends UIAbility {
  onBackground():void {Runtime.background().catch((error:Error)=>Runtime.draftFailed(error));}
  onForeground():void {Runtime.refreshUploadStatus();}

  onWindowStageCreate(stage:window.WindowStage):void {
    const path=this.context.filesDir+'/credentials-v2.enc';
    if(!fs.accessSync(path)){
      const orphan='{"schema":2,"iv":"AAAAAAAAAAAAAAAA","ciphertext":"AAAAAAAAAAAAAAAAAAAAAA=="}';
      const file=fs.openSync(path,fs.OpenMode.READ_WRITE|fs.OpenMode.CREATE|fs.OpenMode.TRUNC);
      try{
        if(fs.writeSync(file.fd,orphan)!==orphan.length)throw new Error('Cannot stage the orphan session file');
        fs.fsyncSync(file.fd);
      }finally{fs.closeSync(file.fd);}
      hilog.info(0x1D30,'LTBWordPressKey','Orphan session fixture staged');
    }
    Runtime.initialize(this.context);
    stage.loadContent('pages/Index');
  }
}
