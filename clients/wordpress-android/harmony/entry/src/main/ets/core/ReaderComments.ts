import { HttpReply } from './WordPress';
import { ReaderPostAddress, readerPostPath } from './ReaderPost';
import { ReaderCacheStorage } from './ReaderStorage';
export interface ReaderCommentDocument {
  id:string;postId:string;parentId:string;page:number;status:string;content:string;rawAuthorName:string;
  authorUrl:string;avatarUrl:string;published:string;likes:number;liked:boolean;pending:boolean;rawResponse:string;
}
export interface ReaderCommentsTransport {
  get(path:string):Promise<HttpReply>;request(path:string,method:string,body?:string):Promise<HttpReply>;
  checkContext(account:string,siteId:string):void;
}
interface CommentAuthor {name?:string;URL?:string;avatar_URL?:string;}
interface CommentId {ID?:number;}
interface CommentLikes {found?:number;i_like?:boolean;}
interface CommentMetaData {likes?:CommentLikes;}
interface CommentMeta {data?:CommentMetaData;}
interface CommentReply {ID?:number;post?:CommentId;parent?:CommentId;status?:string;content?:string;date?:string;author?:CommentAuthor;meta?:CommentMeta;}
interface CommentPage {comments?:CommentReply[];}
function number(value:number|undefined):number{return typeof value==='number'&&Number.isSafeInteger(value)?value:0;}
function text(value:string|undefined):string{return typeof value==='string'?value:'';}
function checkId(value:string):string {if(!/^[1-9]\d*$/.test(value)||!Number.isSafeInteger(Number(value)))throw new Error('Invalid Reader comment identifier');return value;}
export function readerCommentsPath(address:ReaderPostAddress,page:number,snippet:boolean=false):string{
  readerPostPath(address);if(!Number.isSafeInteger(page)||page<1)throw new Error('Invalid Reader comments page');
  return '/rest/v1.1/sites/'+address.siteId+'/posts/'+address.postId+'/replies/?number='+(snippet?1:20)+'&meta=likes&force=wpcom&hierarchical=true&order=ASC&page='+page;
}
export function stripReaderCommentScripts(value:string):string {
  let start=value.indexOf('<script');
  while(start>-1){const end=value.indexOf('</script>',start);if(end===-1)return value;
    value=value.slice(0,start)+value.slice(end+9);start=value.indexOf('<script',start);}
  return value;
}
function decode(address:ReaderPostAddress,value:CommentReply,page:number):ReaderCommentDocument{
  const commentId=checkId(String(value.ID));
  if(String(value.post?.ID)!==address.postId)throw new Error('The Reader comment post changed');
  const likes=value.meta?.data?.likes;
  return {id:commentId,postId:address.postId,parentId:String(number(value.parent?.ID)),page,status:text(value.status),
    content:stripReaderCommentScripts(text(value.content)),rawAuthorName:text(value.author?.name),
    authorUrl:text(value.author?.URL),avatarUrl:text(value.author?.avatar_URL),published:text(value.date),
    likes:number(likes?.found),liked:likes?.i_like===true,pending:false,rawResponse:JSON.stringify(value)};
}
function result(reply:HttpReply):CommentReply{
  if(reply.status<200||reply.status>=300)throw new Error('Could not update Reader comments');
  const value=JSON.parse(reply.body) as CommentReply;
  if(!value||typeof value!=='object'||Array.isArray(value))throw new Error('Invalid Reader comment response');
  return value;
}
export interface ReaderLeveledComment {comment:ReaderCommentDocument;level:number;}
export function readerCommentLevels(rows:ReaderCommentDocument[]):ReaderLeveledComment[]{
  const result:ReaderLeveledComment[]=rows.filter((row:ReaderCommentDocument)=>row.parentId==='0').map((comment:ReaderCommentDocument):ReaderLeveledComment=>({comment,level:0}));
  let level=0;
  while(true){
    let changed=false;
    for(let index=0;index<result.length;index++){
      const parent=result[index];if(parent.level!==level)continue;
      const children=rows.filter((row:ReaderCommentDocument)=>row.parentId===parent.comment.id).map((comment:ReaderCommentDocument):ReaderLeveledComment=>({comment,level:level+1}));
      if(children.length){result.splice(index+1,0,...children);changed=true;index+=children.length;}
    }
    if(!changed)break;level++;
  }
  return result;
}
export class ReaderCommentsRepository {
  private generation:number=0;
  private account:string='';private address:ReaderPostAddress={siteId:'',postId:''};
  private rows:ReaderCommentDocument[]=[];private lastPage:number=0;private more:boolean=true;
  private writes:Promise<void>=Promise.resolve();private busy:Set<string>=new Set();
  constructor(private transport:ReaderCommentsTransport,private storage?:ReaderCacheStorage,
    private added?:((account:string,address:ReaderPostAddress)=>Promise<void>)){}
  cancel():void{this.generation++;this.account='';this.rows=[];this.lastPage=0;this.more=true;this.busy.clear();}
  private check(generation:number):void{
    if(generation!==this.generation)throw new Error('The Reader comments changed');
    this.transport.checkContext(this.account,this.address.siteId);
  }
  async select(account:string,address:ReaderPostAddress):Promise<void>{
    this.cancel();readerPostPath(address);this.account=account;this.address={...address};const generation=this.generation;
    this.check(generation);
    const saved=this.storage?await this.storage.read('comments',account,address):'';this.check(generation);
    if(saved){try{
      const rows=JSON.parse(saved) as ReaderCommentDocument[];
      if(Array.isArray(rows)&&rows.every((row:ReaderCommentDocument)=>row.postId===address.postId&&typeof row.rawResponse==='string')){
        this.rows=rows;this.lastPage=0;rows.forEach((row:ReaderCommentDocument)=>{this.lastPage=Math.max(this.lastPage,row.page);});
      }
    }catch(error){}}
  }
  snapshot():ReaderCommentDocument[]{return this.rows.filter((row:ReaderCommentDocument)=>row.status==='approved').map((row:ReaderCommentDocument):ReaderCommentDocument=>({...row})).sort((left:ReaderCommentDocument,right:ReaderCommentDocument)=>{
    const leftTime=Date.parse(left.published)||0,rightTime=Date.parse(right.published)||0;return leftTime-rightTime;
  });}
  canLoadMore(total?:number):boolean{return total===undefined?this.more:total>this.rows.length;}
  private async persist(generation:number):Promise<void>{
    const account=this.account,address={...this.address},value=JSON.stringify(this.rows);
    const operation=this.writes.catch(()=>{}).then(async()=>{
      if(generation!==this.generation)throw new Error('The Reader comments changed');
      if(this.storage)await this.storage.write('comments',account,address,value);
    });this.writes=operation;await operation;
  }
  async fetch(page:number=1,snippet:boolean=false):Promise<void>{
    const generation=this.generation;this.check(generation);
    const reply=await this.transport.get(readerCommentsPath(this.address,page,snippet));this.check(generation);
    if(reply.status<200||reply.status>=300)throw new Error('Could not load Reader comments');
    const value=JSON.parse(reply.body) as CommentPage;
    const incoming=(Array.isArray(value.comments)?value.comments as CommentReply[]:[]).map((row:CommentReply)=>decode(this.address,row,page));
    incoming.forEach((comment:ReaderCommentDocument)=>{
      const index=this.rows.findIndex((row:ReaderCommentDocument)=>row.id===comment.id);
      if(index<0)this.rows.push(comment);else this.rows[index]=comment;
    });
    this.lastPage=0;this.rows.forEach((row:ReaderCommentDocument)=>{this.lastPage=Math.max(this.lastPage,row.page);});
    this.more=incoming.length>0;await this.persist(generation);this.check(generation);
  }
  async next():Promise<void>{return this.fetch(this.lastPage+1);}
  async submit(content:string,parentId:string='0',authorName:string=''):Promise<ReaderCommentDocument>{
    const generation=this.generation;this.check(generation);
    if(!content)throw new Error('Enter a comment');
    if(parentId!=='0')checkId(parentId);
    const id=String(Date.now()),page=parentId==='0'?Math.max(1,this.lastPage):(this.rows.find((row:ReaderCommentDocument)=>row.id===parentId)?.page||1);
    const pending:ReaderCommentDocument={id,postId:this.address.postId,parentId,page,status:'approved',content,
      rawAuthorName:authorName,authorUrl:'',avatarUrl:'',published:new Date().toISOString(),likes:0,liked:false,pending:true,rawResponse:''};
    this.rows.push(pending);
    try{
      await this.persist(generation);this.check(generation);
      const path=parentId==='0'?'/rest/v1.1/sites/'+this.address.siteId+'/posts/'+this.address.postId+'/replies/new':
        '/rest/v1.1/sites/'+this.address.siteId+'/comments/'+parentId+'/replies/new';
      const response=await this.transport.request(path,'POST',JSON.stringify({content}));this.check(generation);
      const comment=decode(this.address,result(response),page);
      this.rows=this.rows.filter((row:ReaderCommentDocument)=>row.id!==id&&row.id!==comment.id);this.rows.push(comment);
      await this.persist(generation);if(this.added)await this.added(this.account,{...this.address});return {...comment};
    }catch(error){
      if(generation===this.generation){this.rows=this.rows.filter((row:ReaderCommentDocument)=>row.id!==id);await this.persist(generation);}
      throw error as Error;
    }
  }
  async like(id:string,liked:boolean):Promise<boolean>{
    checkId(id);const generation=this.generation;this.check(generation);
    const row=this.rows.find((value:ReaderCommentDocument)=>value.id===id);if(!row||row.pending)throw new Error('The comment is unavailable');
    if(row.liked===liked)return false;if(this.busy.has(id))throw new Error('The comment is still being updated');
    const previous={...row};row.liked=liked;row.likes+=liked?1:-1;this.busy.add(id);
    try{
      await this.persist(generation);this.check(generation);
      const reply=await this.transport.request('/rest/v1.1/sites/'+this.address.siteId+'/comments/'+id+'/likes/'+(liked?'new':'mine/delete'),'POST');this.check(generation);
      const value=JSON.parse(reply.body) as Record<string,boolean>;
      if(reply.status<200||reply.status>=300||value['success']!==true)throw new Error('Could not update comment likes');
      return true;
    }catch(error){if(generation===this.generation){row.liked=previous.liked;row.likes=previous.likes;await this.persist(generation);}throw error as Error;}
    finally{if(generation===this.generation)this.busy.delete(id);}
  }
}
