'use strict';
// Exercise the actual Runtime lifecycle with native boundaries replaced by spies.
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
function compile(relative,requireModule){
 const source=fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets',relative),'utf8'),exports={};
 new Function('exports','require',ts.transpileModule(source,{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,requireModule);
 return exports;
}
function harness(){
 const events=[],Stub=class{};let held=true;
 const offlineModule=compile('core/Offline.ts',()=>({}));
 const modules=new Proxy({},{get:()=>Stub});
 const {Runtime:R}=compile('app/Runtime.ets',name=>{
  if(name==='../core/Offline')return offlineModule;
  if(name==='../platform/DownloadScheduler')return{DownloadScheduler:{schedule:async(...args)=>{assert.equal(held,false,'Immediate OS callback must see a released queue lease');events.push(['schedule',args[2]]);}}};
  if(name==='../platform/PlacesLocation')return{PlacesLocation:{setForeground:()=>{}}};
  return modules;
 });
 const state={jobs:[{status:'failed',nextAttempt:91000}],immediate:false};
 Object.assign(R,{foreground:true,retainedBackground:false,lifecycle:Promise.resolve(),ready:Promise.resolve(),transferUpdates:Promise.resolve(),flagSync:Promise.resolve(),
  context:{filesDir:'/private',applicationInfo:{name:'test.bundle'}},changed:()=>{},pronunciation:{stop:async()=>{}},
  saveEditingState:async()=>{},flushVisitTimeSpent:async()=>{},flushReadingPosition:async()=>{},
  offline:{snapshot:()=>state.jobs,immediateWork:()=>state.immediate,pause:async()=>events.push(['pause'])},
  library:{snapshot:()=>({settings:{}}),flush:async()=>events.push(['flush'])},
  lease:{release:()=>{if(held){held=false;events.push(['release']);}}},
  transfer:{active:true,progress:async()=>{},stop:async()=>{events.push(['stop']);R.transfer.active=false;}}
 });
 return{R,state,events};
}
test('backgrounding during pure backoff stops the transfer, persists pending recovery and releases its writer lease',async()=>{
 const {R,events}=harness();R.suspend();await R.ready;
 assert.deepEqual(events,[['pause'],['stop'],['flush'],['release'],['schedule',true]]);
 assert.equal(R.retainedBackground,false);
});
test('a retained real transfer hands its lease back when the queue enters deferred retry',async()=>{
 const {R,state,events}=harness();state.immediate=true;state.jobs=[{status:'downloading'}];
 R.suspend();await R.ready;assert.equal(R.retainedBackground,true);assert.deepEqual(events,[]);
 state.immediate=false;state.jobs=[{status:'failed',nextAttempt:91000}];R.updateTransfer();await R.transferUpdates;await R.ready;
 assert.equal(R.retainedBackground,false);assert.deepEqual(events.filter(x=>x[0]==='release'),[['release']]);
 assert.ok(events.some(x=>x[0]==='schedule'&&x[1]===true));assert.equal(R.transfer.active,false);
});
test('foreground backoff stops the OS transfer without releasing the foreground writer lease',async()=>{
 const {R,events}=harness();R.updateTransfer();await R.transferUpdates;
 assert.deepEqual(events,[['stop']]);
});
test('draft persistence failure still pauses and stops the transfer before releasing the lease',async()=>{
 const {R,events}=harness();R.saveEditingState=async()=>{throw Error('disk full');};R.suspend();await assert.rejects(R.ready,/disk full/);
 assert.deepEqual(events,[['pause'],['stop'],['release']]);
});
test('metadata preparation participates in retained transfer and is drained before resource queue lease handoff',async()=>{
 const {R,events}=harness();let immediate=true;
 R.savedDownloads={immediate:()=>immediate,pending:()=>true,pause:async()=>events.push(['prepare-pause'])};
 R.suspend();await R.ready;assert.equal(R.retainedBackground,true);assert.deepEqual(events,[]);
 immediate=false;R.updateTransfer();await R.transferUpdates;await R.ready;
 assert.equal(R.retainedBackground,false);
 assert.ok(events.findIndex(x=>x[0]==='prepare-pause')<events.findIndex(x=>x[0]==='release'));
 assert.ok(events.some(x=>x[0]==='schedule'&&x[1]===true));
});
