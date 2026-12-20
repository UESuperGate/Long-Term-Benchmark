import { StateStorage, validLanguage } from './WikiModel';
import { NotificationBatch, NotificationItem, mergeNotifications, notificationKey, notificationRead } from './Notifications';
interface CachedNotifications {language:string;items:NotificationItem[];continuation:string;saved:number;}
interface NotificationStore {schema:number;owner:string;entries:CachedNotifications[];}
export interface NotificationResult extends NotificationBatch {cached:boolean;saved:number;}
export class NotificationCache {
  private state:NotificationStore={schema:1,owner:'',entries:[]};
  private pending:Promise<void>=Promise.resolve();
  constructor(private storage:StateStorage,private now:()=>number=()=>Date.now()){}
  async open():Promise<void> {
    const text=await this.storage.read();if(!text)return;const value=JSON.parse(text) as NotificationStore;
    if(value.schema!==1||typeof value.owner!=='string'||!Array.isArray(value.entries)||value.entries.some(entry=>typeof entry.language!=='string'||!Array.isArray(entry.items)||entry.items.some(item=>!/^\d+$/.test(item.id)||typeof item.wiki!=='string'||!Array.isArray(item.links))))throw new Error('Notification cache needs recovery');
    this.state=value;
  }
  owner():string{return this.state.owner;}
  private async persist():Promise<void> {const text=JSON.stringify(this.state);const next=this.pending.catch(()=>{}).then(()=>this.storage.write(text));this.pending=next;await next;}
  async bind(owner:string):Promise<void> {if(owner!==this.state.owner){this.state={schema:1,owner,entries:[]};await this.persist();}}
  async clear():Promise<void> {this.state={schema:1,owner:'',entries:[]};await this.persist();}
  cached(language:string):NotificationResult|null {
    validLanguage(language);if(!this.state.owner)return null;const entry=this.state.entries.find(value=>value.language===language);
    return entry?{items:JSON.parse(JSON.stringify(entry.items)) as NotificationItem[],continuation:entry.continuation,cached:true,saved:entry.saved}:null;
  }
  async put(owner:string,language:string,batch:NotificationBatch,append:boolean):Promise<NotificationResult> {
    validLanguage(language);if(!owner||owner!==this.state.owner)throw new Error('Notification account changed');
    const previous=this.state.entries.find(entry=>entry.language===language),items=mergeNotifications(append&&previous?previous.items:[],batch.items);
    const entry:CachedNotifications={language,items:items.slice(0,5000),continuation:items.length>5000?'':batch.continuation,saved:this.now()};
    this.state.entries=this.state.entries.filter(old=>old.language!==language).concat([entry]).sort((a,b)=>b.saved-a.saved).slice(0,10);await this.persist();
    return {items:JSON.parse(JSON.stringify(entry.items)) as NotificationItem[],continuation:entry.continuation,cached:false,saved:entry.saved};
  }
  async mark(owner:string,keys:string[],read:boolean):Promise<void> {
    if(!owner||owner!==this.state.owner)throw new Error('Notification account changed');
    this.state.entries.forEach(entry=>{entry.items=entry.items.map(item=>keys.includes(notificationKey(item))?notificationRead(item,read):item);});await this.persist();
  }
}
