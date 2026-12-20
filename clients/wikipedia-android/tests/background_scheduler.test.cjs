'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.join(__dirname,'../harmony/entry/src/main/ets');
function compile(file,requireModule,clock=Date){
 const exports={};new Function('exports','require','Date',ts.transpileModule(fs.readFileSync(path.join(root,file),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,requireModule,clock);return exports;
}
const cache=new Map();function core(name){if(!cache.has(name))cache.set(name,compile('core/'+name+'.ts',dependency=>core(dependency.replace('./',''))));return cache.get(name);}
const {nextBackgroundAttempt}=core('BackgroundWork');
const page={language:'en',title:'Earth'},saved={listId:0,page,downloadRequested:true};
function state(){return{saved:[saved],settings:{downloadSaved:true}};}

test('resource retries respect both persisted per-job and queue-wide cooldown deadlines',()=>{
 const library=state(),jobs=[{key:'en:Earth',status:'failed',nextAttempt:61000}];
 assert.equal(nextBackgroundAttempt(library,{jobs,nextDownloadAt:91000},[],1000),91000);
 assert.equal(nextBackgroundAttempt(library,{jobs,nextDownloadAt:0},[],1000),61000);
 jobs[0].status='queued';jobs[0].nextAttempt=0;
 assert.equal(nextBackgroundAttempt(library,{jobs,nextDownloadAt:91000},[],1000),91000);
});
test('metadata backoff, explicit removal and exhausted retries do not become immediate recoveries',()=>{
 const library=state(),intent={key:'en:Earth',excluded:false,attempts:1,nextAttempt:31000};
 assert.equal(nextBackgroundAttempt(library,{jobs:[]},[intent],1000),31000);
 intent.excluded=true;assert.equal(nextBackgroundAttempt(library,{jobs:[]},[intent],1000),null);
 intent.excluded=false;intent.attempts=5;assert.equal(nextBackgroundAttempt(library,{jobs:[]},[intent],1000),null);
 library.saved=[{...saved,downloadRequested:false}];
 assert.equal(nextBackgroundAttempt(library,{jobs:[{key:'en:Earth',status:'queued'}]},[],1000),null);
});
test('earliest eligible resource or metadata wins without scheduling completed or terminal jobs',()=>{
 const library=state();library.saved.push({listId:1,page:{language:'fr',title:'Paris'}});
 const offline={jobs:[{key:'en:Earth',status:'failed',nextAttempt:91000}]};
 assert.equal(nextBackgroundAttempt(library,offline,[{key:'fr:Paris',excluded:false,attempts:1,nextAttempt:31000}],1000),31000);
 library.saved=[saved];offline.jobs[0].nextAttempt=0;
 assert.equal(nextBackgroundAttempt(library,offline,[],1000),null);
 offline.jobs[0].status='ready';assert.equal(nextBackgroundAttempt(library,offline,[],1000),null);
});
test('only an explicit unclaimed reading-list request can shorten resource backoff',()=>{
 const library=state();library.readingSync={enabled:true,requestSequence:2,attemptSequence:1};
 assert.equal(nextBackgroundAttempt(library,{jobs:[{key:'en:Earth',status:'failed',nextAttempt:91000}]},[],1000),1000);
 assert.equal(nextBackgroundAttempt(library,{jobs:[{key:'en:Earth',status:'failed',nextAttempt:91000}]},[],1000,false),91000);
 assert.equal(nextBackgroundAttempt(library,{jobs:[{key:'en:Earth',status:'ready'}]},[],1000,false),null);
 library.readingSync.attemptSequence=2;
 assert.equal(nextBackgroundAttempt(library,{jobs:[{key:'en:Earth',status:'failed',nextAttempt:91000}]},[],1000),91000);
 assert.equal(nextBackgroundAttempt(library,{jobs:[{key:'en:Earth',status:'ready'}]},[],1000),null);
});
test('actual scheduling boundary converts durable deadline to relative OS delay and reads without queue writes',async()=>{
 const events=[],library=state(),values={'library.json':library,'offline.json':{jobs:[{key:'en:Earth',status:'failed',nextAttempt:91000}],nextDownloadAt:91000}};
 const api={NetworkType:{NETWORK_TYPE_WIFI:1,NETWORK_TYPE_ANY:0},obtainAllWorks:async()=>[{workId:1041,networkType:0,repeatCycleTime:7200000},{workId:1042}],stopWork:(work,remove)=>events.push(['stop',work.workId,remove]),startWork:work=>events.push(['start',work])};
 class Storage{constructor(dir,name='library.json'){this.name=name;}async read(){events.push(['read',this.name]);return values[this.name]?JSON.stringify(values[this.name]):'';}async write(raw){assert.equal(this.name,'download-scheduler-observation.json');events.push(['observation',JSON.parse(raw)]);}}
 const {DownloadScheduler}=compile('platform/DownloadScheduler.ets',name=>{
  if(name==='@ohos.resourceschedule.workScheduler')return{default:api};
  if(name==='@ohos.bundleState')return{default:{queryAppUsagePriorityGroup:async()=>202}};
  if(name==='./NativeStorage')return{NativeStateStorage:Storage};
  if(name==='../core/BackgroundWork')return core('BackgroundWork');return{};
 },{now:()=>1000});
 await DownloadScheduler.schedule('test.bundle',false,true,'/own');
 const pending=events.find(row=>row[0]==='start')[1];
 assert.equal(pending.workId,1042);assert.equal(pending.earliestStartTime,90000);assert.equal(pending.isPersisted,true);
 assert.deepEqual(events.filter(row=>row[0]==='stop'),[['stop',1042,true]]);
 events.length=0;await DownloadScheduler.recover('test.bundle','/own',120000);
 assert.equal(events.find(row=>row[0]==='start')[1].earliestStartTime,120000);
});
test('a new empty foreground registration postpones periodic execution instead of consuming the first OS dispatch budget',async()=>{
 const works=[];
 const api={NetworkType:{NETWORK_TYPE_WIFI:1,NETWORK_TYPE_ANY:0},obtainAllWorks:async()=>[],startWork:work=>works.push(work)};
 const {DownloadScheduler}=compile('platform/DownloadScheduler.ets',name=>name==='@ohos.resourceschedule.workScheduler'?{default:api}:{});
 await DownloadScheduler.schedule('fresh.bundle',false,false);
 assert.equal(works.length,1);assert.equal(works[0].workId,1041);
 assert.equal(works[0].earliestStartTime,7200000);assert.equal(works[0].repeatCycleTime,7200000);
 works.length=0;await DownloadScheduler.schedule('fresh.bundle',false,true,'',90000);
 assert.equal(works.find(work=>work.workId===1041).earliestStartTime,7200000);
 assert.equal(works.find(work=>work.workId===1042).earliestStartTime,90000);
});
test('real Worker lease-busy callback re-arms durable work while serializing consumed callback teardown',async()=>{
 const events=[];let worker;
 const {default:Worker}=compile('entryability/DownloadWorker.ets',name=>{
  if(name==='../platform/DownloadLease')return{DownloadLease:class{tryAcquire(){events.push('busy');return false;}}};
  if(name==='../platform/DownloadScheduler')return{DownloadScheduler:{recover:async(bundle,dir,delay,includeSync)=>{assert.ok(worker.active);assert.equal(bundle,'own.bundle');assert.equal(dir,'/own');assert.equal(delay,30000);assert.equal(includeSync,true);events.push('recover');}}};
  return{default:class{}};
 });
 worker=new Worker();worker.context={filesDir:'/own',applicationInfo:{name:'own.bundle'}};worker.record=event=>events.push(event);
 worker.onWorkStart({workId:1042});await worker.active;
 assert.ok(events.indexOf('lease_busy')<events.indexOf('recover'));assert.ok(events.includes('recovery_registered'));assert.equal(worker.active,null);
});
