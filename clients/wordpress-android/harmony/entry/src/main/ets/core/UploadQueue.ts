import { DraftStorage } from './Drafts';

export const MAX_UPLOAD_BATCH_SIZE=10;
export type UploadStatus='queued'|'uploading'|'complete'|'failed';
export interface UploadFile { name:string; mime:string; base64:string; }
export interface QueuedUpload {
  id:string;
  owner:string;
  site:string;
  name:string;
  mime:string;
  base64:string;
  status:UploadStatus;
  mediaId:string;
  error:string;
  saved:number;
}
interface QueueState {schema:number;uploads:QueuedUpload[];}

function valid(item:QueuedUpload):boolean {
  return !!item&&typeof item.id==='string'&&typeof item.owner==='string'&&typeof item.site==='string'
    &&typeof item.name==='string'&&typeof item.mime==='string'&&typeof item.base64==='string'
    &&typeof item.status==='string'&&typeof item.mediaId==='string'&&typeof item.error==='string'
    &&typeof item.saved==='number';
}

// FluxC-style durable media upload queue: enqueue locally, drain when the app backgrounds.
export class UploadQueue {
  private state:QueueState={schema:1,uploads:[]};
  private pending:Promise<void>=Promise.resolve();
  constructor(private storage:DraftStorage,private now:()=>number=()=>Date.now()){}
  async open():Promise<void> {
    const text=await this.storage.read();if(!text)return;
    const data=JSON.parse(text) as QueueState;
    if(data.schema!==1||!Array.isArray(data.uploads)||data.uploads.some(item=>!valid(item)))throw new Error('Saved upload queue could not be opened');
    let recovered=false;
    for(const item of data.uploads){
      if(item.status!=='uploading')continue;
      item.status='failed';
      item.error='Upload stopped before confirmation. Check the site media library before retrying.';
      recovered=true;
    }
    if(recovered)await this.storage.write(JSON.stringify(data));
    this.state=data;
  }
  list(owner:string,site:string):QueuedUpload[] {
    return this.state.uploads.filter(item=>item.owner===owner&&item.site===site).map(item=>JSON.parse(JSON.stringify(item)) as QueuedUpload);
  }
  pendingFor(owner:string,site:string):QueuedUpload[] {
    return this.list(owner,site).filter(item=>item.status==='queued');
  }
  nextPending(owner:string,site:string):QueuedUpload|undefined {
    const item=this.state.uploads.find(row=>row.owner===owner&&row.site===site&&row.status==='queued');
    return item?{...item}:undefined;
  }
  canRetry(owner:string,site:string):boolean {
    return this.state.uploads.some(item=>item.owner===owner&&item.site===site&&item.status==='failed'&&!!item.base64);
  }
  retryFailed(owner:string,site:string):Promise<void> {
    return this.mutate(state=>{
      for(const item of state.uploads){
        if(item.owner!==owner||item.site!==site||item.status!=='failed'||!item.base64)continue;
        item.status='queued';item.error='';item.saved=this.now();
      }
    });
  }
  private mutate(change:(state:QueueState)=>void):Promise<void> {
    const next=this.pending.catch(()=>{}).then(async()=>{
      const copy=JSON.parse(JSON.stringify(this.state)) as QueueState;change(copy);
      await this.storage.write(JSON.stringify(copy));this.state=copy;
    });
    this.pending=next;return next;
  }
  enqueue(owner:string,site:string,name:string,mime:string,base64:string):Promise<QueuedUpload> {
    return this.enqueueBatch(owner,site,[{name,mime,base64}]).then(items=>items[0]);
  }
  enqueueBatch(owner:string,site:string,files:UploadFile[]):Promise<QueuedUpload[]> {
    if(!owner||!site)throw new Error('A signed-in site is required to queue an upload');
    const saved=this.now();
    const items=files.map((file):QueuedUpload=>{
      if(!file.name||!file.mime||!file.base64)throw new Error('Upload requires a file name, type, and contents');
      if(!/^[a-z]+\/[a-z0-9.+-]+$/i.test(file.mime))throw new Error('Unsupported media type');
      return {id:'',owner,site,name:file.name,mime:file.mime,base64:file.base64,status:'queued',mediaId:'',error:'',saved};
    });
    if(!items.length)return Promise.resolve([]);
    return this.mutate(state=>{
      const assigned=new Set(state.uploads.map(item=>item.id));
      let sequence=0;
      for(const item of items){
        let id='upload-'+saved+'-'+sequence++;
        while(assigned.has(id))id='upload-'+saved+'-'+sequence++;
        item.id=id;
        assigned.add(id);
        state.uploads.push(item);
      }
    }).then(()=>JSON.parse(JSON.stringify(items)) as QueuedUpload[]);
  }
  mark(id:string,status:UploadStatus,mediaId:string='',error:string='',allowMissing:boolean=false):Promise<void> {
    return this.mutate(state=>{
      const found=state.uploads.find(item=>item.id===id);
      if(!found){if(allowMissing)return;throw new Error('Queued upload was not found');}
      found.status=status;found.mediaId=mediaId;found.error=error;found.saved=this.now();
      if(status==='complete')found.base64='';
    });
  }
  clear(owner:string):Promise<void> {return this.mutate(state=>{state.uploads=state.uploads.filter(item=>item.owner!==owner);});}
  flush():Promise<void>{return this.pending;}
}
