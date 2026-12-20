import { common } from '@kit.AbilityKit';
import request from '@ohos.request';
import fs from '@ohos.file.fs';
import crypto from '@ohos.security.cryptoFramework';
import util from '@ohos.util';
import { BusinessError } from '@ohos.base';
import { NativeStateStorage } from './NativeStorage';
import { MediaDetails } from '../core/WikiModel';
import { mediaDownload } from '../core/Media';
import { trustedResource } from '../core/Reader';
import { MediaSave } from './MediaSave';

export interface MediaJob {
  id:string; taskId:string; url:string; filename:string; status:string;
  received:number; total:number; error:string; expectedBytes:number; sha1:string;
}
interface MediaDownloadState {schema:number;jobs:MediaJob[];}

// The system transfer service owns the network request, including while the
// application process is absent. Only task IDs and owned private files persist.
export class MediaDownloads {
  private context:common.UIAbilityContext;
  private storage:NativeStateStorage;
  private jobs:MediaJob[]=[];
  private tasks:Map<string,request.agent.Task>=new Map();
  private updates:Set<string>=new Set();
  private pending:Promise<void>=Promise.resolve();
  private initialized:boolean=false;
  private changed:()=>void;
  constructor(context:common.UIAbilityContext,changed:()=>void){
    this.context=context;this.changed=changed;
    this.storage=new NativeStateStorage(context.filesDir,'media-downloads.json');
    if(!fs.accessSync(this.directory()))fs.mkdirSync(this.directory());
  }
  private directory():string{return this.context.filesDir+'/media-downloads';}
  private path(id:string):string {
    if(!/^[a-f0-9-]{36}$/.test(id))throw new Error('Invalid media download identity');
    return this.directory()+'/'+id+'.bin';
  }
  snapshot():MediaJob[]{return this.jobs.map((job):MediaJob=>({id:job.id,taskId:job.taskId,url:job.url,filename:job.filename,status:job.status,received:job.received,total:job.total,error:job.error,expectedBytes:job.expectedBytes,sha1:job.sha1}));}
  private serialize(work:()=>Promise<void>):Promise<void>{
    const operation=this.pending.catch(()=>{}).then(work);this.pending=operation;return operation;
  }
  private async persist():Promise<void>{
    const state:MediaDownloadState={schema:1,jobs:this.jobs};
    await this.storage.write(JSON.stringify(state));this.changed();
  }
  async open():Promise<void>{
    await this.serialize(async()=>{
      if(!this.initialized){
        const text=await this.storage.read();
        if(text){
          const state=JSON.parse(text) as MediaDownloadState;
          if(state.schema!==1 || !Array.isArray(state.jobs))throw new Error('Media download history is damaged');
          state.jobs.forEach((job)=>{this.path(job.id);if(!trustedResource(job.url))throw new Error('Invalid media download source');});
          this.jobs=state.jobs;
        }
        this.initialized=true;
      }
      for(const job of this.jobs){
        if(job.status==='cancelled')continue;
        if(job.status==='ready'){
          if(!fs.accessSync(this.path(job.id)) || fs.statSync(this.path(job.id)).size!==job.received){job.status='failed';job.error='Downloaded file is missing or incomplete';}
          continue;
        }
        try{await this.attach(job);await this.inspect(job);}catch(error){job.status='failed';job.error=(error as Error).message;}
      }
      await this.persist();
    });
  }
  private async attach(job:MediaJob):Promise<request.agent.Task>{
    const existing=this.tasks.get(job.id);if(existing)return existing;
    const task=await request.agent.getTask(this.context,job.taskId);this.tasks.set(job.id,task);
    const update=():void=>{
      if(this.updates.has(job.id))return;this.updates.add(job.id);
      setTimeout(()=>{this.serialize(async()=>{this.updates.delete(job.id);if(job.status!=='cancelled'){await this.inspect(job);await this.persist();}}).catch((error:Error)=>{job.error=error.message;this.changed();});},500);
    };
    task.on('progress',update);task.on('completed',update);task.on('failed',update);
    task.on('pause',update);task.on('resume',update);task.on('remove',update);
    return task;
  }
  private async inspect(job:MediaJob):Promise<void>{
    const info=await request.agent.show(job.taskId),progress=info.progress;
    job.received=progress.processed;job.total=progress.sizes[0]>0?progress.sizes[0]:job.expectedBytes;
    const state=progress.state;
    // A process can die after the durable task ID is written but before start.
    // Starting only INITIALIZED tasks recovers that window without resuming a
    // transfer deliberately paused by the user.
    if(state===request.agent.State.INITIALIZED){const task=await this.attach(job);await task.start();job.status='waiting';job.error='';return;}
    if(state===request.agent.State.COMPLETED){
      if(job.status==='ready')return;
      job.status='verifying';this.changed();
      try{await this.verify(job,info.mimeType);job.status='ready';job.error='';}
      catch(error){job.status='failed';job.error=(error as Error).message;}
    }else if(state===request.agent.State.FAILED || state===request.agent.State.REMOVED){job.status='failed';job.error=info.reason || 'The system download failed';}
    else if(state===request.agent.State.PAUSED || state===request.agent.State.STOPPED){job.status='paused';job.error='';}
    else{job.status=state===request.agent.State.RUNNING?'downloading':'waiting';job.error='';}
  }
  private async verify(job:MediaJob,mime:string):Promise<void>{
    if(/^(text\/|application\/(json|xml))/.test(mime))throw new Error('The server did not return a media file');
    const path=this.path(job.id),size=fs.statSync(path).size;
    if(size<=0 || (job.expectedBytes>0 && size!==job.expectedBytes))throw new Error('Downloaded media size does not match its metadata');
    if(job.sha1){
      const digest=crypto.createMd('SHA1'),file=await fs.open(path,fs.OpenMode.READ_ONLY);
      try{
        let offset=0;const buffer=new ArrayBuffer(65536);
        while(offset<size){const count=await fs.read(file.fd,buffer,{offset,length:Math.min(buffer.byteLength,size-offset)});if(count<=0)throw new Error('Downloaded media is incomplete');await digest.update({data:new Uint8Array(buffer,0,count)});offset+=count;}
        const bytes=(await digest.digest()).data;let hex='';bytes.forEach((b:number)=>{hex+=b.toString(16).padStart(2,'0');});
        if(hex!==job.sha1)throw new Error('Downloaded media checksum does not match its metadata');
      }finally{await fs.close(file);}
    }
    job.received=size;job.total=size;
  }
  async enqueue(details:MediaDetails,title:string):Promise<string>{
    if(!this.initialized)throw new Error('Media download history is unavailable; reopen the app to retry');
    let identity='';
    await this.serialize(async()=>{
      const target=mediaDownload(details,title),existing=this.jobs.find((job)=>job.url===target.url && !['failed','cancelled'].includes(job.status));
      if(existing){identity=existing.id;return;}
      const original=target.url===details.url;
      const job:MediaJob={id:util.generateRandomUUID(true),taskId:'',url:target.url,filename:target.filename,status:'waiting',received:0,total:0,error:'',expectedBytes:original?(details.sizeBytes || 0):0,sha1:original?(details.sha1 || ''):''};
      const config:request.agent.Config={action:request.agent.Action.DOWNLOAD,url:job.url,saveas:this.path(job.id),mode:request.agent.Mode.BACKGROUND,overwrite:true,retry:true,redirect:true,title:job.filename,description:'Wikipedia media download',headers:{'User-Agent':'LongTermBenchmarkMigration/1.0 (Wikipedia HarmonyOS client)'}};
      const task=await request.agent.create(this.context,config);job.taskId=task.tid;this.jobs.unshift(job);
      try{await this.persist();}catch(error){this.jobs=this.jobs.filter((item)=>item.id!==job.id);await request.agent.remove(task.tid);if(fs.accessSync(this.path(job.id)))fs.unlinkSync(this.path(job.id));throw error as Error;}
      await this.attach(job);
      try{await task.start();}catch(error){job.status='failed';job.error=(error as Error).message;await this.persist();throw error as Error;}
      identity=job.id;
    });return identity;
  }
  async retry(id:string):Promise<void>{
    const job=this.snapshot().find((item)=>item.id===id);if(!job)throw new Error('Media download is unavailable');
    // A fresh native task also recovers from OS task-history expiry or a failed
    // integrity check. Retain the failed attempt as diagnostic history.
    if(job.status!=='failed' && job.status!=='cancelled')throw new Error('This download does not need retrying');
    const details:MediaDetails={title:job.filename,url:job.url,thumbnail:'',descriptionUrl:'',mime:'application/octet-stream',width:0,height:0,artist:'',credit:'',license:'',licenseUrl:'',description:'',attributionRequired:false,sizeBytes:job.expectedBytes,sha1:job.sha1};
    await this.enqueue(details,job.filename);
  }
  async control(id:string,action:string):Promise<void>{
    await this.serialize(async()=>{
      const job=this.jobs.find((item)=>item.id===id);if(!job)throw new Error('Media download is unavailable');
      if(action==='cancel' || action==='remove'){
        // Remove the native task before its destination; it must no longer write.
        if(job.status!=='cancelled'){
          try{await request.agent.remove(job.taskId);}catch(error){if((error as BusinessError).code!==21900006)throw error as Error;}
        }
        this.tasks.delete(job.id);job.status='cancelled';job.error='';await this.persist();
        if(fs.accessSync(this.path(job.id)))fs.unlinkSync(this.path(job.id));
        if(action==='remove')this.jobs=this.jobs.filter((item)=>item.id!==id);
      }else{
        const task=await this.attach(job);
        if(action==='pause')await task.pause();
        else if(action==='resume')await task.resume();
        else throw new Error('Unknown media download action');
        await this.inspect(job);
      }
      await this.persist();
    });
  }
  async save(id:string):Promise<boolean>{
    await this.pending;
    const job=this.jobs.find((item)=>item.id===id);
    if(!job || job.status!=='ready')throw new Error('The media download is not ready');
    try{await this.verify(job,'');}catch(error){job.status='failed';job.error=(error as Error).message;await this.serialize(()=>this.persist());throw error as Error;}
    return MediaSave.saveFromPath(this.context,job.filename,this.path(job.id));
  }
}
