'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const offlineModule={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/core/Offline.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(offlineModule,()=>({}));
const exportsForModule={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/core/SavedDownloads.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exportsForModule,name=>name==='./Offline'?offlineModule:{pageKey:page=>page.language+':'+page.title});
const {SavedDownloads}=exportsForModule;
const page={language:'en',title:'Earth',revision:0,pageId:1,description:'',thumbnail:''};
function harness(){
 let raw='',now=1000,failWrite=false;const saved=[{listId:0,page},{listId:1,page}],jobs=[],calls=[];
 const storage={read:async()=>raw,write:async value=>{if(failWrite)throw Error('disk full');raw=value;}};
 const env={saved:()=>saved,enabled:()=>true,jobs:()=>jobs,article:async p=>{calls.push(p.title);return{page:{...p,revision:7},html:'<p>Earth</p>',sections:[]};},enqueue:async document=>jobs.push({key:'en:'+document.page.title,document,status:'queued'})};
 return{queue:new SavedDownloads(storage,()=>{},()=>now),storage,env,saved,jobs,calls,clock:value=>{now=value;},fail:value=>{failWrite=value;}};
}
test('search-only saved membership durably prepares one actual document for all its memberships after reopening',async()=>{
 const h=harness();await h.queue.open();await h.queue.reconcile(h.saved);assert.equal(h.queue.snapshot().length,1);
 const reopened=new SavedDownloads(h.storage);await reopened.open();reopened.start(h.env);await reopened.idle();
 assert.deepEqual(h.calls,['Earth']);assert.equal(h.jobs.length,1);assert.equal(h.jobs[0].document.page.revision,7);assert.equal(reopened.pending(h.env),false);
});
test('explicit remove-download survives restart and membership reconciliation until a manual request',async()=>{
 const h=harness();await h.queue.reconcile(h.saved);await h.queue.exclude(page);
 const reopened=new SavedDownloads(h.storage);await reopened.open();await reopened.reconcile(h.saved);reopened.start(h.env);await reopened.idle();assert.deepEqual(h.calls,[]);assert.equal(reopened.pending(h.env),false);
 await reopened.request(page);reopened.start(h.env);await reopened.idle();assert.deepEqual(h.calls,['Earth']);
});
test('an unsave or download removal racing the metadata fetch cannot commit an unwanted resource job',async()=>{
 for(const removal of ['unsave','exclude']){
  const h=harness();await h.queue.reconcile(h.saved);let release;h.env.article=()=>new Promise(resolve=>{release=()=>resolve({page,html:'',sections:[]});});
  h.queue.start(h.env);await new Promise(resolve=>setImmediate(resolve));
  if(removal==='unsave'){h.saved.length=0;await h.queue.reconcile(h.saved);}else await h.queue.exclude(page);
  release();await h.queue.idle();assert.equal(h.jobs.length,0,removal);
 }
});
test('metadata failure retains durable pending intent and its retry deadline without holding an immediate transfer',async()=>{
 const h=harness();await h.queue.reconcile(h.saved);h.env.article=async()=>{throw Error('HTTP 503');};h.queue.start(h.env);await h.queue.idle();
 assert.equal(h.queue.pending(h.env),true);assert.equal(h.queue.immediate(h.env),false);assert.equal(h.queue.snapshot()[0].nextAttempt,31000);
 const reopened=new SavedDownloads(h.storage,()=>{},()=>1000);await reopened.open();reopened.start(h.env);await reopened.idle();assert.equal(reopened.snapshot()[0].attempts,1);
 h.clock(31000);h.env.article=async()=>({page,html:'',sections:[]});h.queue.start(h.env);await h.queue.idle();assert.equal(h.jobs.length,1);
});
test('automatic downloads disabled and explicitly cancelled resource jobs are not silently restarted',async()=>{
 const h=harness();await h.queue.reconcile(h.saved);h.env.enabled=()=>false;h.queue.start(h.env);await h.queue.idle();assert.deepEqual(h.calls,[]);
 h.env.enabled=()=>true;h.jobs.push({key:'en:Earth',status:'cancelled'});h.queue.start(h.env);await h.queue.idle();assert.deepEqual(h.calls,[]);
});
test('articles first saved with automatic download disabled retain that online-only choice when the global preference changes',async()=>{
 const h=harness();await h.queue.reconcile(h.saved,false);assert.equal(h.queue.snapshot()[0].excluded,true);
 const reopened=new SavedDownloads(h.storage);await reopened.open();await reopened.reconcile(h.saved,true);reopened.start(h.env);await reopened.idle();assert.deepEqual(h.calls,[]);
 await reopened.request(page);reopened.start(h.env);await reopened.idle();assert.deepEqual(h.calls,['Earth']);
});
test('reconstructed online-only memberships remain excluded even after preparation state was removed',async()=>{
 const h=harness();h.saved.forEach(row=>row.downloadRequested=false);await h.queue.reconcile(h.saved,true);
 const removed=h.saved.splice(0);await h.queue.reconcile(h.saved,true);assert.equal(h.queue.snapshot().length,0);
 h.saved.push(...removed);await h.queue.reconcile(h.saved,true);h.queue.start(h.env);await h.queue.idle();assert.deepEqual(h.calls,[]);
 assert.equal(h.queue.allows(page,h.saved),false);
 h.saved.forEach(row=>row.downloadRequested=true);await h.queue.reconcile(h.saved,true);h.queue.start(h.env);await h.queue.idle();assert.deepEqual(h.calls,['Earth']);
});
test('failed intent persistence leaves the committed choice intact and later writes recover',async()=>{
 const h=harness();await h.queue.reconcile(h.saved);h.fail(true);await assert.rejects(h.queue.exclude(page),/disk full/);assert.equal(h.queue.snapshot()[0].excluded,false);
 h.fail(false);await h.queue.exclude(page);assert.equal(h.queue.snapshot()[0].excluded,true);
});
test('pausing while metadata is in flight does not enqueue after writer handoff and can resume later',async()=>{
 const h=harness();await h.queue.reconcile(h.saved);let release;h.env.article=()=>new Promise(resolve=>{release=()=>resolve({page,html:'',sections:[]});});
 h.queue.start(h.env);await new Promise(resolve=>setImmediate(resolve));const stopped=h.queue.pause();release();await stopped;assert.equal(h.jobs.length,0);assert.equal(h.queue.pending(h.env),true);
 h.env.article=async()=>({page,html:'',sections:[]});h.queue.start(h.env);await h.queue.idle();assert.equal(h.jobs.length,1);
});
test('waiting for Wi-Fi does not fetch article content or exhaust metadata retries',async()=>{
 const h=harness();await h.queue.reconcile(h.saved);let checks=0;
 h.env.article=async()=>{checks++;throw new offlineModule.DownloadError('Waiting for Wi-Fi',true,60000,true);};
 for(let index=0;index<8;index++){h.clock(1000+index*60000);h.queue.start(h.env);await h.queue.idle();}
 assert.equal(checks,8);assert.equal(h.queue.snapshot()[0].attempts,0);assert.equal(h.queue.snapshot()[0].error,'Waiting for Wi-Fi');assert.equal(h.jobs.length,0);
});
test('the production transport network gate applies before both preparation and binary downloads',async()=>{
 let connected=false,wifi=false,calls=0;
 const connection={hasDefaultNet:async()=>connected,getDefaultNet:async()=>({}),getNetCapabilities:async()=>({bearerTypes:wifi?[1]:[0]}),NetBearType:{BEARER_WIFI:1}};
 const reader={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/core/Reader.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(reader,()=>({}));
 const platform={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/platform/DownloadTransport.ets'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(platform,name=>name==='@ohos.net.connection'?{default:connection}:name==='../core/Reader'?reader:offlineModule);
 const transport=new platform.DownloadTransport({download:async()=>{calls++;return{};}},true);
 await assert.rejects(transport.checkNetwork(),/network connection/);connected=true;
 await assert.rejects(transport.checkNetwork(),/Wi-Fi/);await assert.rejects(transport.download('x'),/Wi-Fi/);assert.equal(calls,0);
 wifi=true;await transport.checkNetwork();assert.equal(calls,0);await transport.download('x');assert.equal(calls,1);
});
test('network-deferred metadata survives cold storage and wakes on actual network edge without waiting its old deadline',async()=>{
 const h=harness();await h.queue.reconcile(h.saved);h.env.article=async()=>{throw new offlineModule.DownloadError('Waiting for Wi-Fi',true,60000,true);};
 h.queue.start(h.env);await h.queue.idle();assert.equal(h.queue.snapshot()[0].waitingForNetwork,true);assert(h.queue.snapshot()[0].nextAttempt>1000);
 const reopened=new SavedDownloads(h.storage,()=>{},()=>1000);await reopened.open();await reopened.networkAvailable();assert.equal(reopened.snapshot()[0].nextAttempt,0);
 h.env.article=async()=>({page,html:'<p>Earth</p>',sections:[]});reopened.start(h.env);await reopened.idle();assert.equal(h.jobs.length,1);assert.equal(reopened.snapshot()[0].waitingForNetwork,false);
});
test('network availability preserves HTTP429 metadata backoff, removed download intent and unknown old state',async()=>{
 const h=harness();await h.queue.reconcile(h.saved);h.env.article=async()=>{throw new offlineModule.DownloadError('HTTP 429',true,90000,false,true);};
 h.queue.start(h.env);await h.queue.idle();const before=h.queue.snapshot()[0];await h.queue.networkAvailable();assert.deepEqual(h.queue.snapshot()[0],before);
 await h.queue.exclude(page);const excluded=h.queue.snapshot();await h.queue.networkAvailable();assert.deepEqual(h.queue.snapshot(),excluded);
 const legacy={...before};delete legacy.waitingForNetwork;await h.storage.write(JSON.stringify([legacy]));const reopened=new SavedDownloads(h.storage);await reopened.open();await reopened.networkAvailable();assert.deepEqual(reopened.snapshot(),[legacy]);
});
