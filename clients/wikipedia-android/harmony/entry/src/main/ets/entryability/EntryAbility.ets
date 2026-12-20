import { Configuration as AbilityConfiguration } from '@ohos.app.ability.Configuration';
import ConfigurationConstant from '@ohos.app.ability.ConfigurationConstant';
import UIAbility from '@ohos.app.ability.UIAbility';
import window from '@ohos.window';
import Want from '@ohos.app.ability.Want';
import { Runtime } from '../app/Runtime';
import fs from '@ohos.file.fs';
import process from '@ohos.process';

export default class EntryAbility extends UIAbility {
  private record(event:string):void {
    try{
      const path=this.context.filesDir+'/ui-ability-events.jsonl';
      const truncate=fs.accessSync(path) && fs.statSync(path).size>32768;
      const file=fs.openSync(path,fs.OpenMode.READ_WRITE|fs.OpenMode.CREATE|(truncate?fs.OpenMode.TRUNC:fs.OpenMode.APPEND));
      try{fs.writeSync(file.fd,JSON.stringify({at:Date.now(),pid:process.pid,event})+'\n');fs.fsyncSync(file.fd);}finally{fs.closeSync(file);}
    }catch(error){console.warn('Wikipedia ability observation unavailable');}
  }
  onConfigurationUpdate(config:AbilityConfiguration):void {if(config.colorMode!==undefined)Runtime.configureDark(config.colorMode===ConfigurationConstant.ColorMode.COLOR_MODE_DARK);}
  private receive(want:Want):void {
    if(want.uri)Runtime.receiveLink(want.uri);
    else if(typeof want.parameters?.wikiArticle==='string')Runtime.receiveLink(want.parameters.wikiArticle);
    else if(typeof want.parameters?.wikiShortcut==='string')Runtime.receiveShortcut(want.parameters.wikiShortcut);
  }
  onCreate(want:Want):void {this.onConfigurationUpdate(this.context.config);this.receive(want);}
  onNewWant(want:Want):void {this.receive(want);}
  onForeground(): void { this.record('foreground');Runtime.resume(); }
  onBackground(): void { this.record('background');Runtime.suspend(); }
  onDestroy(): void { this.record('destroy');Runtime.suspend(); }
  onWindowStageCreate(stage: window.WindowStage): void {
    Runtime.initialize(this.context);
    stage.loadContent('pages/Index');
  }
}
