// Native service contract tests. These mocks are not device regression evidence.
'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const ts=require(process.env.LTB_TYPESCRIPT||'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');
function setup(){
 const chunks=new Map(),files=new Map(),tasks=new Map(),timers=[],writes=[],reads=[],events=[],state={text:'',failPersist:false,picker:['destination']};let next=0;
 const nativeFs={OpenMode:{READ_ONLY:1,WRITE_ONLY:2,TRUNC:4},accessSync:p=>files.has(p),mkdirSync:p=>files.set(p,Buffer.alloc(0)),statSync:p=>({size:files.get(p).length}),unlinkSync:p=>{events.push('unlink');files.delete(p);},async open(p,mode){if(mode&4){files.set(p,Buffer.alloc(0));chunks.set(p,[]);}if(!files.has(p))throw Error('missing file');return {fd:p};},async close(){},async fsync(p){if(chunks.has(p)){files.set(p,Buffer.concat(chunks.get(p)));chunks.delete(p);}},async read(p,buffer,{offset,length}){reads.push(length);const source=files.get(p).subarray(offset,offset+length);new Uint8Array(buffer).set(source);return source.length;},async write(p,buffer){const bytes=Buffer.from(buffer).subarray(0,997);writes.push(bytes.length);chunks.get(p).push(bytes);return bytes.length;}};
 const State={INITIALIZED:0,WAITING:16,RUNNING:32,PAUSED:48,STOPPED:49,COMPLETED:64,FAILED:65,REMOVED:80};
 const agent={State,Action:{DOWNLOAD:0},Mode:{BACKGROUND:0},async create(context,config){const tid=String(++next),listeners={};const task={tid,config,info:{mimeType:'image/png',progress:{state:0,processed:0,sizes:[-1]},reason:''},on:(kind,callback)=>listeners[kind]=callback,async start(){assert(state.text.includes(tid),'persist before start');task.info.progress.state=32;},async pause(){task.info.progress.state=48;},async resume(){task.info.progress.state=32;},emit(kind){listeners[kind]?.();}};tasks.set(tid,task);files.set(config.saveas,Buffer.alloc(0));return task;},async getTask(context,id){if(!tasks.has(id))throw Error('expired');return tasks.get(id);},async show(id){if(!tasks.has(id))throw Error('expired');return tasks.get(id).info;},async remove(id){events.push('remove');tasks.delete(id);}};
 const modules={'@ohos.request':{default:{agent}},'@ohos.file.fs':{default:nativeFs},'@ohos.util':{default:{generateRandomUUID:()=>crypto.randomUUID()}},'@ohos.security.cryptoFramework':{default:{createMd(name){const hash=crypto.createHash(name.toLowerCase());return {async update({data}){hash.update(data);},async digest(){return {data:hash.digest()};}};}}},'@ohos.file.picker':{default:{DocumentViewPicker:class{async save(){return state.picker;}}}},'./NativeStorage':{NativeStateStorage:class{async read(){return state.text;}async write(text){if(state.failPersist)throw Error('disk full');state.text=text;}}},'../core/Media':{mediaDownload(d,title){return {url:d.url,filename:title.replace(/^File:/,'')};}},'../core/Reader':{trustedResource:u=>u.startsWith('https://upload.wikimedia.org/')}};
 function load(name){const source=fs.readFileSync(path.join(__dirname,'../harmony/entry/src/main/ets/platform/'+name+'.ets'),'utf8'),compiled=ts.transpileModule(source,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText,mod={exports:{}};new Function('require','module','exports','setTimeout',compiled)(n=>{if(!(n in modules))throw Error('Unexpected import '+n);return modules[n];},mod,mod.exports,fn=>{timers.push(fn);return timers.length;});return mod.exports;}
 modules['./MediaSave']=load('MediaSave');const {MediaDownloads}=load('MediaDownloads');
 const manager=()=>new MediaDownloads({filesDir:'/private'},()=>{});
 async function flush(m){while(timers.length)timers.shift()();await m.pending;}
 return {files,tasks,state,reads,writes,events,manager,flush,MediaSave:modules['./MediaSave'].MediaSave,State};
}
const details=(bytes=Buffer.from('original media'))=>({url:'https://upload.wikimedia.org/test.png',mime:'image/png',sizeBytes:bytes.length,sha1:crypto.createHash('sha1').update(bytes).digest('hex')});
test('system download survives a new manager, verifies original bytes and saves in bounded chunks',async()=>{
 const s=setup(),m=s.manager();await m.open();const data=Buffer.alloc(33*1048576+7,121),id=await m.enqueue(details(data),'File:large.png'),task=[...s.tasks.values()][0];
 assert.equal(task.config.mode,0);assert.equal(task.config.headers.Cookie,undefined);s.files.set(task.config.saveas,data);task.info.progress={state:s.State.COMPLETED,processed:data.length,sizes:[data.length]};
 const restored=s.manager();await restored.open();assert.equal(restored.snapshot()[0].status,'ready');assert(s.reads.every(n=>n<=65536));
 await restored.save(id);assert.deepEqual(s.files.get('destination'),data);assert(s.writes.every(n=>n<=997));
 s.state.picker=[];assert.equal(await restored.save(id),false);
});
test('pause, resume, cancel and retry retain task ownership across persisted state',async()=>{
 const s=setup(),m=s.manager();await m.open();const id=await m.enqueue(details(),'File:a.png');await m.control(id,'pause');assert.equal(m.snapshot()[0].status,'paused');await m.control(id,'resume');assert.equal(m.snapshot()[0].status,'downloading');await m.control(id,'cancel');assert.equal(m.snapshot()[0].status,'cancelled');assert.deepEqual(s.events,['remove','unlink']);await m.retry(id);assert.equal(s.tasks.size,1);assert.equal(m.snapshot().length,2);await m.control(id,'remove');assert.equal(m.snapshot().length,1);
});
test('bad content, truncated originals and checksum mismatches cannot become ready',async()=>{
 for(const [mime,bytes] of [['text/html',Buffer.from('original media')],['image/png',Buffer.from('short')],['image/png',Buffer.from('incorrect data')]]){
  const s=setup(),m=s.manager();await m.open();await m.enqueue(details(),'File:a.png');const task=[...s.tasks.values()][0];s.files.set(task.config.saveas,bytes);task.info.mimeType=mime;task.info.progress.state=s.State.COMPLETED;task.emit('completed');await s.flush(m);assert.equal(m.snapshot()[0].status,'failed');await assert.rejects(m.save(m.snapshot()[0].id),/not ready/);
 }
});
test('failure to persist a new task cancels it before network start',async()=>{
 const s=setup(),m=s.manager();await m.open();s.state.failPersist=true;await assert.rejects(m.enqueue(details(),'File:a.png'),/disk full/);assert.equal(s.tasks.size,0);assert.equal(m.snapshot().length,0);
});
test('cold launch starts only an initialized durable task, never a paused task',async()=>{
 const s=setup(),m=s.manager();await m.open();await m.enqueue(details(),'File:a.png');const task=[...s.tasks.values()][0];task.info.progress.state=s.State.INITIALIZED;
 await s.manager().open();assert.equal(task.info.progress.state,s.State.RUNNING);
 task.info.progress.state=s.State.PAUSED;const restored=s.manager();await restored.open();assert.equal(restored.snapshot()[0].status,'paused');assert.equal(task.info.progress.state,s.State.PAUSED);
});
test('external private-file corruption is rejected again before a picker can export it',async()=>{
 const s=setup(),m=s.manager();await m.open();const id=await m.enqueue(details(),'File:a.png'),task=[...s.tasks.values()][0];s.files.set(task.config.saveas,Buffer.from('original media'));task.info.progress.state=s.State.COMPLETED;task.emit('completed');await s.flush(m);assert.equal(m.snapshot()[0].status,'ready');
 s.files.set(task.config.saveas,Buffer.from('incorrect data'));await assert.rejects(m.save(id),/checksum/);assert.equal(m.snapshot()[0].status,'failed');assert(!s.files.has('destination'));
});
test('damaged task history cannot be silently replaced by a new download',async()=>{
 const s=setup();s.state.text='damaged history';const m=s.manager();await assert.rejects(m.open());await assert.rejects(m.enqueue(details(),'File:a.png'),/history is unavailable/);assert.equal(s.state.text,'damaged history');assert.equal(s.tasks.size,0);
});
