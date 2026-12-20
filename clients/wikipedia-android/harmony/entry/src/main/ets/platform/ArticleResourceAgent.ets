import request from '@ohos.request';
import fs from '@ohos.file.fs';
import util from '@ohos.util';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@ohos.base';
import { DownloadError, DownloadReply } from '../core/Offline';
import { canonicalResource, trustedResource } from '../core/Reader';
import { isMathScript } from '../core/MathResources';
import { resourceTransportUrl } from '../core/ResourceTransportOriginConfig';
import { NativeStateStorage } from './NativeStorage';
import { WikiHttp } from './WikiHttp';

interface ResourceTask {url:string;file:string;id:string;wifiOnly:boolean;started?:number;}
interface ResourceTasks {schema:number;entries:ResourceTask[];}
interface ResourceTaskExtras {wikipediaArticleResource?:string;}
interface ResourceResponse {status:number;mime:string;retryAfter:number;location:string;}

// This manifest is written only while Runtime/DownloadWorker owns DownloadLease.
// Native callbacks update memory only; the system owns the individual byte files.
// Registration does not mean completion: Offline still parses the real bodies,
// discovers new edges, checks quota, hashes bytes and durably commits every edge.
export class ArticleResourceAgent {
  private state:ResourceTasks={schema:1,entries:[]};
  private store:NativeStateStorage;
  private directory:string;
  private operations:Promise<void>=Promise.resolve();
  private tasks:Map<string,request.agent.Task>=new Map();
  private responses:Map<string,ResourceResponse>=new Map();
  private paused:boolean=false;
  private opened:boolean=false;
  lastError:string='';
  wifiOnly:boolean=false;
  private forcedUrls:string[]=[];
  private context:common.Context;
  private fallback:WikiHttp;
  private network:(forcedSave:boolean)=>Promise<void>;
  constructor(context:common.Context,fallback:WikiHttp,network:(forcedSave:boolean)=>Promise<void>) {
    this.context=context;this.fallback=fallback;this.network=network;
    this.directory=context.filesDir+'/offline-agent';
    this.store=new NativeStateStorage(context.filesDir,'offline-agent.json');
  }
  private path(entry:ResourceTask):string {
    if(!/^[a-f0-9-]{36}$/.test(entry.file))throw new Error('Invalid offline transfer file');
    return this.directory+'/'+entry.file;
  }
  private owned(entry:ResourceTask):boolean {return this.state.entries.includes(entry);}
  private async serialize(action:()=>Promise<void>):Promise<void> {
    const next=this.operations.then(action);this.operations=next.catch(()=>{});await next;
  }
  private async persist():Promise<void> {await this.store.write(JSON.stringify(this.state));}
  private record(event:string,entry:ResourceTask|null=null):void {
    try {
      const path=this.context.filesDir+'/offline-agent-events.jsonl';
      const truncate=fs.accessSync(path) && fs.statSync(path).size>65536;
      const file=fs.openSync(path,fs.OpenMode.READ_WRITE|fs.OpenMode.CREATE|(truncate?fs.OpenMode.TRUNC:fs.OpenMode.APPEND));
      try{fs.writeSync(file.fd,JSON.stringify({at:Date.now(),event,id:entry?.id || '',file:entry?.file || '',wifiOnly:entry?.wifiOnly})+'\n');fs.fsyncSync(file.fd);}finally{fs.closeSync(file);}
    } catch(error){console.warn('Wikipedia transfer observation unavailable');}
  }
  private missingTask(error:Error):boolean {return (error as BusinessError).code===21900006;}
  private async forget(entry:ResourceTask,keepIntent:boolean=false):Promise<void> {
    if(entry.id){
      try{await request.agent.remove(entry.id);}catch(error){if(!this.missingTask(error as Error))throw error as Error;}
      this.tasks.delete(entry.id);this.responses.delete(entry.id);
    }
    const path=this.path(entry);if(fs.accessSync(path))fs.unlinkSync(path);
    this.record('removed',entry);
    if(keepIntent){entry.id='';entry.started=undefined;}
    else this.state.entries=this.state.entries.filter((item)=>item!==entry);
    await this.persist();
  }
  async open():Promise<void> {
    try {
      if(!fs.accessSync(this.directory))fs.mkdirSync(this.directory);
      const raw=await this.store.read();
      if(raw){
        const state=JSON.parse(raw) as ResourceTasks;
        if(state.schema!==1 || !Array.isArray(state.entries))throw new Error('Offline transfer index is damaged');
        const urls:string[]=[],files:string[]=[],ids:string[]=[];
        state.entries.forEach((entry)=>{
          if(!trustedResource(entry.url) || canonicalResource(entry.url)!==entry.url || typeof entry.id!=='string' || typeof entry.wifiOnly!=='boolean')throw new Error('Offline transfer index is invalid');
          this.path(entry);
          if(urls.includes(entry.url) || files.includes(entry.file) || entry.id && ids.includes(entry.id))throw new Error('Offline transfer index contains duplicate tasks');
          urls.push(entry.url);files.push(entry.file);if(entry.id)ids.push(entry.id);
        });this.state=state;
      }
      // A process can die between create() and persisting tid. Its durable
      // intent UUID in extras identifies that INITIALIZED task without guessing
      // another gallery/download task or granting arbitrary filesystem access.
      try {
        const ids=await request.agent.search({action:request.agent.Action.DOWNLOAD,mode:request.agent.Mode.BACKGROUND});
        for(const id of ids){
          const info=await request.agent.show(id),extras=info.extras as ResourceTaskExtras|undefined;
          const file=extras?.wikipediaArticleResource || '';
          if(!/^[a-f0-9-]{36}$/.test(file))continue;
          const entry=this.state.entries.find((item)=>item.file===file);
          if(entry && (!info.url || info.url===resourceTransportUrl(entry.url)) && (!entry.id || entry.id===id)){
            if(!entry.id){entry.id=id;this.record('adopted',entry);await this.persist();}
          }else{
            await request.agent.remove(id);
            if(!entry && fs.accessSync(this.directory+'/'+file))fs.unlinkSync(this.directory+'/'+file);
          }
        }
      }catch(error){this.record('orphan_scan_unavailable');}
      this.opened=true;this.lastError='';this.record('opened');
    }catch(error){this.opened=false;this.lastError='Offline downloads could not be restored. Reopen the app to try again.';}
  }
  private requireOpen():void {
    if(!this.opened)throw new DownloadError(this.lastError || 'Offline downloads are unavailable',true);
    if(this.paused)throw new DownloadError('Offline downloads paused',true,0,true);
  }
  private attach(entry:ResourceTask,task:request.agent.Task):void {
    if(this.tasks.has(entry.id))return;
    this.tasks.set(entry.id,task);const id=entry.id;
    task.on('response',(response:request.agent.HttpResponse)=>{
      if(!this.state.entries.some((item)=>item.id===id))return;
      const value:ResourceResponse={status:response.statusCode,mime:'',retryAfter:0,location:''};
      response.headers.forEach((values:string[],key:string)=>{
        const first=values[0] || '';
        if(key.toLowerCase()==='content-type')value.mime=first.split(';')[0].trim();
        if(key.toLowerCase()==='location')value.location=first;
        if(key.toLowerCase()==='retry-after'){
          const seconds=Number(first);const delay=Number.isFinite(seconds)?seconds*1000:Date.parse(first)-Date.now();
          if(Number.isFinite(delay))value.retryAfter=Math.max(0,delay);
        }
      });this.responses.set(id,value);
    });
  }
  private async allocate(entry:ResourceTask,force:boolean=false):Promise<void> {
    if(!this.owned(entry))throw new DownloadError('Offline download was cancelled',false,0,false,false,true);
    if(entry.id)return;
    if(this.state.entries.filter((item)=>!!item.id).length>=40 && force){
      for(const other of this.state.entries){
        if(other===entry || !other.id)continue;
        try {
          const info=await request.agent.show(other.id);
          if(info.progress.state===request.agent.State.INITIALIZED){await this.forget(other,true);break;}
        }catch(error){if(this.missingTask(error as Error)){await this.forget(other,true);break;}}
      }
    }
    if(this.state.entries.filter((item)=>!!item.id).length>=40)return;
    const extras:ResourceTaskExtras={wikipediaArticleResource:entry.file};
    const wifiOnly=this.requiresWifi(entry.url);
    const task=await request.agent.create(this.context,{action:request.agent.Action.DOWNLOAD,
      url:resourceTransportUrl(entry.url),saveas:this.path(entry),mode:request.agent.Mode.BACKGROUND,
      network:wifiOnly?request.agent.Network.WIFI:request.agent.Network.ANY,
      metered:true,roaming:true,retry:false,redirect:false,overwrite:true,
      timeout:{connectionTimeout:15,totalTimeout:45},extras:extras,
      title:'Wikipedia offline articles',description:'Resources for offline reading',
      headers:{'User-Agent':'WikipediaHarmonyBaseline/0.2 (Long-Term-Benchmark; source r/50566)','Cache-Control':'no-cache'}});
    entry.id=task.tid;entry.wifiOnly=wifiOnly;this.attach(entry,task);await this.persist();this.record('registered',entry);
  }
  private requiresWifi(url:string):boolean {return this.wifiOnly && !this.forcedUrls.includes(canonicalResource(url));}
  async prepare(values:string[]):Promise<void> {
    await this.serialize(async()=>{
      this.requireOpen();let changed=false;
      for(const value of values){
        const url=canonicalResource(value);if(!trustedResource(url))throw new Error('Untrusted article resource');
        if(!this.state.entries.some((entry)=>entry.url===url)){
          this.state.entries.push({url:url,file:util.generateRandomUUID(true),id:'',wifiOnly:this.requiresWifi(url)});changed=true;
        }
      }
      if(changed)await this.persist();
      // Bounded initialized tasks, not concurrent requests. Offline's existing
      // serial start and Commons pacing/global backoff remain authoritative.
      for(const value of values){
        if(this.paused)break;
        const entry=this.state.entries.find((item)=>item.url===canonicalResource(value));
        if(entry && !entry.id)await this.allocate(entry);
      }
    });
  }
  async committed(url:string):Promise<void> {
    await this.serialize(async()=>{const entry=this.state.entries.find((item)=>item.url===canonicalResource(url));if(entry)await this.forget(entry);});
  }
  async retain(values:string[],forcedValues:string[]=[]):Promise<void> {
    if(!this.opened)return;
    const urls=values.map((value)=>canonicalResource(value));
    await this.serialize(async()=>{
      this.forcedUrls=forcedValues.map((value)=>canonicalResource(value));
      for(const entry of this.state.entries.slice()){
        if(!urls.includes(entry.url)){await this.forget(entry);continue;}
        if(entry.id && entry.wifiOnly!==this.requiresWifi(entry.url)){
          try{const info=await request.agent.show(entry.id);if(info.progress.state!==request.agent.State.COMPLETED)await this.forget(entry,true);}
          catch(error){if(this.missingTask(error as Error))await this.forget(entry,true);else throw error as Error;}
        }
      }
    });
  }
  async retry(values:string[]):Promise<void> {
    if(!this.opened)return;
    const urls=values.map((value)=>canonicalResource(value));
    await this.serialize(async()=>{
      for(const entry of this.state.entries.slice()){
        if(!urls.includes(entry.url) || !entry.id)continue;
        try {
          const info=await request.agent.show(entry.id);
          if([request.agent.State.FAILED,request.agent.State.PAUSED,request.agent.State.STOPPED,request.agent.State.REMOVED].includes(info.progress.state))await this.forget(entry,true);
        }catch(error){if(this.missingTask(error as Error))await this.forget(entry,true);else throw error as Error;}
      }
    });
  }
  resume():void {this.paused=false;}
  async pause():Promise<void> {this.paused=true;await this.operations;}
  private read(entry:ResourceTask,mime:string):DownloadReply {
    const path=this.path(entry),size=fs.statSync(path).size;
    if(size>32*1024*1024)throw new DownloadError('An offline resource exceeds the download size limit',false);
    const bytes=new ArrayBuffer(size),file=fs.openSync(path,fs.OpenMode.READ_ONLY);
    try {
      let offset=0;
      while(offset<size){
        const chunk=new ArrayBuffer(Math.min(65536,size-offset)),count=fs.readSync(file.fd,chunk,{offset:offset});
        if(count<=0)throw new DownloadError('An offline resource is incomplete',true);
        new Uint8Array(bytes).set(new Uint8Array(chunk,0,count),offset);offset+=count;
      }
    }finally{fs.closeSync(file);}
    return {bytes:bytes,mime:mime,text:mime.includes('css') || mime.includes('json') || isMathScript(entry.url)?new util.TextDecoder().decodeWithStream(new Uint8Array(bytes)):''};
  }
  async download(value:string):Promise<DownloadReply> {
    this.requireOpen();const url=canonicalResource(value);await this.prepare([url]);
    const entry=this.state.entries.find((item)=>item.url===url);
    if(!entry)throw new DownloadError('Offline download was cancelled',false,0,false,false,true);
    await this.serialize(async()=>{await this.allocate(entry,true);});
    if(!entry.id)throw new DownloadError('Downloads are waiting for the system transfer service',true,30000,true);
    let info:request.agent.TaskInfo;
    try{info=await request.agent.show(entry.id);}
    catch(error){
      if(!this.missingTask(error as Error))throw error as Error;
      await this.serialize(async()=>{await this.forget(entry,true);await this.allocate(entry,true);});
      info=await request.agent.show(entry.id);
    }
    if(info.progress.state!==request.agent.State.COMPLETED && entry.wifiOnly!==this.requiresWifi(url)){
      await this.serialize(async()=>{if(!this.owned(entry))throw new DownloadError('Offline download was cancelled',false,0,false,false,true);await this.forget(entry,true);await this.allocate(entry,true);});
      info=await request.agent.show(entry.id);
    }
    if(!this.tasks.has(entry.id)){const task=await request.agent.getTask(this.context,entry.id);this.attach(entry,task);}
    if(info.progress.state!==request.agent.State.COMPLETED){
      await this.network(this.forcedUrls.includes(url));
      if(info.progress.state===request.agent.State.INITIALIZED){
        const task=this.tasks.get(entry.id);if(!task)throw new Error('Offline transfer task unavailable');
        await this.serialize(async()=>{
          this.requireOpen();if(!this.owned(entry))throw new DownloadError('Offline download was cancelled',false,0,false,false,true);
          await task.start();entry.started=Date.now();await this.persist();this.record('started',entry);
        });
      }
    }
    const started=Date.now();
    while(true){
      this.requireOpen();
      if(!this.owned(entry))throw new DownloadError('Offline download was cancelled',false,0,false,false,true);
      if(!entry.id)throw new DownloadError('Waiting for the updated network policy',true,0,true);
      const response=this.responses.get(entry.id);
      if(response && response.status>=300){
        await this.serialize(async()=>{await this.forget(entry);});
        if([301,302,303,307,308].includes(response.status) && response.location)return this.fallback.download(url);
        throw new DownloadError('Resource download failed: HTTP '+response.status,response.status===429 || response.status>=500,response.retryAfter,false,response.status===429);
      }
      info=await request.agent.show(entry.id);
      if(info.progress.processed>32*1024*1024){await this.serialize(async()=>{await this.forget(entry);});throw new DownloadError('An offline resource exceeds the download size limit',false);}
      if(info.progress.state===request.agent.State.COMPLETED){
        const mime=(response?.mime || info.mimeType || 'application/octet-stream').split(';')[0].trim();
        const result=this.read(entry,mime);this.record('completed',entry);return result;
      }
      if([request.agent.State.PAUSED,request.agent.State.STOPPED,request.agent.State.REMOVED].includes(info.progress.state))throw new DownloadError('The download was stopped. Tap Retry to start it again.',false,0,false,false,true);
      if(info.progress.state===request.agent.State.FAILED){
        await this.serialize(async()=>{await this.forget(entry);});
        // Missing response callbacks after process death cannot safely classify
        // an HTTP error as a successful resource or skip a possible rate limit.
        throw new DownloadError('The resource download was interrupted',true,90000,false,true);
      }
      if(info.progress.state===request.agent.State.WAITING)await this.network(this.forcedUrls.includes(url));
      if(Date.now()-started>45000){await this.serialize(async()=>{await this.forget(entry);});throw new DownloadError('The resource download timed out',true);}
      await new Promise<void>((resolve)=>setTimeout(resolve,100));
    }
  }
}
