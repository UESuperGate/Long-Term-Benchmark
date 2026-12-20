'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
function harness(){
 const exports={},text=fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/entryability/DownloadWorker.ets'),'utf8');
 new Function('exports','require',ts.transpileModule(text,{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>name==='../platform/DownloadScheduler'?{DownloadScheduler:{recover:async()=>{}}}:{default:class{}});
 const worker=new exports.default(),events=[];let finish;
 worker.context={filesDir:'/own',applicationInfo:{name:'own.bundle'}};
 worker.record=(event,id)=>events.push([event,id]);
 worker.run=()=>new Promise(resolve=>{finish=resolve;});
 worker.http={cancel:()=>events.push(['cancel'])};
 return{worker,events,finish:()=>finish()};
}
test('stop for an OS job ignored during active work cannot cancel the active queue owner',async()=>{
 const {worker,events,finish}=harness();
 worker.onWorkStart({workId:1041});worker.onWorkStart({workId:1042});worker.onWorkStop({workId:1042});
 assert.equal(worker.stopped,false);assert.equal(events.some(row=>row[0]==='cancel'),false);
 worker.onWorkStop({workId:1041});assert.equal(worker.stopped,true);
 assert.equal(events.filter(row=>row[0]==='cancel').length,1);finish();await worker.active;
});
test('late stop after a completed run leaves future worker state uncancelled',async()=>{
 const {worker,events,finish}=harness();worker.onWorkStart({workId:1041});const active=worker.active;finish();await active;
 assert.equal(worker.active,null);worker.onWorkStop({workId:1041});
 assert.equal(worker.stopped,false);assert.equal(events.some(row=>row[0]==='cancel'),false);
});
test('periodic stop cannot cancel a currently active pending-recovery job',async()=>{
 const {worker,events,finish}=harness();worker.onWorkStart({workId:1042});worker.onWorkStop({workId:1041});
 assert.equal(worker.stopped,false);assert.equal(events.some(row=>row[0]==='cancel'),false);
 finish();await worker.active;
});
