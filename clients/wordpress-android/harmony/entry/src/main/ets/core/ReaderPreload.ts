import { ReaderPostDocument } from './ReaderPost';

export interface ReaderPreloadTask {id:number;key:string;account:string;document:ReaderPostDocument;}
export type ReaderPreloadListener=(tasks:ReaderPreloadTask[])=>void;

// ReaderPostWebViewCachingFragment is attached to the activity, not the card.
// Keep pending real Web views alive across Reader navigation, and remove only
// completed/cancelled fragments. Deduplication lasts only while one is alive.
export class ReaderPreloadQueue {
  private next:number=1;
  private tasks:ReaderPreloadTask[]=[];
  private listeners:Set<ReaderPreloadListener>=new Set();
  private cancellations:Map<number,()=>void>=new Map();
  snapshot():ReaderPreloadTask[]{return this.tasks.slice();}
  subscribe(listener:ReaderPreloadListener):()=>void {
    this.listeners.add(listener);listener(this.snapshot());return ()=>{this.listeners.delete(listener);};
  }
  private emit():void {for(const listener of this.listeners)listener(this.snapshot());}
  enqueue(account:string,document:ReaderPostDocument,savedList:boolean,online:boolean):boolean {
    if(savedList||!online)return false;
    const address=document.address,key=account+'|'+address.siteId+'|'+address.postId+'|'+(address.feedId||'')+'|'+(address.feedItemId||'');
    if(this.tasks.some((task:ReaderPreloadTask)=>task.key===key))return false;
    this.tasks=[...this.tasks,{id:this.next++,key,account,document:JSON.parse(JSON.stringify(document)) as ReaderPostDocument}];
    this.emit();return true;
  }
  bind(id:number,cancel:()=>void):boolean {
    if(!this.tasks.some((task:ReaderPreloadTask)=>task.id===id)){cancel();return false;}
    const previous=this.cancellations.get(id);if(previous&&previous!==cancel)previous();
    this.cancellations.set(id,cancel);return true;
  }
  unbind(id:number,cancel:()=>void):void {if(this.cancellations.get(id)===cancel)this.cancellations.delete(id);}
  complete(id:number):void {
    this.cancellations.delete(id);this.tasks=this.tasks.filter((task:ReaderPreloadTask)=>task.id!==id);this.emit();
  }
  clear():void {
    const cancellations=Array.from(this.cancellations.values());this.cancellations.clear();this.tasks=[];
    // Stop every actual private-image session/worker before logout clears data.
    for(const cancel of cancellations){try{cancel();}catch(error){}}
    this.emit();
  }
}
