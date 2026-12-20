'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
function compile(relative,requireModule){
  const source=fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets',relative),'utf8'),exports={};
  new Function('exports','require',ts.transpileModule(source,{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,requireModule);
  return exports;
}
function platform(){
  let online=false,internet=true;const listeners=[];
  const native={hasDefaultNetSync:()=>online,getDefaultNetSync:()=>({netId:10}),getNetCapabilitiesSync:()=>({networkCap:internet?[12]:[]}),NetCap:{NET_CAPABILITY_INTERNET:12},createNetConnection:()=>{const handlers={};const listener={handlers,on:(name,handler)=>{handlers[name]=handler;},register:(callback)=>{listener.registration=callback;}};listeners.push(listener);return listener;}};
  const {ConnectivityProbe}=compile('platform/ConnectivityProbe.ets',()=>({default:native}));
  const {ConnectionStateMonitor}=compile('core/Connectivity.ts',()=>({}));
  return {probe:new ConnectivityProbe(),ConnectionStateMonitor,listeners,setOnline:value=>{online=value;},setInternet:value=>{internet=value;}};
}
test('default-network presence alone does not replace original INTERNET capability probe',()=>{
  const p=platform();p.setOnline(true);p.setInternet(false);assert.equal(p.probe.isInternetAvailable(),false);
  p.setInternet(true);assert.equal(p.probe.isInternetAvailable(),true);
});
test('native default-network listener causes one real-edge enqueue; duplicate events do not',async()=>{
  const p=platform();let enqueue=0;const monitor=new p.ConnectionStateMonitor({probe:p.probe,onEnqueueSavedPageSync:()=>enqueue++});
  monitor.enable();assert.equal(monitor.isOnline(),false);assert.equal(p.listeners.length,1);
  p.listeners[0].registration(null);await Promise.resolve();monitor.enable();assert.equal(p.listeners.length,1);
  p.setOnline(true);p.listeners[0].handlers.netAvailable({netId:10});assert.equal(enqueue,1);
  p.listeners[0].handlers.netAvailable({netId:10});assert.equal(enqueue,1);
  p.setOnline(false);p.listeners[0].handlers.netLost({netId:10});assert.equal(monitor.isOnline(),false);
  p.setOnline(true);p.listeners[0].handlers.netAvailable({netId:11});assert.equal(enqueue,2);
});
test('asynchronous native registration failure can be retried and stale callbacks are ignored',async()=>{
  const p=platform();let enqueue=0;const monitor=new p.ConnectionStateMonitor({probe:p.probe,onEnqueueSavedPageSync:()=>enqueue++});
  monitor.enable();const first=p.listeners[0];first.registration({code:2100002});await Promise.resolve();await Promise.resolve();
  monitor.enable();assert.equal(p.listeners.length,2);first.handlers.netAvailable({netId:10});assert.equal(enqueue,0);
  p.listeners[1].registration(null);await Promise.resolve();p.setOnline(true);p.listeners[1].handlers.netAvailable({netId:11});assert.equal(enqueue,1);
});
function runtime(){
  const Stub=class{},modules=new Proxy({},{get:()=>Stub});
  const {Runtime:R}=compile('app/Runtime.ets',()=>modules);const events=[];
  Object.assign(R,{ready:Promise.resolve(),foreground:true,operations:0,drained:[],reconcileOffline:async()=>events.push('reconcile'),offline:{snapshot:()=>[],start:()=>events.push('start')}});
  return {R,events};
}
test('actual Runtime network recovery waits for readiness and drains foreground operations',async()=>{
  const {R,events}=runtime();let ready;R.ready=new Promise(resolve=>ready=resolve);
  const recovery=R.resumeDownloadsOnNetwork();await Promise.resolve();assert.deepEqual(events,[]);
  ready();await recovery;assert.deepEqual(events,['reconcile','start']);assert.equal(R.operations,0);
});
test('suspended UI network callback never writes the queue owned by a worker',async()=>{
  const {R,events}=runtime();R.foreground=false;await R.resumeDownloadsOnNetwork();assert.deepEqual(events,[]);assert.equal(R.operations,0);
});
test('network recovery failure releases its foreground operation and does not start failed reconciliation',async()=>{
  const {R,events}=runtime();R.reconcileOffline=async()=>{throw Error('disk failure');};await assert.rejects(R.resumeDownloadsOnNetwork(),/disk failure/);assert.equal(R.operations,0);assert.deepEqual(events,[]);
});
test('network edge wakes only resource network waiting, preserving rate-limit and user cancellation',async()=>{
  const {R,events}=runtime();R.savedDownloads={networkAvailable:async()=>events.push('metadata-network')};
  R.offline.snapshot=()=>[{key:'wifi',status:'waiting'},{key:'429',status:'failed',nextAttempt:999999},{key:'user',status:'cancelled'},{key:'done',status:'ready'}];
  R.offline.retry=async key=>events.push('retry-'+key);await R.resumeDownloadsOnNetwork();
  assert.deepEqual(events,['metadata-network','retry-wifi','reconcile','start']);assert.equal(R.operations,0);
});
