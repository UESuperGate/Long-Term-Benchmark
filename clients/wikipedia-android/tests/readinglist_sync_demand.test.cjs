'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.join(__dirname,'../harmony/entry/src/main/ets/core'),cache=new Map();
function core(name){if(cache.has(name))return cache.get(name);const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,name+'.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>core(name.replace('./','')));cache.set(name,exports);return exports;}
const {Library}=core('Library'),{hasReadingSyncDemand}=core('ReadingSyncDemand');
const page={language:'en',title:'Public_fixture',pageId:1,revision:1,description:'',thumbnail:''};
function setup(){let raw='',gate=null,fail=false;const storage={read:async()=>raw,write:async value=>{if(gate)await gate;if(fail)throw Error('fixture write failed');raw=value;}};return{library:new Library(storage),storage,setGate:value=>gate=value,setFail:value=>fail=value};}
test('attempted failure data is not demand; actual changes persist new requests across cold opens',async()=>{
 const {library:l,storage}=setup();await l.open();await l.save(page);await l.enableReadingSync('PublicFixture','en');assert.ok(hasReadingSyncDemand(l.snapshot().readingSync));
 await l.claimReadingSyncRequest('PublicFixture');await l.completeReadingSyncRequest('PublicFixture',l.snapshot().readingSync.attemptSequence,l.snapshot().readingSyncGeneration);assert.equal(hasReadingSyncDemand(l.snapshot().readingSync),false);assert.equal(l.snapshot().readingSync.setupPending,true);
 await l.setOffline(page,true);await l.settings({...l.snapshot().settings,theme:'dark'});await l.recordVisit(page);assert.equal(hasReadingSyncDemand(l.snapshot().readingSync),false);
 await l.createList('Actual user change');assert.ok(hasReadingSyncDemand(l.snapshot().readingSync));const reopened=new Library(storage);await reopened.open();assert.ok(hasReadingSyncDemand(reopened.snapshot().readingSync));
 await reopened.claimReadingSyncRequest('PublicFixture');const claimed=reopened.snapshot().readingSync.attemptSequence;const coldClaimed=new Library(storage);await coldClaimed.open();assert.equal(hasReadingSyncDemand(coldClaimed.snapshot().readingSync),false);assert.equal(coldClaimed.snapshot().readingSync.attemptSequence,claimed);
});
test('a later concurrent user request cannot be consumed by an older in-flight claim',async()=>{
 const env=setup(),l=env.library;await l.open();await l.enableReadingSync('PublicFixture','en');let release;env.setGate(new Promise(resolve=>release=resolve));
 const claim=l.claimReadingSyncRequest('PublicFixture');await new Promise(resolve=>setImmediate(resolve));const changed=l.createList('Concurrent actual mutation');release();env.setGate(null);await Promise.all([claim,changed]);
 const config=l.snapshot().readingSync;assert.equal(config.requestSequence,2);assert.equal(config.attemptSequence,1);assert.ok(hasReadingSyncDemand(config));
});
test('login requests a server check without setup; wrong owner/session cannot consume a request',async()=>{
 const {library:l}=setup();await l.open();await l.loginReadingSync('PublicFixture','en');let config=l.snapshot().readingSync;assert.equal(config.setupPending,false);assert.ok(hasReadingSyncDemand(config));
 const oldGeneration=l.snapshot().readingSyncGeneration;await l.loginReadingSync('OtherPublicFixture','fr');await assert.rejects(l.claimReadingSyncRequest('PublicFixture',oldGeneration),/account or session changed/);assert.ok(hasReadingSyncDemand(l.snapshot().readingSync));
 await l.claimReadingSyncRequest('OtherPublicFixture',l.snapshot().readingSyncGeneration);assert.equal(hasReadingSyncDemand(l.snapshot().readingSync),false);
});
test('failed durable writes cannot publish a claim or request; legacy enabled state invents no demand',async()=>{
 const env=setup(),l=env.library;await l.open();await l.enableReadingSync('PublicFixture','en');env.setFail(true);await assert.rejects(l.claimReadingSyncRequest('PublicFixture'),/fixture write failed/);assert.ok(hasReadingSyncDemand(l.snapshot().readingSync));env.setFail(false);await l.claimReadingSyncRequest('PublicFixture');await l.completeReadingSyncRequest('PublicFixture',l.snapshot().readingSync.attemptSequence,l.snapshot().readingSyncGeneration);
 env.setFail(true);await assert.rejects(l.createList('Not committed'),/fixture write failed/);assert.equal(hasReadingSyncDemand(l.snapshot().readingSync),false);
 assert.equal(hasReadingSyncDemand({enabled:true,setupPending:true,deletedLists:[3],deletedEntries:[]}),false);
});

test('only an unfinished attempt is recovered by the next exclusive owner; completed 401 remains pending',async()=>{
 const {library:l,storage}=setup();await l.open();await l.enableReadingSync('PublicFixture','en');const generation=l.snapshot().readingSyncGeneration;await l.claimReadingSyncRequest('PublicFixture',generation);
 const nextOwner=new Library(storage);await nextOwner.open();assert.equal(nextOwner.snapshot().readingSync.attemptInProgress,true);assert.equal(hasReadingSyncDemand(nextOwner.snapshot().readingSync),false);
 await nextOwner.recoverInterruptedReadingSync();assert.ok(hasReadingSyncDemand(nextOwner.snapshot().readingSync));assert.equal(nextOwner.snapshot().readingSync.attemptInProgress,false);
 const retry=await nextOwner.claimReadingSyncRequest('PublicFixture',generation);await nextOwner.completeReadingSyncRequest('PublicFixture',retry,generation);
 const afterCompleted401=new Library(storage);await afterCompleted401.open();await afterCompleted401.recoverInterruptedReadingSync();assert.equal(afterCompleted401.snapshot().readingSync.setupPending,true);assert.equal(hasReadingSyncDemand(afterCompleted401.snapshot().readingSync),false);assert.equal(afterCompleted401.snapshot().readingSync.attemptInProgress,false);
});
test('an old completion cannot clear a newer attempt or discard concurrent unclaimed user work',async()=>{
 const {library:l}=setup();await l.open();await l.enableReadingSync('PublicFixture','en');const generation=l.snapshot().readingSyncGeneration;const first=await l.claimReadingSyncRequest('PublicFixture',generation);await l.createList('New while active');await l.completeReadingSyncRequest('PublicFixture',first,generation);assert.ok(hasReadingSyncDemand(l.snapshot().readingSync));
 const second=await l.claimReadingSyncRequest('PublicFixture',generation);await l.completeReadingSyncRequest('PublicFixture',first,generation);assert.equal(l.snapshot().readingSync.attemptInProgress,true);await l.completeReadingSyncRequest('PublicFixture',second,generation);assert.equal(l.snapshot().readingSync.attemptInProgress,false);
});
