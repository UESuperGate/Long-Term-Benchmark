'use strict';
// Diagnostic only: actual Runtime + actual Library callback, native boundaries
// modelled. Uses real host timers and never returns a canonical/native verdict.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.join(__dirname,'../harmony/entry/src/main/ets'),out=process.argv[2];assert.ok(out);
const cache=new Map();function core(name){if(cache.has(name))return cache.get(name);const exports={};
 new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,'core',name+'.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>core(name.replace('./','')));cache.set(name,exports);return exports;}
const source=fs.readFileSync(path.join(root,'app/Runtime.ets'),'utf8'),exportsObject={},Stub=class{},native=new Proxy({},{get:()=>Stub});
new Function('exports','require',ts.transpileModule(source,{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exportsObject,name=>{
 if(name.startsWith('../core/')&&['WikiModel','Library','ReadingListApi','ReadingListSync','ReadingListOriginConfig','ReadingSyncDemand','RemoteConfiguration'].includes(name.slice('../core/'.length)))return core(name.slice('../core/'.length));return native;
});
const R=exportsObject.Runtime,expectFixed=process.argv[3]==='--expect-fixed';
const report={hostDiagnosticOnly:true,nativeClientPassed:false,applicationInstalled:false,canonicalCaseVerdict:false,sourceParityDefectObserved:false,productionClockModified:false};
const http=require('node:http'),net=require('node:net');
let server,origin,port;const journal=[];
(async()=>{
 const reserved=new Set((fs.readFileSync(path.resolve(__dirname,'../../../docs/parallel-runtime-ports-20261216.md'),'utf8').match(/\b\d{4,5}\b/g)||[]).map(Number));
 const lists=[{id:1,default:true,name:'Saved',description:''},{id:2,name:'Pending custom',description:''}],entries=[{id:7,listId:2,project:'https://en.wikipedia.org',title:'Paris'}];let nextId=3,teardownFailurePending=true;
 for(let attempt=0;attempt<50;attempt++){
  server=http.createServer(async(req,res)=>{
   const url=new URL(req.url,'http://localhost'),buffers=[];for await(const part of req)buffers.push(part);const raw=Buffer.concat(buffers).toString('utf8');let body={};try{body=raw?JSON.parse(raw):{};}catch{}
   journal.push({at:Date.now(),method:req.method,path:url.pathname,publicListName:body.name});res.setHeader('Content-Type','application/json');res.setHeader('Date',new Date().toUTCString());let response={};
   if(url.pathname==='/feed/configuration')response={androidv1:{disableReadingListSync:false}};
   else if(url.pathname==='/w/api.php'){
    const params=req.method==='POST'?new URLSearchParams(raw):url.searchParams;
    response=params.get('meta')?.includes('tokens')?{query:{tokens:{csrftoken:'public-fixture-token'}}}:{query:{userinfo:{id:71,name:'PermanentFixture',groups:[]}}};
   }else if(req.method==='POST'&&url.pathname.replace(/\/$/,'').endsWith('/setup')){res.statusCode=409;response={errorKey:'already-set-up',title:'Already setup'};}
   else if(req.method==='POST'&&url.pathname.replace(/\/$/,'').endsWith('/teardown')){if(teardownFailurePending){teardownFailurePending=false;res.statusCode=401;response={errorKey:'notloggedin',title:'Public fixture expired'};}else{lists.length=0;entries.length=0;response={};}}
   else if(req.method==='GET'&&/\/entries\/$/.test(url.pathname)){const id=Number(/\/(\d+)\/entries\/$/.exec(url.pathname)[1]);response={entries:entries.filter(row=>row.listId===id)};}
   else if(req.method==='GET')response={lists,entries,'continue-from':new Date().toISOString()};
   else if(req.method==='POST'&&url.pathname.replace(/\/$/,'')==='/api/rest_v1/data/lists'){const id=nextId++;lists.push({id,...body});response={id};}
   else{res.statusCode=500;response={errorKey:'unexpected-fixture-request'};}
   res.end(JSON.stringify(response));
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen({host:'127.0.0.1',port:0,exclusive:true},resolve);});port=server.address().port;
  if(!reserved.has(port))break;await new Promise(resolve=>server.close(resolve));server=null;
 }
 assert.ok(server&&port);origin='http://127.0.0.1:'+port;
 const transport={async request(url,method,body){assert.equal(new URL(url).origin,origin,'Only the explicit host fixture origin is permitted');const response=await fetch(url,{method,body:method==='GET'?undefined:body,headers:body?{'Content-Type':body.startsWith('{')?'application/json':'application/x-www-form-urlencoded'}:{}});return{status:response.status,body:await response.text(),date:response.headers.get('date')||''};}};
 core('ReadingListOriginConfig').READING_LIST_ORIGIN_OVERRIDE=origin;
 let raw='';class Storage{async read(){return raw;}async write(value){raw=value;}}
 const binding=/Runtime\.library\s*=\s*(new Library\([^\n]+\));/.exec(source);assert.ok(binding);
 const library=new Function('Runtime','Library','NativeStateStorage','context','return '+binding[1])(R,core('Library').Library,Storage,{filesDir:'host-boundary'});
 Object.assign(R,{library,foreground:false,changed:()=>{},syncingLists:false,listSyncTimer:-1});
 await library.open();await library.createList('Pending custom');await library.save({language:'en',title:'Paris',pageId:129,revision:194,description:'',thumbnail:''},1);await library.loginReadingSync('PermanentFixture','en');await library.syncMutation('PermanentFixture',state=>{state.lists[1].remoteId=2;state.lists[1].dirty=false;state.saved[0].remoteId=7;state.readingSync.cursor='2020-01-01T00:00:00.000Z';});
 async function configuration(flag,fetchedAt=Date.now()){const store=new (core('RemoteConfiguration').RemoteConfigurationStore)({read:async()=>JSON.stringify({schema:1,fetchedAt,raw:JSON.stringify({androidv1:{disableReadingListSync:flag}})}),write:async()=>{}});await store.open();return store;}
 Object.assign(R,{library,remoteConfiguration:await configuration(true),foreground:true,syncingLists:false,listSyncTimer:-1,ready:Promise.resolve(),operations:0,drained:[],changed:()=>{},reconcileOffline:async()=>{},api:new (core('MediaWiki').MediaWiki)(transport,origin),http:transport});
 const initial=library.snapshot();await R.syncLists();assert.equal(journal.length,0);assert.equal(R.listSyncSkipped,true);assert.equal(library.snapshot().readingSync.attemptInProgress,false);assert.equal(library.snapshot().readingSync.requestSequence,library.snapshot().readingSync.attemptSequence);assert.deepEqual(library.snapshot().saved,initial.saved);assert.deepEqual(library.snapshot().lists,initial.lists);assert.equal(library.snapshot().readingSync.cursor,initial.readingSync.cursor);
 await R.syncLists(true);assert.equal(journal.length,0);assert.equal(library.snapshot().readingSync.setupPending,true);assert.equal(library.snapshot().saved[0].remoteId,7);assert.equal(library.snapshot().readingSync.attemptInProgress,false);report.enabledSetupIntentRetainedWithoutNetwork=true;
 const refreshed=await configuration(true,0);R.remoteConfiguration=refreshed;await refreshed.refreshIfDue(async()=>{const response=await fetch(origin+'/feed/configuration');return response.text();});const before=journal.length;R.scheduleListSync();assert.equal(R.listSyncTimer,-1);const began=Date.now();await new Promise(resolve=>setTimeout(resolve,2250));assert.equal(journal.length,before);report.policyReenabledDoesNotResurrectConsumedRequest=true;report.realNoImplicitRetryMillis=Date.now()-began;
 await R.syncLists();assert.equal(R.listSyncSkipped,false);assert.equal(library.snapshot().readingSync.setupPending,false);assert.ok(journal.some(row=>row.path==='/w/api.php'));assert.ok(journal.some(row=>row.path.includes('/data/lists/')));report.manualRequestAfterPolicyReenableUsesRealHttp=true;
 const change=Date.now();await library.createList('New genuine mutation');const deadline=Date.now()+6000;while(!lists.some(row=>row.name==='New genuine mutation')&&Date.now()<deadline)await new Promise(resolve=>setTimeout(resolve,20));assert.ok(lists.some(row=>row.name==='New genuine mutation'));const posted=journal.find(row=>row.publicListName==='New genuine mutation');assert.ok(posted);report.newUserChangeActuallyUsesHttpMillis=posted.at-change;report.newUserChangeAutomaticallySyncs=true;
 const idleDeadline=Date.now()+5000;while(R.syncingLists&&Date.now()<idleDeadline)await new Promise(resolve=>setTimeout(resolve,10));assert.equal(R.syncingLists,false);
 R.remoteConfiguration=await configuration(true);const localBefore=library.snapshot(),requestsBeforeDelete=journal.length;await R.deleteRemoteLists();assert.equal(journal.length,requestsBeforeDelete);let pending=library.snapshot();assert.equal(pending.readingSync.enabled,false);assert.equal(pending.readingSync.teardownPending,true);assert.equal(pending.readingSync.attemptInProgress,false);assert.deepEqual(pending.saved,localBefore.saved);assert.deepEqual(pending.lists,localBefore.lists);report.remoteKillPreservesExplicitTeardownIntentAndIds=true;
 R.remoteConfiguration=await configuration(true,0);await R.remoteConfiguration.refreshIfDue(async()=>{const response=await fetch(origin+'/feed/configuration');return response.text();});await assert.rejects(R.syncLists(),/Public fixture expired/);assert.equal(journal.filter(row=>row.path.replace(/\/$/,'').endsWith('/teardown')).length,1);pending=library.snapshot();assert.equal(pending.readingSync.teardownPending,true);assert.equal(pending.readingSync.attemptInProgress,false);assert.equal(pending.readingSync.attemptSequence,pending.readingSync.requestSequence);assert.equal(pending.saved[0].remoteId,0);
 const failedRequests=journal.length;await library.setOffline(pending.saved[0].page,true);await library.recordVisit(pending.saved[0].page);const failObservedAt=Date.now();await new Promise(resolve=>setTimeout(resolve,2250));assert.equal(journal.length,failedRequests);report.completedTeardown401HasNoLocalEventRetryMillis=Date.now()-failObservedAt;report.teardown401RetainsPendingWithoutAutoRetry=true;
 const retained=library.snapshot();await R.syncLists();const removed=library.snapshot();assert.equal(removed.readingSync.enabled,false);assert.equal(removed.readingSync.teardownPending,false);assert.equal(removed.readingSync.attemptInProgress,false);assert.equal(removed.readingSync.cursor,retained.readingSync.cursor);assert.equal(removed.saved.length,retained.saved.length);assert.equal(removed.lists.length,retained.lists.length);assert.equal(lists.length,0);assert.equal(entries.length,0);report.manualTeardownAfter401UsesRealHttpAndPreservesLocalData=true;
 Object.assign(report,{passed:true,hostReproductionCompleted:true,actualHttpLoopback:true,externalBackendSynthetic:true,authenticatedNativeAccountProven:false,remoteKillReturnsSuccessWithZeroHttpRequests:true,pendingListsMembersIdsCursorPreserved:true,claimedWorkCompletesWithoutSpin:true,realHttpRequestCount:journal.length});
})().catch(error=>{report.passed=false;report.errorType=error.name;report.error=error.message;process.exitCode=1;}).finally(async()=>{
 if(R.listSyncTimer>=0)clearTimeout(R.listSyncTimer);
 if(server){server.closeAllConnections?.();await new Promise(resolve=>server.close(resolve));report.ownedHttpServerClosed=true;report.listenerAbsenceVerified=await new Promise(resolve=>{const socket=net.createConnection({host:'127.0.0.1',port});socket.setTimeout(500);socket.on('connect',()=>{socket.destroy();resolve(false);});socket.on('error',()=>resolve(true));socket.on('timeout',()=>{socket.destroy();resolve(false);});});}
 report.passed=report.passed&&report.ownedHttpServerClosed&&report.listenerAbsenceVerified;fs.writeFileSync(path.join(out,'requests.json'),JSON.stringify(journal,null,2));fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));console.log(JSON.stringify(report));if(!report.passed)process.exitCode=1;
});
