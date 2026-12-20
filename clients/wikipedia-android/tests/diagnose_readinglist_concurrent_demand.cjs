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
 if(name.startsWith('../core/')&&['WikiModel','Library','ReadingListApi','ReadingListSync','ReadingListOriginConfig','ReadingSyncDemand'].includes(name.slice('../core/'.length)))return core(name.slice('../core/'.length));return native;
});
const R=exportsObject.Runtime,expectFixed=process.argv[3]==='--expect-fixed';
const report={hostDiagnosticOnly:true,nativeClientPassed:false,applicationInstalled:false,canonicalCaseVerdict:false,sourceParityDefectObserved:false,productionClockModified:false};
(async()=>{
 let raw='',authorized=false,releaseFailure,firstRequest;const startedRequest=new Promise(resolve=>firstRequest=resolve),blockedResponse=new Promise(resolve=>releaseFailure=resolve),events=[],lists=[{id:1,default:true,name:'Saved',description:''}],entries=[];
 class Storage{async read(){return raw;}async write(value){raw=value;}}
 const initial=/Runtime\.library\s*=\s*(new Library\([^\n]+\));/.exec(source);assert.ok(initial);
 const library=new Function('Runtime','Library','NativeStateStorage','context','return '+initial[1])(R,core('Library').Library,Storage,{filesDir:'host-boundary'});
 Object.assign(R,{library,foreground:true,syncingLists:false,listSyncTimer:-1,ready:Promise.resolve(),operations:0,drained:[],changed:()=>{},reconcileOffline:async()=>{},
  api:{async user(){return{anonymous:false,name:'PermanentFixture'};},async csrfToken(){if(events.length)authorized=true;return'public-token';}},
  http:{async request(url,method,body){const parsed=new URL(url);events.push({at:Date.now(),method,path:parsed.pathname});
   if(events.length===1){firstRequest();await blockedResponse;return{status:401,body:JSON.stringify({errorKey:'notloggedin',detail:'Fixture expired'})};}
   assert.ok(authorized);
   if(method==='POST'&&parsed.pathname.endsWith('/setup'))return{status:200,body:'{}'};
   if(method==='GET'&&parsed.pathname.endsWith('/data/lists/'))return{status:200,body:JSON.stringify({lists,'continue-from':new Date().toISOString()})};
   if(method==='GET'&&parsed.pathname.endsWith('/entries/'))return{status:200,body:JSON.stringify({entries})};
   if(method==='POST'&&parsed.pathname.endsWith('/data/lists/')){const id=lists.length+1;lists.push({...JSON.parse(body),id});return{status:200,body:JSON.stringify({id})};}
   if(method==='GET'&&parsed.pathname.includes('/changes/since/'))return{status:200,body:JSON.stringify({lists,entries,'continue-from':new Date().toISOString()})};
   throw Error('Unexpected concurrent fixture protocol');
  }}
 });
 await library.open();const attempt=R.syncLists(true);await startedRequest;
 const claimed=library.snapshot().readingSync.attemptSequence;await library.createList('Concurrent genuine change');const requested=library.snapshot().readingSync.requestSequence;assert.ok(requested>claimed);assert.equal(R.listSyncTimer,-1);
 const releasedAt=Date.now();releaseFailure();await assert.rejects(attempt,/Fixture expired/);assert.ok(R.listSyncTimer>=0);assert.equal(library.snapshot().readingSync.attemptSequence,claimed);
 const deadline=Date.now()+6000;while(!library.snapshot().lists.some(x=>x.title==='Concurrent genuine change'&&x.remoteId>0)&&Date.now()<deadline)await new Promise(resolve=>setTimeout(resolve,20));
 assert.ok(library.snapshot().lists.some(x=>x.title==='Concurrent genuine change'&&x.remoteId>0));assert.equal(library.snapshot().readingSync.attemptSequence,requested);assert.equal(library.snapshot().readingSync.requestSequence,requested);assert.equal(R.listSyncTimer,-1);
 Object.assign(report,{passed:true,hostReproductionCompleted:true,syntheticNetworkOnly:true,actualRuntimeAndLibrary:true,oldClaimPreserved:claimed,newRequestPreserved:requested,actualUserChangeDuringFailedAttemptSyncs:true,actualTimerElapsedMillis:Date.now()-releasedAt,automaticRetryFromPendingData:false,requestCount:events.length});
})().catch(error=>{report.passed=false;report.errorType=error.name;report.error=error.message;process.exitCode=1;}).finally(()=>{if(R.listSyncTimer>=0)clearTimeout(R.listSyncTimer);fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));console.log(JSON.stringify(report));});
