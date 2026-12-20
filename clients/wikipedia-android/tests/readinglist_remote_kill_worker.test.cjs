'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.join(__dirname,'../harmony/entry/src/main/ets'),cache=new Map();
function core(name){if(cache.has(name))return cache.get(name);const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,'core',name+'.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>core(name.replace('./','')));cache.set(name,exports);return exports;}
const {Library}=core('Library');
async function model(workId,teardown=false,consume=false,signedOut=false){
 const values=new Map(),events=[];let requests=0,queueRuns=0,released=0,recoveryPlan;
 class Storage{constructor(_directory,name='library.json'){this.name=name;}async read(){return values.get(this.name)||'';}async write(value){values.set(this.name,value);}}
 const library=new Library(new Storage('/own'));await library.open();await library.save({language:'en',title:'Public fixture'});await library.settings({...library.snapshot().settings,downloadSaved:false});await library.loginReadingSync('PublicFixture','en');
 await library.syncMutation('PublicFixture',state=>{state.lists[0].remoteId=1;state.saved[0].remoteId=7;state.readingSync.cursor='2020-01-01T00:00:00.000Z';});
 if(consume){const claim=await library.claimReadingSyncRequest('PublicFixture');await library.completeReadingSyncRequest('PublicFixture',claim,library.snapshot().readingSyncGeneration);}
 if(teardown)await library.requestReadingTeardown();
 if(signedOut)await library.logoutReadingSync();
 const before=library.snapshot();values.set('remote-config.json',JSON.stringify({schema:1,fetchedAt:Date.now(),raw:'{"androidv1":{"disableReadingListSync":true}}'}));
 class Queue{async open(){}async setAutomaticEnabled(value){assert.equal(value,false);}async retain(){}snapshot(){return [];}start(){queueRuns++;}async idle(){}async pause(){}}
 class Preparation{async open(){}async reconcile(){}start(){}async idle(){}async pause(){}}
 const modules={
  '@ohos.WorkSchedulerExtensionAbility':{default:class{}},
  '../core/Offline':{Offline:Queue},'../core/Library':{Library},
  '../core/ReadingSyncDemand':core('ReadingSyncDemand'),'../core/RemoteConfiguration':core('RemoteConfiguration'),
  '../core/SavedDownloads':{SavedDownloads:Preparation,retainedDownloadKeys:()=>[]},
  '../platform/NativeStorage':{NativeStateStorage:Storage,NativeResourceStorage:class{}},
  '../platform/DownloadLease':{DownloadLease:class{tryAcquire(){return true;}release(){released++;}}},
  '../platform/DownloadTransport':{DownloadTransport:class{async open(){}}},
  '../platform/WikiHttp':{WikiHttp:class{cancel(){}async initialize(){requests++;}}},
  '../core/MediaWiki':{MediaWiki:class{async user(){requests++;throw Error('Remote kill forbids user RPC');}async csrfToken(){requests++;throw Error('Remote kill forbids token RPC');}}},
  '../platform/DownloadScheduler':{DownloadScheduler:{recover:async()=>{const state=JSON.parse(values.get('library.json'));recoveryPlan=core('BackgroundWork').nextBackgroundAttempt(state,{jobs:[]},[],Date.now());}}}
 };
 const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,'entryability/DownloadWorker.ets'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>modules[name]||{});
 const worker=new exports.default();worker.context={filesDir:'/own',applicationInfo:{name:'own.bundle'}};worker.record=event=>events.push(event);worker.onWorkStart({workId});await worker.active;
 const after=JSON.parse(values.get('library.json'));assert.equal(worker.active,null);assert.equal(requests,0);assert.equal(queueRuns,1);assert.equal(released,1);assert.equal(events.includes('sync_remote_disabled'),!signedOut);assert.ok(!events.includes('run_failed'));assert.equal(after.readingSync.attemptInProgress,false);if(!signedOut)assert.equal(after.readingSync.attemptSequence,after.readingSync.requestSequence);assert.equal(recoveryPlan,null);assert.deepEqual(after.saved,before.saved);assert.deepEqual(after.lists,before.lists);assert.equal(after.readingSync.cursor,before.readingSync.cursor);
 return {before,after};
}
test('explicit recovery consumes the request with Success under remote kill, without blocking downloads',async()=>{await model(1042);});
test('periodic opportunity also skips remote RPC and does not create immediate recovery spin',async()=>{await model(1041,false,true);});
test('disabled account with pending teardown retains its user intent and remote IDs under remote kill',async()=>{const {after}=await model(1042,true);assert.equal(after.readingSync.enabled,false);assert.equal(after.readingSync.teardownPending,true);assert.equal(after.readingSync.setupPending,false);});
test('signed-out pending teardown cannot attempt account traffic or rearm recovery, while the download queue still runs',async()=>{const {after}=await model(1042,true,true,true);assert.equal(after.readingSync.signedOut,true);assert.equal(after.readingSync.teardownPending,true);});
test('teardown follows the original prepare/delete/ack path while retaining local data, cursor and old deletion tombstones',async()=>{
 let raw='';const library=new Library({read:async()=>raw,write:async value=>raw=value});await library.open();await library.save({language:'en',title:'Public fixture'});await library.loginReadingSync('PublicFixture','en');await library.syncMutation('PublicFixture',state=>{state.lists[0].remoteId=1;state.saved[0].remoteId=7;state.readingSync.cursor='2020-01-01T00:00:00.000Z';state.readingSync.deletedLists=[3];});await library.requestReadingTeardown();
 const generation=library.snapshot().readingSyncGeneration,claim=await library.claimReadingSyncRequest('PublicFixture',generation);let calls=0;
 const remote={async teardown(){calls++;assert.equal(library.snapshot().saved[0].remoteId,0);assert.equal(library.snapshot().lists[0].remoteId,0);}};
 await new (core('ReadingListSync').ReadingListSync)(library,remote).run('PublicFixture','public-token');await library.completeReadingSyncRequest('PublicFixture',claim,generation);
 const state=library.snapshot();assert.equal(calls,1);assert.equal(state.saved.length,1);assert.equal(state.lists.length,1);assert.equal(state.readingSync.enabled,false);assert.equal(state.readingSync.teardownPending,false);assert.equal(state.readingSync.cursor,'2020-01-01T00:00:00.000Z');assert.deepEqual(state.readingSync.deletedLists,[3]);assert.equal(state.readingSync.attemptInProgress,false);
});
test('teardown401 refreshes authentication once and retains pending work for manual or periodic retry',async()=>{
 let raw='';const library=new Library({read:async()=>raw,write:async value=>raw=value});await library.open();await library.loginReadingSync('PublicFixture','en');await library.requestReadingTeardown();let calls=0,refreshes=0;
 const remote={async teardown(){calls++;throw new (core('ReadingListApi').ReadingListError)('Public fixture expired',401,'notloggedin');}};
 await assert.rejects(new (core('ReadingListSync').ReadingListSync)(library,remote).run('PublicFixture','public-token',false,async()=>{refreshes++;return'new-public-token';}));assert.equal(calls,1);assert.equal(refreshes,1);assert.equal(library.snapshot().readingSync.teardownPending,true);
});

test('a new explicit enable supersedes an in-flight teardown without allowing its old acknowledgement to consume new work',async()=>{
 let raw='';const library=new Library({read:async()=>raw,write:async value=>raw=value});await library.open();await library.save({language:'en',title:'Public retained article'});await library.loginReadingSync('PublicFixture','en');await library.requestReadingTeardown();
 const oldGeneration=library.snapshot().readingSyncGeneration,oldClaim=await library.claimReadingSyncRequest('PublicFixture',oldGeneration);
 let release,entered;const started=new Promise(resolve=>entered=resolve),pending=new Promise(resolve=>release=resolve);
 const oldRun=new (core('ReadingListSync').ReadingListSync)(library,{async teardown(){entered();await pending;}}).run('PublicFixture','public-token');
 await started;await library.enableReadingSync('PublicFixture','en');const requested=library.snapshot();assert.equal(requested.readingSync.teardownPending,false);assert.equal(requested.readingSync.enabled,true);assert.equal(requested.readingSync.setupPending,true);assert.ok(requested.readingSyncGeneration>oldGeneration);
 release();await assert.rejects(oldRun,/account or session changed/);await library.completeReadingSyncRequest('PublicFixture',oldClaim,oldGeneration);
 const after=library.snapshot();assert.equal(after.saved.length,1);assert.equal(after.readingSync.teardownPending,false);assert.equal(after.readingSync.setupPending,true);assert.ok(core('ReadingSyncDemand').hasReadingSyncDemand(after.readingSync));assert.equal(after.readingSync.attemptInProgress,false);
});
