'use strict';
// Actual production Agent + Offline; only native SDK/filesystem boundaries are
// modelled here. These tests never claim a real background/OS device verdict.
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
const root=path.join(__dirname,'../harmony/entry/src/main/ets'),cache=new Map();
function core(name){if(cache.has(name))return cache.get(name);const exports={};
 new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,'core',name+'.ts'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,value=>core(value.replace('./','')));cache.set(name,exports);return exports;}
const {Offline,DownloadError}=core('Offline');
const evidence=process.env.LTB_AGENT_TEST_EVIDENCE;assert.ok(evidence,'Use a fresh owned evidence directory');fs.mkdirSync(evidence,{recursive:true});
let caseNumber=0;
const tick=()=>new Promise(resolve=>setTimeout(resolve,5));
async function until(condition){for(let n=0;n<200;n++){if(condition())return;await tick();}assert.fail('Expected native-boundary transition did not occur');}
function harness(){
 const directory=path.join(evidence,'case-'+(++caseNumber));fs.mkdirSync(directory);
 const filesDir=path.join(directory,'private');fs.mkdirSync(filesDir);
 const calls=[],networks=[],tasks=new Map(),replies=new Map(),gates=new Map();let nextId=1,networkChecks=0,networkAllowed=true;
 const State={INITIALIZED:0,RUNNING:1,COMPLETED:2,FAILED:3,PAUSED:4,STOPPED:5,REMOVED:6,WAITING:7};
 const sdk={State,Action:{DOWNLOAD:0},Mode:{BACKGROUND:0},Network:{ANY:0,WIFI:1},
  async create(context,config){
   assert.equal(context.filesDir,filesDir);assert.ok(config.saveas.startsWith(filesDir));
   const id=String(nextId++),listeners=new Map();
   const info={tid:id,url:config.url,saveas:config.saveas,extras:config.extras,title:config.title,action:0,mode:0,mimeType:'',progress:{state:State.INITIALIZED,processed:0},faults:0,tries:0};
   const task={tid:id,config,info,on(name,callback){listeners.set(name,callback);},
    async start(){
     assert.ok(tasks.has(id));assert.equal(info.progress.state,State.INITIALIZED);info.progress.state=State.RUNNING;calls.push(['start',id,config.url]);
     (async()=>{
      const response=gates.has(config.url)?await gates.get(config.url).promise:replies.get(config.url);
      if(!tasks.has(id))return;
      if(!response)throw new Error('Unconfigured SDK resource');
      listeners.get('response')?.({statusCode:response.status||200,headers:new Map([['Content-Type',[response.mime||'application/octet-stream']],...Object.entries(response.headers||{}).map(([key,value])=>[key,[value]])])});
      if((response.status||200)>=300){info.progress.state=State.FAILED;return;}
      const bytes=Buffer.from(response.bytes||'');fs.mkdirSync(path.dirname(config.saveas),{recursive:true});fs.writeFileSync(config.saveas,bytes);
      info.mimeType=response.mime||'application/octet-stream';info.progress.processed=bytes.length;info.progress.state=State.COMPLETED;
     })().catch(()=>{if(tasks.has(id))info.progress.state=State.FAILED;});
    }};
   tasks.set(id,task);calls.push(['create',id,config.url]);networks.push({id,url:config.url,network:config.network});return task;
  },
  async getTask(context,id){assert.equal(context.filesDir,filesDir);return required(id);},
  async show(id){const info=required(id).info;return {...info,progress:{...info.progress}};},
  async remove(id){required(id);tasks.delete(id);calls.push(['remove',id]);},
  async search(){return [...tasks.keys()];}};
 function required(id){if(!tasks.has(id))throw Object.assign(new Error('No such task'),{code:21900006});return tasks.get(id);}
 const NativeFs={OpenMode:{READ_ONLY:1,READ_WRITE:2,CREATE:4,TRUNC:8,APPEND:16},accessSync:fs.existsSync,statSync:fs.statSync,mkdirSync:fs.mkdirSync,unlinkSync:fs.unlinkSync,
  openSync(file,mode){return {fd:fs.openSync(file,mode===1?'r':mode&16?'a+':mode&8?'w+':'r+')};},closeSync:file=>fs.closeSync(typeof file==='number'?file:file.fd),fsyncSync:fs.fsyncSync,
  writeSync(fd,value){return fs.writeSync(fd,typeof value==='string'?value:Buffer.from(value));},
  readSync(fd,buffer,options){return fs.readSync(fd,new Uint8Array(buffer),0,buffer.byteLength,options?.offset??null);}};
 class StateStorage{constructor(dir,name){this.file=path.join(dir,name);}async read(){return fs.existsSync(this.file)?fs.readFileSync(this.file,'utf8'):'';}async write(value){fs.writeFileSync(this.file+'.tmp',value);fs.renameSync(this.file+'.tmp',this.file);}}
 const fallback={async download(url){calls.push(['fallback',url]);return {bytes:new Uint8Array([9]).buffer,mime:'image/png',text:''};}};
 const exports={};
 new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,'platform/ArticleResourceAgent.ets'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>{
  if(name==='@ohos.request')return {default:{agent:sdk}};
  if(name==='@ohos.file.fs')return {default:NativeFs};
  if(name==='@ohos.util')return {default:{generateRandomUUID:()=>crypto.randomUUID(),TextDecoder:class{decodeWithStream(bytes){return Buffer.from(bytes).toString('utf8');}}}};
  if(name==='./NativeStorage')return {NativeStateStorage:StateStorage};
  if(name.startsWith('../core/'))return core(name.slice('../core/'.length));
  return {};
 });
 function agent(){return new exports.ArticleResourceAgent({filesDir},fallback,async()=>{networkChecks++;if(!networkAllowed)throw new DownloadError('Waiting for network',true,60000,true);});}
 function gate(url){let resolve;const promise=new Promise(done=>{resolve=done;});gates.set(url,{promise,resolve});return value=>{gates.delete(url);resolve(value);};}
 function storage(){let value='';return {async read(){return value;},async write(next){value=next;}};}
 function resources(){const entries=new Map();return {entries,async put(url,bytes,mime){const key=crypto.createHash('sha256').update(Buffer.from(bytes)).digest('hex');entries.set(key,Buffer.from(bytes));return {url,key,bytes:bytes.byteLength,mime};},async verify(record){return entries.has(record.key)&&crypto.createHash('sha256').update(entries.get(record.key)).digest('hex')===record.key;},async collect(keys){for(const key of entries.keys())if(!keys.includes(key))entries.delete(key);}};}
 function document(title,html){return {page:{language:'en',title,pageId:1,revision:1,description:'',thumbnail:''},html,format:'fixture',sections:[],media:[]};}
 return {directory,filesDir,sdk,State,tasks,calls,networks,replies,gate,agent,storage,resources,document,
  networkChecks:()=>networkChecks,denyNetwork:()=>{networkAllowed=false;},manifest:()=>JSON.parse(fs.readFileSync(path.join(filesDir,'offline-agent.json'),'utf8'))};
}

test('late CSS and MathJax edges receive real task IDs only after production parsing; ready waits for closure',async()=>{
 const h=harness(),agent=h.agent();await agent.open();
 const css='https://en.wikipedia.org/assets/base.css',nested='https://en.wikipedia.org/assets/nested.css',font='https://en.wikipedia.org/assets/font.woff2',image='https://en.wikipedia.org/assets/image.png';
 const math='https://en.wikipedia.org/api/rest_v1/data/javascript/mobile/mathjax',glyph=math+'/fonts/mathjax-test-font/svg/dynamic/latin.js';
 const release=h.gate(css);h.replies.set(nested,{mime:'text/css',bytes:'.b{background:url(image.png)}'});h.replies.set(font,{bytes:'font'});h.replies.set(image,{mime:'image/png',bytes:'image'});
 h.replies.set(math,{mime:'application/javascript',bytes:'fontName:"mathjax-test",DefaultFont:F; F.dynamicFiles=X.defineDynamicFiles([["latin",{a:1}]]);'});h.replies.set(glyph,{mime:'application/javascript',bytes:'glyph-data'});
 const disk=h.resources(),queue=new Offline(h.storage(),disk,agent);await queue.open();await queue.enqueue(h.document('Late_edges',`<link rel="stylesheet" href="${css}"><script src="${math}"></script>`),'https://en.wikipedia.org');queue.start();
 await until(()=>h.calls.some(row=>row[0]==='start'&&row[2]===css));
 assert.equal(queue.snapshot()[0].status,'downloading');assert.equal(h.calls.filter(row=>row[0]==='create').length,2);
 release({mime:'text/css',bytes:"@import 'nested.css';.a{background:url(font.woff2)}"});await queue.idle();
 const job=queue.snapshot()[0];assert.equal(job.status,'ready');assert.equal(job.resources.length,6);assert.ok(job.resources.every(row=>row.record));
 assert.equal(h.calls.filter(row=>row[0]==='create').length,6);assert.equal(h.calls.filter(row=>row[0]==='start').length,6);
 assert.equal(h.tasks.size,0);assert.deepEqual(h.manifest().entries,[]);assert.deepEqual(fs.readdirSync(path.join(h.filesDir,'offline-agent')),[]);
 await queue.pause();
});
test('forced owner grants ANY to shared native transfer; removing last forced owner revokes it before Wi-Fi re-registration',async()=>{
 const h=harness(),agent=h.agent();agent.wifiOnly=true;await agent.open();const url='https://en.wikipedia.org/assets/policy-shared.png',release=h.gate(url),queue=new Offline(h.storage(),h.resources(),agent);
 await queue.open();await queue.enqueue(h.document('Normal',`<img src="${url}">`),'https://en.wikipedia.org');await queue.enqueue(h.document('Forced',`<img src="${url}">`),'https://en.wikipedia.org',true);queue.start();
 await until(()=>h.calls.some(row=>row[0]==='start'));const original=h.manifest().entries[0],oldId=original.id;assert.equal(h.tasks.get(oldId).config.network,h.sdk.Network.ANY);assert.equal(original.wifiOnly,false);
 await queue.remove('en:Forced');assert.equal(h.tasks.has(oldId),false);assert.equal(h.manifest().entries[0].file,original.file);await queue.idle();assert.equal(queue.snapshot()[0].status,'waiting');
 await queue.retry('en:Normal');await until(()=>h.calls.filter(row=>row[0]==='start').length===2);const next=h.manifest().entries[0];assert.notEqual(next.id,oldId);assert.equal(next.file,original.file);assert.equal(h.tasks.get(next.id).config.network,h.sdk.Network.WIFI);
 release({mime:'image/png',bytes:'shared policy bytes'});await queue.idle();assert.equal(queue.snapshot()[0].status,'ready');assert.equal(h.tasks.size,0);fs.writeFileSync(path.join(h.directory,'policy-model-evidence.json'),JSON.stringify({nativeBoundaryModelOnly:true,original,next,configs:h.networks,actualSdkExecuted:false},null,2));await queue.pause();
});
test('forced dynamic CSS graph survives cold index while ordinary downloads stay gated by automatic=false',async()=>{
 const h=harness(),agent=h.agent();agent.wifiOnly=true;await agent.open();const css='https://en.wikipedia.org/assets/forced.css',image='https://en.wikipedia.org/assets/forced.png',ordinary='https://en.wikipedia.org/assets/ordinary.png';
 h.replies.set(css,{mime:'text/css',bytes:`.a{background:url(${image})}`});h.replies.set(image,{mime:'image/png',bytes:'forced bytes'});h.replies.set(ordinary,{mime:'image/png',bytes:'ordinary bytes'});
 const store=h.storage(),objects=h.resources(),queue=new Offline(store,objects,agent);await queue.open();await queue.setAutomaticEnabled(false);await queue.enqueue(h.document('Ordinary',`<img src="${ordinary}">`),'https://en.wikipedia.org');await queue.enqueue(h.document('Forced_graph',`<link rel="stylesheet" href="${css}">`),'https://en.wikipedia.org',true);queue.start();await queue.idle();
 fs.writeFileSync(path.join(h.directory,'policy-model-evidence.json'),JSON.stringify({nativeBoundaryModelOnly:true,configs:h.networks,queue:queue.snapshot(),actualSdkExecuted:false},null,2));
 assert.equal(queue.snapshot().find(job=>job.key==='en:Forced graph').status,'ready');assert.equal(queue.snapshot().find(job=>job.key==='en:Ordinary').status,'queued');assert.equal(h.calls.filter(row=>row[0]==='create').length,2);assert(h.networks.every(row=>row.network===h.sdk.Network.ANY));assert(!h.calls.some(row=>row[2]===ordinary));assert.equal(agent.wifiOnly,true);await queue.pause();
 const reopenedAgent=h.agent();reopenedAgent.wifiOnly=true;await reopenedAgent.open();const reopened=new Offline(store,objects,reopenedAgent);await reopened.open();await reopened.setAutomaticEnabled(false);assert.equal(reopened.snapshot().find(job=>job.key==='en:Forced graph').forcedSave,true);reopened.start();await reopened.idle();assert(!h.calls.some(row=>row[2]===ordinary));await reopened.pause();
});
test('policy withdrawal preserves a completed actual system file without new network or task id',async()=>{
 const h=harness(),agent=h.agent();agent.wifiOnly=true;await agent.open();const url='https://en.wikipedia.org/assets/completed-policy.png';h.replies.set(url,{mime:'image/png',bytes:'completed under consent'});
 await agent.retain([url],[url]);const first=await agent.download(url),entry=h.manifest().entries[0];assert.equal(h.tasks.get(entry.id).config.network,h.sdk.Network.ANY);
 await agent.retain([url],[]);h.denyNetwork();assert.equal(Buffer.from((await agent.download(url)).bytes).toString(),'completed under consent');assert.equal(h.manifest().entries[0].id,entry.id);assert.equal(h.calls.filter(row=>row[0]==='create').length,1);assert.equal(first.bytes.byteLength,23);await agent.committed(url);
});
test('failed forced-policy promotion rolls memory back before any native policy or task can change',async()=>{
 const h=harness(),agent=h.agent();agent.wifiOnly=true;await agent.open();const base=h.storage();let fail=false;
 const store={read:()=>base.read(),write:async value=>{if(fail)throw Error('disk full');await base.write(value);}};
 const queue=new Offline(store,h.resources(),agent),doc=h.document('Atomic_force','<img src="https://en.wikipedia.org/assets/atomic.png">');await queue.open();await queue.enqueue(doc,'https://en.wikipedia.org');const before=queue.snapshot(),diskBefore=await base.read();fail=true;
 await assert.rejects(queue.enqueue(doc,'https://en.wikipedia.org',true),/disk full/);assert.deepEqual(queue.snapshot(),before);assert.equal(await base.read(),diskBefore);assert.equal(h.tasks.size,0);assert.equal(h.calls.length,0);
 fail=false;await queue.enqueue(doc,'https://en.wikipedia.org',true);assert.equal(queue.snapshot()[0].forcedSave,true);assert.equal(JSON.parse(await base.read()).jobs[0].forcedSave,true);assert.equal(h.tasks.size,0);await queue.pause();
});

test('cold owner adopts completed system file with the same task ID and no new network request',async()=>{
 const h=harness(),first=h.agent();await first.open();const url='https://en.wikipedia.org/assets/cold.png',release=h.gate(url);
 const pending=first.download(url).then(value=>value,error=>error);await until(()=>h.calls.some(row=>row[0]==='start'));
 const id=h.manifest().entries[0].id;await first.pause();assert.ok(await pending instanceof DownloadError);
 release({mime:'image/png',bytes:'persisted bytes'});await until(()=>h.tasks.get(id).info.progress.state===h.State.COMPLETED);
 h.denyNetwork();const checks=h.networkChecks(),second=h.agent();await second.open();const reply=await second.download(url);
 assert.equal(Buffer.from(reply.bytes).toString(),'persisted bytes');assert.equal(h.networkChecks(),checks);
 assert.equal(h.manifest().entries[0].id,id);assert.equal(h.calls.filter(row=>row[0]==='create').length,1);assert.equal(h.calls.filter(row=>row[0]==='start').length,1);
 await second.committed(url);assert.equal(h.tasks.size,0);
});

test('create-to-persist crash recovers its UUID-marked initialized task without touching gallery tasks',async()=>{
 const h=harness(),file=crypto.randomUUID(),url='https://en.wikipedia.org/assets/orphan.png';
 fs.mkdirSync(path.join(h.filesDir,'offline-agent'));fs.writeFileSync(path.join(h.filesDir,'offline-agent.json'),JSON.stringify({schema:1,entries:[{url,file,id:'',wifiOnly:false}]}));
 const task=await h.sdk.create({filesDir:h.filesDir},{url,saveas:path.join(h.filesDir,'offline-agent',file),extras:{wikipediaArticleResource:file}});
 const gallery=await h.sdk.create({filesDir:h.filesDir},{url:'https://upload.wikimedia.org/gallery.png',saveas:path.join(h.filesDir,'gallery'),extras:{}});
 h.replies.set(url,{mime:'image/png',bytes:'orphan recovered'});const agent=h.agent();await agent.open();assert.equal(h.manifest().entries[0].id,task.tid);
 assert.equal(Buffer.from((await agent.download(url)).bytes).toString(),'orphan recovered');assert.equal(h.calls.filter(row=>row[0]==='create').length,2);
 await agent.committed(url);assert.ok(h.tasks.has(gallery.tid));
});

test('cancelling one page preserves a running shared resource needed by another page',async()=>{
 const h=harness(),agent=h.agent();await agent.open();const url='https://en.wikipedia.org/assets/shared.png',release=h.gate(url);
 const queue=new Offline(h.storage(),h.resources(),agent);await queue.open();await queue.enqueue(h.document('One',`<img src="${url}">`),'https://en.wikipedia.org');await queue.enqueue(h.document('Two',`<img src="${url}">`),'https://en.wikipedia.org');queue.start();
 await until(()=>h.calls.some(row=>row[0]==='start'));await queue.cancel('en:One');assert.equal(h.tasks.size,1);
 release({mime:'image/png',bytes:'shared'});await queue.idle();
 assert.equal(queue.status({language:'en',title:'One'}),'cancelled');assert.equal(queue.status({language:'en',title:'Two'}),'ready');assert.equal(h.calls.filter(row=>row[0]==='start').length,1);assert.equal(h.tasks.size,0);await queue.pause();
});

test('remove cancels active and initialized tasks, and a late response cannot recreate the file or ready page',async()=>{
 const h=harness(),agent=h.agent();await agent.open();const url='https://en.wikipedia.org/assets/remove.png',second='https://en.wikipedia.org/assets/not-started.png',release=h.gate(url);
 const queue=new Offline(h.storage(),h.resources(),agent);await queue.open();await queue.enqueue(h.document('Remove',`<img src="${url}"><img src="${second}">`),'https://en.wikipedia.org');queue.start();
 await until(()=>h.calls.some(row=>row[0]==='start'));await queue.remove('en:Remove');await queue.idle();release({mime:'image/png',bytes:'late'});await tick();
 assert.equal(h.tasks.size,0);assert.deepEqual(queue.snapshot(),[]);assert.deepEqual(h.manifest().entries,[]);assert.deepEqual(fs.readdirSync(path.join(h.filesDir,'offline-agent')),[]);assert.equal(h.calls.filter(row=>row[0]==='start').length,1);await queue.pause();
});

test('real queue quota rejection cannot commit a native file as ready',async()=>{
 const h=harness(),agent=h.agent();await agent.open();const url='https://en.wikipedia.org/assets/quota.png';h.replies.set(url,{mime:'image/png',bytes:'too large'});
 const disk=h.resources(),queue=new Offline(h.storage(),disk,agent,()=>{},3);await queue.open();await queue.enqueue(h.document('Quota',`<img src="${url}">`),'https://en.wikipedia.org');queue.start();await queue.idle();
 assert.equal(queue.snapshot()[0].status,'failed');assert.match(queue.snapshot()[0].error,/storage limit/i);assert.equal(h.calls.filter(row=>row[0]==='start').length,1);assert.equal(queue.available({language:'en',title:'Quota'}),false);assert.equal(disk.entries.size,0);assert.equal(h.tasks.size,0);await queue.pause();
});

test('429 preserves durable 90-second global cooldown and never starts other initialized resources',async()=>{
 const h=harness(),agent=h.agent();await agent.open();const url='https://en.wikipedia.org/assets/rate.png',second='https://en.wikipedia.org/assets/queued.png';
 h.replies.set(url,{status:429,mime:'text/plain',bytes:'rate limited',headers:{'Retry-After':'90'}});
 const queue=new Offline(h.storage(),h.resources(),agent);await queue.open();await queue.enqueue(h.document('Rate',`<img src="${url}"><img src="${second}">`),'https://en.wikipedia.org');queue.start();await queue.idle();
 const job=queue.snapshot()[0];assert.equal(job.status,'failed');assert.ok(job.nextAttempt-Date.now()>89000);assert.equal(h.calls.filter(row=>row[0]==='start').length,1);assert.ok([...h.tasks.values()].every(task=>task.config.retry===false));
 await queue.cancel('en:Rate');assert.equal(h.tasks.size,0);await queue.pause();
});

test('large known graph has bounded native registrations and allocates later task IDs as commits free slots',async()=>{
 const h=harness(),agent=h.agent();await agent.open();const urls=Array.from({length:45},(_,n)=>'https://en.wikipedia.org/assets/bounded-'+n+'.png');
 for(const url of urls)h.replies.set(url,{mime:'image/png',bytes:url});await agent.prepare(urls);
 assert.equal(h.manifest().entries.length,45);assert.equal(h.manifest().entries.filter(row=>row.id).length,40);
 for(const url of urls){await agent.download(url);await agent.committed(url);}
 assert.equal(h.calls.filter(row=>row[0]==='create').length,45);assert.equal(h.tasks.size,0);assert.deepEqual(h.manifest().entries,[]);
});

test('malformed Retry-After preserves the real queue finite global cooldown and durable restart deadline',async()=>{
 const h=harness(),agent=h.agent();await agent.open();const url='https://en.wikipedia.org/assets/bad-retry.png';
 h.replies.set(url,{status:429,mime:'text/plain',bytes:'rate limited',headers:{'Retry-After':'invalid-http-date'}});
 const storage=h.storage(),queue=new Offline(storage,h.resources(),agent);await queue.open();await queue.enqueue(h.document('BadRetry',`<img src="${url}">`),'https://en.wikipedia.org');queue.start();await queue.idle();
 const job=queue.snapshot()[0];assert.equal(job.status,'failed');assert.ok(Number.isFinite(job.nextAttempt));assert.ok(job.nextAttempt-Date.now()>89000);
 const restored=new Offline(storage,h.resources(),agent);await restored.open();assert.equal(restored.snapshot()[0].nextAttempt,job.nextAttempt);
 await queue.cancel('en:BadRetry');await queue.pause();
});

test('actual Runtime user-save qualifies transfer before metadata, then stays backgrounded through late graph discovery and writer release',async()=>{
 const h=harness(),agent=h.agent();await agent.open();
 const exports={},Stub=class{},modules=new Proxy({},{get:()=>Stub});
 let held=true;const events=[];
 new Function('exports','require',ts.transpileModule(fs.readFileSync(path.join(root,'app/Runtime.ets'),'utf8'),{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText)(exports,name=>{
  if(name.startsWith('../core/')&&['Offline','WikiModel','Library','SavedDownloads','SaveArticleSheet'].includes(name.slice('../core/'.length)))return core(name.slice('../core/'.length));
  if(name==='../platform/PlacesLocation')return {PlacesLocation:{setForeground:()=>{}}};
  if(name==='../platform/DownloadScheduler')return {DownloadScheduler:{schedule:async()=>{assert.equal(held,false);events.push('scheduled');}}};
  return modules;
 });
 const R=exports.Runtime,library=new (core('Library').Library)(h.storage());await library.open();
 const savedDownloads=new (core('SavedDownloads').SavedDownloads)(h.storage(),()=>R.updateTransfer());
 const queue=new Offline(h.storage(),h.resources(),agent,()=>{R.updateTransfer();R.flagSync=R.flagSync.then(()=>R.syncOfflineFlags());});
 let infoResolve,articleResolve;const infoGate=new Promise(resolve=>{infoResolve=resolve;}),articleGate=new Promise(resolve=>{articleResolve=resolve;});
 const page={language:'en',title:'Home_before_metadata',pageId:8,revision:1,description:'',thumbnail:''};
 Object.assign(R,{foreground:true,retainedBackground:false,preparingDownloads:0,saveSheetPreparation:null,saveSheet:null,operations:0,drained:[],
  lifecycle:Promise.resolve(),ready:Promise.resolve(),transferUpdates:Promise.resolve(),flagSync:Promise.resolve(),context:{filesDir:h.filesDir,applicationInfo:{name:'test.bundle'}},
  library,offline:queue,savedDownloads,changed:()=>{},activeDocument:null,documents:{remove:async()=>{}},downloadTransport:{checkNetwork:async()=>{}},
  api:{pageInfo:()=>infoGate,article:async()=>{assert.equal(R.foreground,false,'The actual metadata actor should start after suspend');events.push('metadata');return articleGate;},origin:()=> 'https://en.wikipedia.org'},
  pronunciation:{stop:async()=>{}},saveEditingState:async()=>{},flushVisitTimeSpent:async()=>{},flushReadingPosition:async()=>{},
  lease:{release:()=>{held=false;events.push('released');}},
  transfer:{active:false,async start(){assert.equal(R.foreground,true,'Transfer must be qualified while foreground');this.active=true;events.push('transfer-start');},async progress(){},async stop(){this.active=false;events.push('transfer-stop');}}
 });
 await Promise.all([savedDownloads.open(),queue.open()]);
 const css='https://en.wikipedia.org/assets/home.css',font='https://en.wikipedia.org/assets/home.woff2',release=h.gate(css);h.replies.set(font,{bytes:'font after background'});
 const opening=R.openSaveArticleSheet(page);await until(()=>R.transfer.active);R.suspend();assert.equal(R.foreground,false);assert.equal(held,true);
 infoResolve(page);await opening;await R.ready;
 assert.deepEqual(events.slice(0,2),['transfer-start','metadata']);assert.equal(R.retainedBackground,true);assert.equal(held,true);
 articleResolve({...h.document(page.title,`<link rel="stylesheet" href="${css}">`),page});
 await until(()=>h.calls.some(row=>row[0]==='start'&&row[2]===css));assert.equal(queue.available(page),false);assert.equal(R.foreground,false);
 release({mime:'text/css',bytes:'.late{src:url(home.woff2)}'});
 await until(()=>queue.available(page));await queue.idle();await until(()=>!held);
 assert.equal(R.foreground,false);assert.equal(library.snapshot().saved[0].offline,true);assert.equal(h.tasks.size,0);
 assert.ok(events.indexOf('transfer-start')<events.indexOf('metadata'));assert.ok(events.includes('released'));assert.equal(R.retainedBackground,false);
});

test('explicit loopback transport keeps canonical graph identity and cold native task ownership',async()=>{
 const config=core('ResourceTransportOriginConfig'),original=config.RESOURCE_TRANSPORT_ORIGIN_OVERRIDE;
 try{
  config.RESOURCE_TRANSPORT_ORIGIN_OVERRIDE='https://outside.example';assert.throws(()=>config.resourceTransportUrl('https://en.wikipedia.org/a'),/loopback/);
  config.RESOURCE_TRANSPORT_ORIGIN_OVERRIDE='http://127.0.0.1:52716';
  const h=harness(),url='https://en.wikipedia.org/assets/routed.png',wire=config.resourceTransportUrl(url);h.replies.set(wire,{mime:'image/png',bytes:'routed bytes'});
  const first=h.agent();await first.open();await first.download(url);const id=h.manifest().entries[0].id;await first.pause();
  assert.equal(h.manifest().entries[0].url,url);assert.equal(h.tasks.get(id).info.url,wire);
  const second=h.agent();await second.open();assert.equal(h.manifest().entries[0].id,id);assert.equal(Buffer.from((await second.download(url)).bytes).toString(),'routed bytes');
  assert.equal(h.calls.filter(row=>row[0]==='create').length,1);await second.committed(url);
 }finally{config.RESOURCE_TRANSPORT_ORIGIN_OVERRIDE=original;}
});
