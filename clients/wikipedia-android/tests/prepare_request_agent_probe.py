"""Prepare an isolated SDK component subject; this is not product parity evidence."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser()
p.add_argument('--output', type=Path, required=True)
p.add_argument('--bundle', required=True)
p.add_argument('--port', type=int, required=True)
a = p.parse_args()
assert 1024 <= a.port <= 65535
subprocess.run([sys.executable, str(Path(__file__).with_name('prepare_local_integration.py')),
                '--output', str(a.output), '--bundle', a.bundle, '--public-service'], check=True)
target = a.output.resolve()
capture = ROOT / 'audits/wikipedia_full_migration_20261210/mathjax-font-closure-v1'
rows = json.loads((capture / 'report.json').read_text())['resources']
assert len(rows) == 40
resources = []
for index, row in enumerate(rows):
    blob = (capture / row['file']).resolve()
    assert blob.is_relative_to(capture.resolve())
    assert hashlib.sha256(blob.read_bytes()).hexdigest() == row['sha256']
    resources.append({'index': index, 'file': row['file'], 'sha256': row['sha256'], 'bytes': blob.stat().st_size})
source = '''import UIAbility from '@ohos.app.ability.UIAbility';
import window from '@ohos.window';
import request from '@ohos.request';
import { NativeStateStorage } from '../platform/NativeStorage';

interface AgentRow { index:number; id:string; saveas:string; }
export default class EntryAbility extends UIAbility {
  private rows:AgentRow[]=[];
  private events:string[]=[];
  private started:boolean=false;
  private store:NativeStateStorage|null=null;
  private writes:Promise<void>=Promise.resolve();
  private async persist(phase:string):Promise<void> {
    const value=JSON.stringify({componentOnly:true,productQueueUsed:false,
      phase:phase,at:Date.now(),rows:this.rows,events:this.events});
    this.writes=this.writes.catch(()=>{}).then(async()=>{if(this.store)await this.store.write(value);});
    await this.writes;
  }
  private async observe(id:string,index:number,kind:string):Promise<void> {
    try {
      const info=await request.agent.show(id);
      this.events.push(JSON.stringify({kind:kind,index:index,at:Date.now(),state:info.progress.state,
        processed:info.progress.processed,faults:info.faults,tries:info.tries}));
    } catch(error) {this.events.push('inspection-error:'+index);}
    await this.persist('event');
  }
  private async begin():Promise<void> {
    if(this.started)return;this.started=true;
    this.store=new NativeStateStorage(this.context.filesDir,'agent-probe.json');
    try {
      for(let index=0;index<40;index++) {
        const saveas=this.context.filesDir+'/agent-resource-'+index;
        const task=await request.agent.create(this.context,{action:request.agent.Action.DOWNLOAD,
          url:'http://127.0.0.1:PORT/resource/'+index,mode:request.agent.Mode.BACKGROUND,
          network:request.agent.Network.ANY,metered:true,roaming:true,retry:true,
          saveas:saveas,overwrite:true,title:'Wikipedia SDK background transfer probe'});
        this.rows.push({index:index,id:task.tid,saveas:saveas});
        task.on('completed',()=>{this.observe(task.tid,index,'completed').catch(()=>{});});
        task.on('failed',()=>{this.observe(task.tid,index,'failed').catch(()=>{});});
        task.on('response',(response:request.agent.HttpResponse)=>{
          this.events.push('response:'+index+':'+response.statusCode+':'+Date.now());this.persist('event').catch(()=>{});
        });
        await task.start();await this.persist('creating');
      }
      await this.persist('all-started');
    } catch(error) {this.events.push('error:'+JSON.stringify(error));await this.persist('error');}
  }
  onBackground():void {this.events.push('background:'+Date.now());this.persist('background').catch(()=>{});}
  onWindowStageCreate(stage:window.WindowStage):void {
    stage.loadContent('pages/Index',()=>{this.begin().catch(()=>{});});
  }
}
'''.replace('PORT', str(a.port))
ability = target / 'entry/src/main/ets/entryability/EntryAbility.ets'
ability.write_text(source, encoding='utf8')
(target / 'entry/src/main/ets/pages/Index.ets').write_text('''@Entry
@Component
struct Index {
  build() { Column() { Text('Wikipedia system download component').fontSize(22)
    Text('This isolated SDK observation does not validate the product queue.').fontSize(16) }
    .width('100%').height('100%').justifyContent(FlexAlign.Center) }
}
''', encoding='utf8')
(target / 'request-agent-probe-binding.json').write_text(json.dumps({
    'componentOnly': True, 'productionQueueUsed': False, 'fullClientParity': False,
    'canonicalCaseVerdict': False, 'port': a.port, 'bundle': a.bundle,
    'api': 'request.agent Mode.BACKGROUND', 'resources': resources,
    'abilitySha256': hashlib.sha256(ability.read_bytes()).hexdigest(),
    'noWorkSchedulerOrClockInjection': True,
}, indent=2), encoding='utf8')
print(target)
