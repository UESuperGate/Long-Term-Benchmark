import { Article, ArticleDocument, SavedPage, StateStorage, pageKey } from './WikiModel';
import { OfflineJob, DownloadError } from './Offline';

export interface SavedDownloadIntent {
  key:string; page:Article; excluded:boolean; generation:number;
  attempts:number; nextAttempt:number; error:string; waitingForNetwork?:boolean; forcedSave?:boolean;
}
export interface SavedDownloadEnvironment {
  saved():SavedPage[];
  enabled():boolean;
  jobs():OfflineJob[];
  article(page:Article,forcedSave?:boolean):Promise<ArticleDocument>;
  enqueue(document:ArticleDocument,forcedSave?:boolean):Promise<void>;
}

export function retainedDownloadKeys(saved:SavedPage[]):string[] {
  const keys=new Set<string>(),requested=new Map<string,boolean>();
  saved.forEach((entry)=>{const key=pageKey(entry.page);keys.add(key);if(entry.downloadRequested!==undefined)requested.set(key,(requested.get(key) || false) || entry.downloadRequested);});
  return Array.from(keys).filter((key)=>requested.get(key)!==false);
}

// Reading-list membership is durable download intent even before mobile-html
// exists. An explicit download removal is a separate, persistent user choice.
export class SavedDownloads {
  private intents:SavedDownloadIntent[]=[];
  private writes:Promise<void>=Promise.resolve();
  private worker:Promise<void>|null=null;
  private paused:boolean=true;
  private fetching:boolean=false;
  constructor(private storage:StateStorage, private changed:()=>void=()=>{}, private now:()=>number=()=>Date.now()) {}
  snapshot():SavedDownloadIntent[] {return JSON.parse(JSON.stringify(this.intents)) as SavedDownloadIntent[];}
  allows(page:Article,saved:SavedPage[]=[]):boolean {
    const known=saved.filter((entry)=>pageKey(entry.page)===pageKey(page) && entry.downloadRequested!==undefined);
    return (!known.length || known.some((entry)=>entry.downloadRequested)) && !this.intents.some((entry)=>entry.key===pageKey(page) && entry.excluded);
  }
  async open():Promise<void> {
    const raw=await this.storage.read();if(!raw)return;
    const entries=JSON.parse(raw) as SavedDownloadIntent[];
    if(!Array.isArray(entries) || entries.some((entry)=>!entry.page || entry.key!==pageKey(entry.page)))throw new Error('Saved download intentions need recovery');
    this.intents=entries;
  }
  private async change(update:(entries:SavedDownloadIntent[])=>void):Promise<void> {
    const pending=this.writes.then(async()=>{
      const entries=this.snapshot();update(entries);
      await this.storage.write(JSON.stringify(entries));this.intents=entries;this.changed();
    });this.writes=pending.catch(()=>{});await pending;
  }
  async reconcile(saved:SavedPage[],automaticEnabled:boolean=true):Promise<void> {
    const pages=new Map<string,Article>(),requested=new Map<string,boolean>();
    saved.forEach((entry)=>{
      const key=pageKey(entry.page);if(!pages.has(key))pages.set(key,entry.page);
      if(entry.downloadRequested!==undefined)requested.set(key,(requested.get(key) || false) || entry.downloadRequested);
    });
    if(this.intents.length===pages.size && this.intents.every((entry)=>pages.has(entry.key) && (!requested.has(entry.key) || entry.excluded===!requested.get(entry.key))))return;
    await this.change((entries)=>{
      for(let index=entries.length-1;index>=0;index--)if(!pages.has(entries[index].key))entries.splice(index,1);
      const existing=new Map<string,SavedDownloadIntent>();entries.forEach((entry)=>existing.set(entry.key,entry));
      pages.forEach((page,key)=>{
        const desired=requested.get(key),old=existing.get(key);
        if(!old)entries.push({key:pageKey(page),page,excluded:!(desired===undefined?automaticEnabled:desired),generation:0,attempts:0,nextAttempt:0,error:''});
        else if(desired!==undefined && old.excluded===desired){old.excluded=!desired;old.generation++;}
      });
    });
  }
  async exclude(page:Article):Promise<void> {await this.request(page,true);}
  async networkAvailable():Promise<void> {
    if(!this.intents.some((entry)=>!entry.excluded && entry.waitingForNetwork))return;
    await this.change((entries)=>{
      entries.forEach((entry)=>{if(!entry.excluded && entry.waitingForNetwork){entry.nextAttempt=0;entry.waitingForNetwork=false;}});
    });
  }
  async request(page:Article,excluded:boolean=false,forcedSave:boolean=false):Promise<void> {
    await this.change((entries)=>{
      const old=entries.find((entry)=>entry.key===pageKey(page));
      const entry:SavedDownloadIntent={key:pageKey(page),page,excluded,generation:(old?.generation || 0)+1,attempts:0,nextAttempt:0,error:'',forcedSave:!excluded && forcedSave};
      if(old)entries.splice(entries.indexOf(old),1,entry);else entries.push(entry);
    });
  }
  private candidates(env:SavedDownloadEnvironment):SavedDownloadIntent[] {
    const keys=new Set<string>(),requested=new Map<string,boolean>(),jobs=new Set<string>(env.jobs().map((job)=>job.key));
    env.saved().forEach((entry)=>{const key=pageKey(entry.page);keys.add(key);if(entry.downloadRequested!==undefined)requested.set(key,(requested.get(key) || false) || entry.downloadRequested);});
    return this.intents.filter((entry)=>(env.enabled() || entry.forcedSave===true) && !entry.excluded && keys.has(entry.key) && requested.get(entry.key)!==false && !jobs.has(entry.key));
  }
  pending(env:SavedDownloadEnvironment):boolean {return this.candidates(env).length>0;}
  immediate(env:SavedDownloadEnvironment):boolean {return this.fetching || this.candidates(env).some((entry)=>entry.attempts<5 && entry.nextAttempt<=this.now());}
  start(env:SavedDownloadEnvironment):void {
    this.paused=false;if(this.worker)return;
    this.worker=this.run(env).finally(()=>{this.fetching=false;this.worker=null;this.changed();});
    this.worker.catch(()=>{});
  }
  async idle():Promise<void> {if(this.worker)await this.worker;}
  async pause():Promise<void> {this.paused=true;await this.idle();await this.writes;}
  private async run(env:SavedDownloadEnvironment):Promise<void> {
    while(!this.paused){
      const entry=this.candidates(env).find((candidate)=>candidate.attempts<5 && candidate.nextAttempt<=this.now());if(!entry)return;
      this.fetching=true;this.changed();
      try{
        const document=await env.article(entry.page,entry.forcedSave===true);
        const current=this.intents.find((candidate)=>candidate.key===entry.key);
        if(this.paused)return;
        if(!current || current.generation!==entry.generation || !this.candidates(env).some((candidate)=>candidate.key===entry.key))continue;
        await env.enqueue(document,entry.forcedSave===true);
        await this.change((entries)=>{const target=entries.find((candidate)=>candidate.key===entry.key);if(target && target.generation===entry.generation){target.attempts=0;target.nextAttempt=0;target.error='';target.waitingForNetwork=false;}});
      }catch(error){
        if(this.paused)return;
        await this.change((entries)=>{
          const target=entries.find((candidate)=>candidate.key===entry.key);
          if(target && target.generation===entry.generation){
            const deferred=error instanceof DownloadError && error.deferred;
            target.waitingForNetwork=deferred;
            if(!deferred)target.attempts++;
            target.nextAttempt=this.now()+Math.max(error instanceof DownloadError?error.retryAfter:0,Math.min(900000,30000*Math.pow(2,Math.max(0,target.attempts-1))));target.error=(error as Error).message;
          }
        });
      }finally{this.fetching=false;this.changed();}
    }
  }
}
