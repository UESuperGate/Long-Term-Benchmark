'use strict';
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const source=path.join(__dirname,'../harmony/entry/src/main/ets/entryability/DownloadWorker.ets');
async function observe(workId,explicitDemand=false){
 let syncCalls=0,released=0;
 const state={settings:{downloadSaved:false},saved:[],readingSync:{enabled:true,owner:'PublicFixture',language:'en',setupPending:true,deletedLists:[],deletedEntries:[],cursor:'',requestSequence:explicitDemand?2:1,attemptSequence:1}};
 class EmptyQueue{async open(){}async retain(){}snapshot(){return [];}start(){}async idle(){}async pause(){}}
 class EmptyPreparation{async open(){}async reconcile(){}start(){}async idle(){}async pause(){}}
 const modules={
 '@ohos.WorkSchedulerExtensionAbility':{default:class{}},'../core/Offline':{Offline:EmptyQueue},
 '../platform/NativeStorage':{NativeStateStorage:class{},NativeResourceStorage:class{}},
 '../platform/DownloadLease':{DownloadLease:class{tryAcquire(){return true;}release(){released++;}}},
 '../platform/DownloadScheduler':{DownloadScheduler:{recover:async()=>{}}},
 '../platform/WikiHttp':{WikiHttp:class{cancel(){}async initialize(){}}},
 '../platform/DownloadTransport':{DownloadTransport:class{async open(){}}},
 '../core/Library':{Library:class{async open(){}async recoverInterruptedReadingSync(){}snapshot(){return structuredClone(state);}async claimReadingSyncRequest(){state.readingSync.attemptSequence=state.readingSync.requestSequence;return state.readingSync.attemptSequence;}async completeReadingSyncRequest(){state.readingSync.attemptInProgress=false;}}},
 '../core/MediaWiki':{MediaWiki:class{async user(){return{name:'PublicFixture',anonymous:false};}async csrfToken(){return'public-fixture-token';}}},
 '../core/SavedDownloads':{SavedDownloads:EmptyPreparation,retainedDownloadKeys:()=>[]},
 '../core/ReadingListApi':{ReadingListApi:class{}},
 '../core/ReadingListSync':{ReadingListSync:class{async run(){syncCalls++;}}}
 };
 const demandExports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/core/ReadingSyncDemand.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(demandExports,()=>({}));modules['../core/ReadingSyncDemand']=demandExports;const remoteExports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/core/RemoteConfiguration.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(remoteExports,()=>({}));modules['../core/RemoteConfiguration']=remoteExports;
 const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(source,'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>modules[name]||{});
 const worker=new exports.default();worker.context={filesDir:'/own',applicationInfo:{name:'own.bundle'}};worker.record=()=>{};worker.workId=workId;
 await worker.run();assert.equal(released,1);return syncCalls;
}
(async()=>{
 const result={hostControllerDiagnosticOnly:true,nativeOsCallbackInvoked:false,priorFailureStateRepresented:true,downloadRecoverySyncCalls:await observe(1042),periodicSyncCalls:await observe(1041),explicitDemandRecoverySyncCalls:await observe(1042,true)};
 result.passed=result.downloadRecoverySyncCalls===0&&result.periodicSyncCalls===1&&result.explicitDemandRecoverySyncCalls===1;
 console.log(JSON.stringify(result));if(!result.passed)process.exitCode=1;
})().catch(error=>{console.error(error.stack);process.exitCode=1;});
