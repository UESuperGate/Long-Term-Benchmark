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
 let raw='',authorized=false,tokens=0;const events=[],lists=[{id:1,default:true,name:'Saved',description:''}],entries=[];
 class Storage{async read(){return raw;}async write(value){raw=value;}}
 const initial=/Runtime\.library\s*=\s*(new Library\([^\n]+\));/.exec(source);assert.ok(initial,'Actual Runtime Library callback binding unavailable');
 const library=new Function('Runtime','Library','NativeStateStorage','context','return '+initial[1])(R,core('Library').Library,Storage,{filesDir:'host-boundary'});
 Object.assign(R,{library,foreground:true,syncingLists:false,listSyncTimer:-1,ready:Promise.resolve(),operations:0,drained:[],changed:()=>{},reconcileOffline:async()=>{},
  api:{async user(){return {anonymous:false,name:'PermanentFixture'};},async csrfToken(){tokens++;if(tokens===2)authorized=true;return 'public-fixture-'+tokens;}},
  http:{async request(url,method,body){const parsed=new URL(url);events.push({at:Date.now(),method,path:parsed.pathname});
   if(!authorized)return {status:401,body:JSON.stringify({errorKey:'notloggedin',detail:'Fixture authentication expired'})};
   if(method==='POST'&&parsed.pathname.endsWith('/setup'))return {status:200,body:'{}'};
   if(method==='GET'&&parsed.pathname.endsWith('/data/lists/'))return {status:200,body:JSON.stringify({lists,'continue-from':new Date().toISOString()})};
   if(method==='GET'&&parsed.pathname.includes('/changes/since/'))return {status:200,body:JSON.stringify({lists,entries,'continue-from':new Date().toISOString()})};
   if(method==='GET'&&parsed.pathname.endsWith('/entries/')){const id=Number(/\/(\d+)\/entries\/$/.exec(parsed.pathname)[1]);return {status:200,body:JSON.stringify({entries:entries.filter(x=>x.listId===id)})};}
   if(method==='POST'&&parsed.pathname.endsWith('/entries/')){const id=7+entries.length,listId=Number(/\/(\d+)\/entries\/$/.exec(parsed.pathname)[1]);entries.push({...JSON.parse(body),id,listId});return {status:200,body:JSON.stringify({id})};}
   if(method==='POST'&&parsed.pathname.endsWith('/data/lists/')){const id=lists.length+1;lists.push({...JSON.parse(body),id});return {status:200,body:JSON.stringify({id})};}
   throw new Error('Unexpected diagnostic protocol method');
  }}
 });
 await library.open();const page={language:'en',title:'Late_offline_completion',pageId:1,description:'',thumbnail:'',revision:1};await library.save(page);
 await assert.rejects(R.syncLists(true),/Fixture authentication expired/);assert.equal(tokens,2);assert.equal(R.listSyncTimer,-1);assert.equal(events.length,1);
 report.authFailurePendingWithNoImmediateRetry=true;
 const before=events.length,start=Date.now();await library.setOffline(page,true);report.localOfflineFlagScheduledSync=R.listSyncTimer>=0;
 if(expectFixed){await library.settings({...library.snapshot().settings,theme:'dark'});await library.recordVisit(page);await library.readingPosition(page,120);await library.addReadingTime(page,4);await library.setDownloadRequested(page,false);}
 const deadline=Date.now()+4000;while(events.length===before&&Date.now()<deadline)await new Promise(resolve=>setTimeout(resolve,20));
 report.observedAfterMillis=Date.now()-start;report.callsBeforeOfflineFlag=before;report.callsAfterOfflineFlag=events.length;
 report.sourceParityDefectObserved=events.length>before;report.manualRefreshInvokedDuringLocalObservation=false;report.manualRefreshInvokedAfterFailure=false;report.events=events;
 if(expectFixed){
  assert.equal(events.length,before,'Local-only data must leave failed sync pending');assert.equal(R.listSyncTimer,-1);
  assert.equal(library.snapshot().readingSync.setupPending,true);assert.equal(library.snapshot().saved[0].offline,true);assert.equal(library.snapshot().settings.theme,'dark');assert.equal(library.snapshot().history.length,1);
  report.localOfflineSettingsAndHistoryLeave401Pending=true;
  await R.syncLists();report.manualRefreshInvokedAfterFailure=true;assert.equal(library.snapshot().readingSync.setupPending,false);assert.ok(library.snapshot().saved[0].remoteId>0);report.manualRefreshStillCompletes=true;
  async function waitRealSync(check){const deadline=Date.now()+5000;while(!check()&&Date.now()<deadline)await new Promise(resolve=>setTimeout(resolve,20));assert.ok(check());}
  const changed=events.length;await library.createList('Changed by user');await waitRealSync(()=>library.snapshot().lists.some(x=>x.title==='Changed by user'&&x.remoteId>0));assert.ok(events.length>changed);report.actualUserListMutationAutomaticallySyncs=true;
  const named=library.snapshot().lists.find(x=>x.title==='Changed by user');const added=events.length;await library.save({...page,title:'User_added_member'},named.id);await waitRealSync(()=>library.snapshot().saved.some(x=>x.page.title==='User_added_member'&&x.remoteId>0));assert.ok(events.length>added);report.actualUserMembershipMutationAutomaticallySyncs=true;
  report.fixedRegressionPassed=true;
 }
 await new Promise(resolve=>setTimeout(resolve,100));if(R.listSyncTimer>=0)clearTimeout(R.listSyncTimer);
 report.hostReproductionCompleted=true;
})().catch(error=>{report.hostReproductionCompleted=false;report.errorType=error.name;report.error=error.message;process.exitCode=1;}).finally(()=>{
 if(R.listSyncTimer>=0)clearTimeout(R.listSyncTimer);fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));
 console.log(JSON.stringify({hostReproductionCompleted:report.hostReproductionCompleted,sourceParityDefectObserved:report.sourceParityDefectObserved,callsAfterOfflineFlag:report.callsAfterOfflineFlag,observedAfterMillis:report.observedAfterMillis,errorType:report.errorType}));
});
