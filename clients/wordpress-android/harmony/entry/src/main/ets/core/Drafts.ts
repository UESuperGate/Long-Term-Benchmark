import { Post, draftKey } from './Content';
export interface DraftStorage {read():Promise<string>;write(value:string):Promise<void>;}
export interface LocalDraft {owner:string;site:string;post:Post;saved:number;}
interface DraftState {schema:number;drafts:LocalDraft[];}
export class Drafts {
  private state:DraftState={schema:1,drafts:[]};private pending:Promise<void>=Promise.resolve();
  constructor(private storage:DraftStorage,private now:()=>number=()=>Date.now()){}
  async open():Promise<void> {const text=await this.storage.read();if(!text)return;const data=JSON.parse(text) as DraftState;if(data.schema!==1||!Array.isArray(data.drafts)||data.drafts.some(draft=>typeof draft.owner!=='string'||typeof draft.site!=='string'||!draft.post||typeof draft.post.content!=='string'))throw new Error('Saved drafts could not be opened');this.state=data;}
  get(owner:string,site:string,id:string,type:string):LocalDraft|null {const found=this.state.drafts.find(draft=>draft.owner===owner&&draft.site===site&&draftKey(draft.post)===id&&draft.post.type===type);return found?JSON.parse(JSON.stringify(found)) as LocalDraft:null;}
  localCopies(owner:string,site:string,type:string):Post[] {
    return this.state.drafts.filter(draft=>draft.owner===owner&&draft.site===site&&draft.post.type===type&&
      !draft.post.id&&!!draft.post.localDraftKey).map(draft=>JSON.parse(JSON.stringify(draft.post)) as Post);
  }
  private mutate(change:(state:DraftState)=>void):Promise<void> {const next=this.pending.catch(()=>{}).then(async()=>{const copy=JSON.parse(JSON.stringify(this.state)) as DraftState;change(copy);await this.storage.write(JSON.stringify(copy));this.state=copy;});this.pending=next;return next;}
  async save(owner:string,site:string,post:Post):Promise<void> {
    if(!owner||!site)throw new Error('A signed-in site is required to save a draft');const copy=JSON.parse(JSON.stringify(post)) as Post;
    return this.mutate(state=>{state.drafts=state.drafts.filter(draft=>!(draft.owner===owner&&draft.site===site&&draftKey(draft.post)===draftKey(copy)&&draft.post.type===copy.type));state.drafts.push({owner,site,post:copy,saved:this.now()});});
  }
  remove(owner:string,site:string,id:string,type:string):Promise<void> {return this.mutate(state=>{state.drafts=state.drafts.filter(draft=>!(draft.owner===owner&&draft.site===site&&draftKey(draft.post)===id&&draft.post.type===type));});}
  clear(owner:string):Promise<void> {return this.mutate(state=>{state.drafts=state.drafts.filter(draft=>draft.owner!==owner);});}
  flush():Promise<void>{return this.pending;}
}
