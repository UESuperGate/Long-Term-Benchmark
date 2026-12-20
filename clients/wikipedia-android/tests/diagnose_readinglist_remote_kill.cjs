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
(async()=>{
 let libraryRaw='';const store={read:async()=>libraryRaw,write:async value=>libraryRaw=value},library=new (core('Library').Library)(store);await library.open();await library.loginReadingSync('PermanentFixture','en');
 const configuration=new (core('RemoteConfiguration').RemoteConfigurationStore)({read:async()=>JSON.stringify({schema:1,fetchedAt:Date.now(),raw:'{"androidv1":{"disableReadingListSync":true}}'}),write:async()=>{throw Error('Read-only diagnostic');}});await configuration.open();assert.equal(configuration.readingListSyncDisabled(),true);
 let userCalls=0,tokenCalls=0,restCalls=0;Object.assign(R,{library,remoteConfiguration:configuration,foreground:true,syncingLists:false,listSyncTimer:-1,ready:Promise.resolve(),changed:()=>{},reconcileOffline:async()=>{},api:{async user(){userCalls++;return{anonymous:false,name:'PermanentFixture'};},async csrfToken(){tokenCalls++;return'public-fixture-token';}},http:{async request(url){restCalls++;const path=new URL(url).pathname;return{status:200,body:JSON.stringify(path.endsWith('/entries/')?{entries:[]}:{lists:[{id:1,default:true,name:'Saved',description:''}],'continue-from':new Date().toISOString()})};}}});
 await R.syncLists();Object.assign(report,{hostReproductionCompleted:true,passed:userCalls+tokenCalls+restCalls===0,sourceParityDefectObserved:userCalls+tokenCalls+restCalls>0,cachedRemoteKillFlag:true,actualRuntimeUserCalls:userCalls,actualRuntimeTokenCalls:tokenCalls,actualRuntimeRestCalls:restCalls,syntheticNetworkOnly:true,productionCodeChanged:false});
})().catch(error=>{report.hostReproductionCompleted=false;report.errorType=error.name;report.error=error.message;process.exitCode=1;}).finally(()=>{if(R.listSyncTimer>=0)clearTimeout(R.listSyncTimer);fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));console.log(JSON.stringify(report));if(!report.passed)process.exitCode=1;});
