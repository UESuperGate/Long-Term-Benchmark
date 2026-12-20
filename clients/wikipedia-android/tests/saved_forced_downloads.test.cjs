'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.join(__dirname,'../harmony/entry/src/main/ets'),cache=new Map();
function compile(file,modules){const exports={};new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,file),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,modules);return exports;}
function core(name){if(!cache.has(name))cache.set(name,compile('core/'+name+'.ts',value=>core(value.replace('./',''))));return cache.get(name);}
const {SavedDownloads}=core('SavedDownloads'),{DownloadError}=core('Offline'),{Library}=core('Library');
const page={language:'en',title:'Earth',revision:1,pageId:1,thumbnail:'',description:''};
const disk=()=>({value:'',async read(){return this.value;},async write(value){this.value=value;}});
test('forced metadata intent resumes after cold network loss with automatic downloads disabled',async()=>{
 const store=disk(),q=new SavedDownloads(store),saved=[{listId:0,page,downloadRequested:true}],jobs=[],forces=[];
 const env={saved:()=>saved,enabled:()=>false,jobs:()=>jobs,article:async(_page,force)=>{forces.push(force);throw new DownloadError('No network',true,60000,true);},enqueue:async(doc,force)=>jobs.push({key:'en:Earth',forcedSave:force,document:doc})};
 await q.reconcile(saved,false);q.start(env);await q.idle();assert.deepEqual(forces,[]);
 await q.request(page,false,true);q.start(env);await q.idle();assert.deepEqual(forces,[true]);assert.equal(q.snapshot()[0].forcedSave,true);assert.equal(q.snapshot()[0].waitingForNetwork,true);
 const reopened=new SavedDownloads(store);await reopened.open();await reopened.networkAvailable();env.article=async(_page,force)=>{forces.push(force);return{page,html:'',sections:[]};};reopened.start(env);await reopened.idle();assert.equal(jobs.length,1);assert.equal(jobs[0].forcedSave,true);assert.deepEqual(forces,[true,true]);
});
test('explicit removal clears forced intent and a late metadata result cannot resurrect it',async()=>{
 const store=disk(),q=new SavedDownloads(store),saved=[{listId:0,page,downloadRequested:true}],jobs=[];let release;
 const env={saved:()=>saved,enabled:()=>false,jobs:()=>jobs,article:()=>new Promise(resolve=>release=()=>resolve({page,html:'',sections:[]})),enqueue:async doc=>jobs.push(doc)};
 await q.reconcile(saved,false);await q.request(page,false,true);q.start(env);await new Promise(resolve=>setImmediate(resolve));await q.exclude(page);release();await q.idle();assert.equal(jobs.length,0);
 const reopened=new SavedDownloads(store);await reopened.open();await reopened.networkAvailable();reopened.start(env);await reopened.idle();assert.equal(reopened.pending(env),false);assert.equal(reopened.snapshot()[0].forcedSave,false);
});
function indexHelper(runtime){
 const source=fs.readFileSync(path.join(root,'pages/Index.ets'),'utf8'),start=source.indexOf('  private async confirmMobileDownload('),end=source.indexOf('  private async addSavedSelection(',start);let dialog;const exports={};
 new Function('exports','Runtime','AlertDialog',ts.transpileModule('export class Probe {\n'+source.slice(start,end)+'\n}',{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,runtime,{show:value=>dialog=value});
 const ui=new exports.Probe();ui.selectedPages=['en:Earth'];ui.action=work=>work();return{ui,dialog:()=>dialog};
}
test('actual Index mobile-data dialog Cancel makes no intent, task or preference change; positive consent scopes one request',async()=>{
 const calls=[],runtime={needsMobileDownloadConfirmation:async()=>true,requestSelectedOffline:async(keys,force)=>calls.push({keys,force}),wifiOnly:true};const h=indexHelper(runtime);
 await h.ui.saveSelectedOffline();assert.deepEqual(calls,[]);h.dialog().primaryButton.action();assert.deepEqual(calls,[]);assert.deepEqual(h.ui.selectedPages,['en:Earth']);
 await h.dialog().secondaryButton.action();assert.deepEqual(calls,[{keys:['en:Earth'],force:true}]);assert.equal(runtime.wifiOnly,true);assert.deepEqual(h.ui.selectedPages,[]);
});
test('actual Index on Wi-Fi does not invent metered consent',async()=>{
 const calls=[],h=indexHelper({needsMobileDownloadConfirmation:async()=>false,requestSelectedOffline:async(keys,force)=>calls.push({keys,force})});await h.ui.saveSelectedOffline();assert.equal(h.dialog(),undefined);assert.deepEqual(calls,[{keys:['en:Earth'],force:false}]);
});
test('actual Runtime persists only selected logical articles with forced metadata policy while global automatic flag stays false',async()=>{
 const Stub=class{},modules=new Proxy({},{get:()=>Stub}),{Runtime:R}=compile('app/Runtime.ets',name=>name==='../core/WikiModel'?core('WikiModel'):modules),store=disk(),library=new Library(disk());await library.open();await library.createList('Travel');await library.save(page,0);await library.save(page,1);await library.save({...page,title:'Other'},0);await library.settings({...library.snapshot().settings,downloadSaved:false,downloadWifiOnly:true});
 const savedDownloads=new SavedDownloads(store),jobs=[],network=[];await savedDownloads.open();
 Object.assign(R,{library,savedDownloads,api:{origin:()=> 'https://en.wikipedia.org',article:async value=>({page:value,html:'',sections:[]})},downloadTransport:{wifiOnly:true,checkNetwork:async force=>network.push(force)},offline:{snapshot:()=>jobs,enqueue:async(document,_origin,force)=>jobs.push({key:document.page.language+':'+document.page.title,document,forcedSave:force}),start:()=>{}}});
 await R.requestSelectedOffline(['en:Earth','en:Earth'],false);await savedDownloads.idle();assert.deepEqual(network,[true]);assert.equal(jobs.length,1);assert.equal(jobs[0].forcedSave,true);assert.equal(library.snapshot().settings.downloadSaved,false);assert.equal(R.downloadTransport.wifiOnly,true);assert.equal(savedDownloads.snapshot().length,1);
});
test('background plan includes forced work with automatic disabled and never grants policy to excluded or terminal work',()=>{
 const {nextBackgroundAttempt,hasForcedBackgroundWork}=core('BackgroundWork'),library={saved:[{listId:0,page,downloadRequested:true}],settings:{downloadSaved:false}};
 const intent={key:'en:Earth',forcedSave:true,excluded:false,attempts:0,nextAttempt:0};assert.equal(nextBackgroundAttempt(library,{jobs:[]},[intent],1000),1000);assert.equal(hasForcedBackgroundWork(library,{jobs:[]},[intent]),true);
 intent.excluded=true;assert.equal(nextBackgroundAttempt(library,{jobs:[]},[intent],1000),null);assert.equal(hasForcedBackgroundWork(library,{jobs:[]},[intent]),false);
 const job={key:'en:Earth',forcedSave:true,status:'failed',nextAttempt:91000};assert.equal(nextBackgroundAttempt(library,{jobs:[job],nextDownloadAt:121000},[],1000),121000);assert.equal(hasForcedBackgroundWork(library,{jobs:[job]},[]),true);job.status='cancelled';assert.equal(hasForcedBackgroundWork(library,{jobs:[job]},[]),false);
});
test('real scheduling boundary allows forced one-shot ANY without changing Wi-Fi periodic policy',async()=>{
 const works=[],api={NetworkType:{NETWORK_TYPE_ANY:0,NETWORK_TYPE_WIFI:1},obtainAllWorks:async()=>[],startWork:work=>works.push(work)};
 const {DownloadScheduler}=compile('platform/DownloadScheduler.ets',name=>name==='@ohos.resourceschedule.workScheduler'?{default:api}:{});
 await DownloadScheduler.schedule('test.bundle',true,true,'',90000,true);assert.equal(works.find(work=>work.workId===1041).networkType,1);assert.equal(works.find(work=>work.workId===1042).networkType,0);assert.equal(works.find(work=>work.workId===1042).earliestStartTime,90000);
});
