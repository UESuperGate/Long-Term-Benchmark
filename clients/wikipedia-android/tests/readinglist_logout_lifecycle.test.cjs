'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.join(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function core(name){if(cache.has(name))return cache.get(name);const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,name+'.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>core(name.replace('./','')));cache.set(name,exports);return exports;}
const {Library}=core('Library');
async function environment(){let raw='';const storage={read:async()=>raw,write:async value=>raw=value},library=new Library(storage);await library.open();await library.save({language:'en',title:'Retained public article'});await library.loginReadingSync('PublicFixture','en');return{library,storage};}

test('logout always clears the actual session transport after remote failure, while a local clear failure remains visible',async()=>{
 let cleared=0;const api=new (core('MediaWiki').MediaWiki)({request:async()=>{throw Error('Public remote unavailable');},clearSession:async()=>{cleared++;}});
 await api.logout('en');assert.equal(cleared,1);
 const failing=new (core('MediaWiki').MediaWiki)({request:async()=>{throw Error('Public remote unavailable');},clearSession:async()=>{throw Error('Public local storage unavailable');}});
 await assert.rejects(failing.logout('en'),/local storage unavailable/);
});

test('confirmed logout retains local articles and remote-delete intent, disables account work across cold open and rejects late old responses',async()=>{
 const {library,storage}=await environment();await library.settings({...library.snapshot().settings,downloadSaved:false});await library.syncMutation('PublicFixture',state=>{state.saved[0].remoteId=7;state.lists[0].remoteId=1;state.readingSync.cursor='2020-01-01T00:00:00.000Z';});await library.requestReadingTeardown();
 const before=library.snapshot(),oldGeneration=before.readingSyncGeneration,claim=await library.claimReadingSyncRequest('PublicFixture',oldGeneration);
 await library.logoutReadingSync();const after=library.snapshot();assert.equal(after.readingSync.enabled,false);assert.equal(after.readingSync.cursor,'');assert.equal(after.readingSync.teardownPending,true);assert.equal(after.readingSync.signedOut,true);assert.equal(after.readingSync.attemptInProgress,false);assert.deepEqual(after.saved,before.saved);assert.deepEqual(after.lists,before.lists);
 await assert.rejects(library.syncMutation('PublicFixture',()=>{},oldGeneration),/account or session changed/);await library.completeReadingSyncRequest('PublicFixture',claim,oldGeneration);
 const cold=new Library(storage);await cold.open();await cold.recoverInterruptedReadingSync();assert.equal(core('ReadingSyncDemand').readingSyncHasWork(cold.snapshot().readingSync),false);assert.equal(core('ReadingSyncDemand').hasReadingSyncRecovery(cold.snapshot().readingSync),false);
 assert.equal(core('BackgroundWork').nextBackgroundAttempt(cold.snapshot(),{jobs:[]},[],Date.now()),null);
});

test('a real login restores account eligibility and clears the original login tombstone preferences without deleting local members',async()=>{
 const {library}=await environment();await library.syncMutation('PublicFixture',state=>{state.readingSync.deletedLists=[3];state.readingSync.deletedEntries=[{listId:1,entryId:7}];});
 const before=library.snapshot();await library.loginReadingSync('PublicFixture','en');const after=library.snapshot();assert.deepEqual(after.readingSync.deletedLists,[]);assert.deepEqual(after.readingSync.deletedEntries,[]);assert.equal(after.readingSync.signedOut,false);assert.equal(core('ReadingSyncDemand').hasReadingSyncDemand(after.readingSync),true);assert.deepEqual(after.saved,before.saved);
});

test('the actual Runtime logout closes account eligibility before the remote call, and later signed-out manual or enable requests perform zero RPC',async()=>{
 const {library}=await environment();await library.requestReadingTeardown();
 const exports={},Stub=class{},native=new Proxy({},{get:()=>Stub});
 new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,'../app/Runtime.ets'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>{
  if(name.startsWith('../core/')&&['WikiModel','Library','ReadingListApi','ReadingListSync','ReadingListOriginConfig','ReadingSyncDemand','RemoteConfiguration','MediaWiki'].includes(name.slice('../core/'.length)))return core(name.slice('../core/'.length));return native;
 });
 const runtime=exports.Runtime;let accountCalls=0,logoutCalls=0,notificationsCleared=0;
 Object.assign(runtime,{library,foreground:true,syncingLists:false,listSyncTimer:-1,ready:Promise.resolve(),remoteConfiguration:undefined,changed:()=>{},notificationCache:{async clear(){notificationsCleared++;}},api:{async logout(){logoutCalls++;assert.equal(library.snapshot().readingSync.signedOut,true);assert.equal(library.snapshot().readingSync.enabled,false);},async user(){accountCalls++;throw Error('Signed-out user RPC forbidden');},async csrfToken(){accountCalls++;throw Error('Signed-out token RPC forbidden');}},http:{async request(){accountCalls++;throw Error('Signed-out REST forbidden');}}});
 await runtime.logout('en');assert.equal(logoutCalls,1);assert.equal(notificationsCleared,1);
 await runtime.syncLists();assert.equal(runtime.listSyncSkipped,true);await runtime.syncLists(true);assert.equal(runtime.listSyncSkipped,true);assert.equal(accountCalls,0);assert.equal(library.snapshot().readingSync.signedOut,true);assert.equal(library.snapshot().readingSync.enabled,false);assert.equal(library.snapshot().readingSync.teardownPending,true);assert.equal(runtime.listSyncTimer,-1);
});
