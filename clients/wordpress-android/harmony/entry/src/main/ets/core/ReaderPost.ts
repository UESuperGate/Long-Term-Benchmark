import { HttpReply } from './WordPress';
import { ReaderCacheStorage } from './ReaderStorage';

// ReaderPostActions.requestBlogPost, WordPress Android 23.6/23.7. This is
// deliberately separate from StatsLatestPost: Reader retains the complete
// server-scrubbed HTML body, and its Android Html title contract is different.
export interface ReaderPostAddress {siteId:string;postId:string;feedId?:string;feedItemId?:string;}
export interface ReaderPostDocument {
  address:ReaderPostAddress;
  rawTitle:string;
  content:string;
  url:string;
  siteUrl:string;
  siteName:string;
  published:string;
  likes:number;
  comments:number;
  commentsOpen:boolean;
  liked:boolean;
  following:boolean;
  privateSite:boolean;
  jetpack:boolean;
  useExcerpt:boolean;
  excerpt:string;
  external?:boolean;
  discover?:boolean;
  feedId?:string;
  feedItemId?:string;
  // Preserve the complete response for Reader branches not projected above:
  // attachments, tags, related posts, railcar, author and private-media metadata.
  rawResponse:string;
  updateRawResponse?:string;
}
export interface ReaderPostTransport {
  get(path:string):Promise<HttpReply>;
  checkContext(account:string,siteId:string):void;
}
interface ReaderDiscussion {comments_open?:boolean;comment_count?:number;}
interface ReaderSite {ID?:number;name?:string;URL?:string;is_private?:boolean;jetpack?:boolean;}
interface ReaderData {site?:ReaderSite;}
interface ReaderMeta {data?:ReaderData;}
interface ReaderReply {
  ID?:number;site_ID?:number;title?:string;content?:string;URL?:string;site_URL?:string;site_name?:string;date?:string;
  like_count?:number;comment_count?:number;comments_open?:boolean;discussion?:ReaderDiscussion;i_like?:boolean;
  is_following?:boolean;site_is_private?:boolean;is_jetpack?:boolean;use_excerpt?:boolean;excerpt?:string;meta?:ReaderMeta;
  is_external?:boolean;feed_ID?:number;feed_item_ID?:number;discover_metadata?:Object;
}
function id(value:string):string {
  if(!/^[1-9]\d*$/.test(value)||!Number.isSafeInteger(Number(value)))throw new Error('Invalid Reader post address');
  return value;
}
export function readerPostPath(address:ReaderPostAddress):string {
  if(address.feedId||address.feedItemId)return '/rest/v1.3/read/feed/'+id(address.feedId||'')+'/posts/'+id(address.feedItemId||'')+'/?meta=site,likes';
  return '/rest/v1.1/read/sites/'+id(address.siteId)+'/posts/'+id(address.postId)+'/?meta=site,likes';
}
export function readerPostUpdatePath(address:ReaderPostAddress):string {
  readerPostPath(address);
  const site=address.feedId&&address.siteId==='0'?'0':id(address.siteId);
  return '/rest/v1.2/read/sites/'+site+'/posts/'+id(address.postId)+'/?meta=site,likes';
}
export function readerCanLikePost(post:ReaderPostDocument):boolean {return (!post.external||post.jetpack)&&!post.discover;}
function text(value:string|undefined):string {return typeof value==='string'?value:'';}
function count(value:number|undefined):number {return typeof value==='number'&&Number.isSafeInteger(value)?value:0;}
export function decodeReaderPost(address:ReaderPostAddress,reply:HttpReply):ReaderPostDocument {
  readerPostPath(address);
  if(reply.status<200||reply.status>=300)throw new Error('Could not load the Reader post');
  const post=JSON.parse(reply.body) as ReaderReply;
  if(!post||typeof post!=='object'||Array.isArray(post))throw new Error('Invalid Reader post response');
  const site=post.meta?.data?.site;
  const siteId=site?site.ID:post.site_ID;
  // A response for another post/site must never become the selected document.
  if(String(post.ID)!==address.postId||String(siteId)!==address.siteId)throw new Error('The Reader post address changed');
  if(address.feedId&&post.feed_ID&&String(post.feed_ID)!==address.feedId)throw new Error('The Reader feed changed');
  if(address.feedItemId&&post.feed_item_ID&&String(post.feed_item_ID)!==address.feedItemId)throw new Error('The Reader feed item changed');
  const discussion=post.discussion;
  return {address:{...address},rawTitle:text(post.title),content:text(post.content),
    url:text(post.URL),siteUrl:site?text(site.URL):text(post.site_URL),siteName:site?text(site.name):text(post.site_name),
    published:text(post.date),likes:count(post.like_count),comments:count(discussion?discussion.comment_count:post.comment_count),
    commentsOpen:discussion?discussion.comments_open===true:post.comments_open===true,liked:post.i_like===true,
    following:post.is_following===true,privateSite:site?site.is_private===true:post.site_is_private===true,
    jetpack:site?site.jetpack===true:post.is_jetpack===true,useExcerpt:post.use_excerpt===true,
    excerpt:text(post.excerpt),external:post.is_external===true,
    discover:!!post.discover_metadata&&typeof post.discover_metadata==='object'&&!Array.isArray(post.discover_metadata),
    feedId:address.feedId||String(count(post.feed_ID)),feedItemId:address.feedItemId||String(count(post.feed_item_ID)),rawResponse:reply.body};
}

// In-flight navigation is invalidated on Back, another Reader route, site/account
// switch or logout. CloudRest also binds the bearer request to its auth version.
export class ReaderPostRepository {
  private generation:number=0;
  private memory:Map<string,ReaderPostDocument>=new Map();
  private writes:Promise<void>=Promise.resolve();
  constructor(private transport:ReaderPostTransport,private storage?:ReaderCacheStorage){}
  cancel():void {this.generation++;}
  private key(account:string,address:ReaderPostAddress):string {return account+'|'+address.siteId+'|'+address.postId+'|'+(address.feedId||'')+'|'+(address.feedItemId||'');}
  async cached(account:string,address:ReaderPostAddress):Promise<ReaderPostDocument|null> {
    readerPostPath(address);this.transport.checkContext(account,address.siteId);
    const key=this.key(account,address);
    let value=this.memory.get(key);
    if(!value&&this.storage){
      const saved=await this.storage.read('post',account,address);
      this.transport.checkContext(account,address.siteId);
      if(saved){try{
        const parsed=JSON.parse(saved) as ReaderPostDocument;
        if(parsed.address.siteId===address.siteId&&parsed.address.postId===address.postId&&parsed.address.feedId===address.feedId&&parsed.address.feedItemId===address.feedItemId&&typeof parsed.content==='string'&&typeof parsed.rawResponse==='string'){
          value=parsed;this.memory.set(key,parsed);
        }
      }catch(error){}}
    }
    return value?JSON.parse(JSON.stringify(value)) as ReaderPostDocument:null;
  }
  private async save(account:string,document:ReaderPostDocument,generation:number):Promise<void> {
    const operation=this.writes.catch(()=>{}).then(async()=>{
      if(generation!==this.generation)throw new Error('The Reader navigation changed');
      this.transport.checkContext(account,document.address.siteId);
      if(this.storage)await this.storage.write('post',account,document.address,JSON.stringify(document));
      if(generation!==this.generation)throw new Error('The Reader navigation changed');
      this.memory.set(this.key(account,document.address),JSON.parse(JSON.stringify(document)) as ReaderPostDocument);
    });
    this.writes=operation;await operation;
  }
  // Feed responses already contain the original full post. Opening a card
  // shares that real cache rather than inventing a cold request for cached data.
  async seed(account:string,address:ReaderPostAddress,rawResponse:string):Promise<void>{
    this.transport.checkContext(account,address.siteId);
    const document=decodeReaderPost(address,{status:200,body:rawResponse});
    await this.save(account,document,this.generation);
  }
  async updateEngagement(account:string,address:ReaderPostAddress,liked:boolean,likes:number,following:boolean):Promise<void> {
    const document=await this.cached(account,address);if(!document)return;
    document.liked=liked;document.likes=likes;document.following=following;
    await this.save(account,document,this.generation);
  }
  async incrementComments(account:string,address:ReaderPostAddress):Promise<void>{
    const document=await this.cached(account,address);if(!document)return;document.comments++;
    await this.save(account,document,this.generation);
  }
  async clearCache():Promise<void> {
    this.cancel();this.memory.clear();
    const operation=this.writes.catch(()=>{}).then(async()=>{if(this.storage)await this.storage.clear();});
    this.writes=operation;await operation;
  }
  async fetch(account:string,address:ReaderPostAddress):Promise<ReaderPostDocument> {
    if(!account)throw new Error('Sign in to read this post');
    const generation=++this.generation,requested:ReaderPostAddress={...address};
    const local=await this.cached(account,requested);
    if(generation!==this.generation)throw new Error('The Reader navigation changed');
    const reply=await this.transport.get(local?readerPostUpdatePath(requested):readerPostPath(requested));
    if(generation!==this.generation)throw new Error('The Reader navigation changed');
    this.transport.checkContext(account,requested.siteId);
    const server=decodeReaderPost(requested,reply);
    // updatePost changes only these model fields; initial URL/site/attachments/
    // railcar/feed data remain local because the refresh response can omit them.
    const document:ReaderPostDocument=local?{...local,rawTitle:server.rawTitle,content:server.content,
      likes:server.likes,comments:server.comments,liked:server.liked,following:server.following,
      commentsOpen:server.commentsOpen,useExcerpt:server.useExcerpt,excerpt:server.excerpt,
      updateRawResponse:server.rawResponse}:server;
    await this.save(account,document,generation);
    return document;
  }
}
