import { HttpReply } from './WordPress';
import { ReaderPostAddress, ReaderPostDocument, readerPostPath, readerCanLikePost } from './ReaderPost';

export interface ReaderActionTransport {
  request(path:string,method:string,body?:string):Promise<HttpReply>;
  checkContext(account:string,siteId:string):void;
}
export interface ReaderEngagement {
  liked:boolean;likes:number;following:boolean;busyLike:boolean;busyFollow:boolean;
}
interface FollowReply {subscribed?:boolean|string;is_following?:boolean|string;}
interface FeedInfo {feed_URL?:string;meta?:FeedInfoMeta;}
interface FeedInfoMeta {data?:FeedInfoData;}
interface FeedInfoData {feed?:FeedInfo;}
function formEncode(value:string):string {return encodeURIComponent(value).replace(/%20/g,'+').replace(/[!'()~]/g,(part:string)=>'%'+part.charCodeAt(0).toString(16).toUpperCase());}
function boolean(value:boolean|string|undefined):boolean {
  return value===true||(typeof value==='string'&&value.toLowerCase()==='true');
}
function jsonObject(reply:HttpReply):FollowReply {
  if(reply.status<200||reply.status>=300)throw new Error('Could not update the Reader post');
  const result=JSON.parse(reply.body) as FollowReply;
  if(!result||typeof result!=='object'||Array.isArray(result))throw new Error('Invalid Reader action response');
  return result;
}
export function readerLikePath(address:ReaderPostAddress,liked:boolean):string {
  readerPostPath(address);
  return '/rest/v1.1/sites/'+address.siteId+'/posts/'+address.postId+'/likes/'+(liked?'new':'mine/delete');
}
export function readerFollowPath(siteId:string,following:boolean):string {
  readerPostPath({siteId,postId:'1'});
  return '/rest/v1.1/sites/'+siteId+'/follows/'+(following?'new?source=android':'mine/delete');
}
export function readerFollowSucceeded(reply:HttpReply,following:boolean):boolean {
  const result=jsonObject(reply);
  const subscribed=Object.keys(result).includes('subscribed')?boolean(result.subscribed):boolean(result.is_following);
  return subscribed===following;
}

// Source: ReaderPostActions.performLikeActionLocal/Remote and
// ReaderBlogActions.followBlogById/internalUnfollowBlogByUrl. Optimistic state
// reverts on failure; no failed write is silently retried with a new account.
export class ReaderActions {
  private generation:number=0;
  private account:string='';
  private address:ReaderPostAddress={siteId:'',postId:''};
  private siteUrl:string='';
  private feedId:string='0';private feedUrl:string='';private externalFeed:boolean=false;private canLike:boolean=true;
  private state:ReaderEngagement={liked:false,likes:0,following:false,busyLike:false,busyFollow:false};
  constructor(private transport:ReaderActionTransport){}
  select(account:string,post:ReaderPostDocument):void {
    readerPostPath(post.address);
    this.generation++;this.account=account;this.address={...post.address};
    this.siteUrl=post.siteUrl;
    this.feedId=post.feedId||post.address.feedId||'0';this.feedUrl='';
    this.externalFeed=(post.address.siteId==='0'&&this.feedId!=='0')||post.address.siteId===this.feedId;
    this.canLike=readerCanLikePost(post);
    this.state={liked:post.liked,likes:post.likes,following:post.following,busyLike:false,busyFollow:false};
  }
  cancel():void {
    this.generation++;this.account='';this.address={siteId:'',postId:''};this.siteUrl='';
    this.feedId='0';this.feedUrl='';this.externalFeed=false;this.canLike=true;
    this.state={liked:false,likes:0,following:false,busyLike:false,busyFollow:false};
  }
  snapshot():ReaderEngagement {return {liked:this.state.liked,likes:this.state.likes,following:this.state.following,busyLike:this.state.busyLike,busyFollow:this.state.busyFollow};}
  private check(generation:number):void {
    if(generation!==this.generation)throw new Error('The Reader account or post changed');
    if(!this.account)throw new Error('Sign in to update this post');
    this.transport.checkContext(this.account,this.address.siteId);
  }
  async like(liked:boolean):Promise<boolean> {
    const generation=this.generation;this.check(generation);
    if(!this.canLike)throw new Error('Likes are unavailable for this Reader post');
    if(this.state.busyLike)throw new Error('The Reader like is still being updated');
    if(this.state.liked===liked)return false;
    const previous=this.snapshot();this.state.liked=liked;this.state.likes=Math.max(0,this.state.likes+(liked?1:-1));this.state.busyLike=true;
    try{
      jsonObject(await this.transport.request(readerLikePath(this.address,liked),'POST'));
      this.check(generation);return true;
    }catch(error){
      if(generation===this.generation){this.state.liked=previous.liked;this.state.likes=previous.likes;}
      throw error as Error;
    }finally{if(generation===this.generation)this.state.busyLike=false;}
  }
  async follow(following:boolean):Promise<boolean> {
    const generation=this.generation;this.check(generation);
    if(this.state.busyFollow)throw new Error('The Reader follow is still being updated');
    if(this.state.following===following)return false;
    const previous=this.state.following,siteUrl=this.siteUrl;this.state.following=following;this.state.busyFollow=true;
    try{
      let path:string;
      if(this.externalFeed){
        if(!this.feedUrl){
          const info=await this.transport.request('/rest/v1.1/read/feed/'+this.feedId,'GET');this.check(generation);
          if(info.status<200||info.status>=300)throw new Error('Could not load the Reader feed');
          const parsed=JSON.parse(info.body) as FeedInfo;
          this.feedUrl=parsed.meta?.data?.feed?.feed_URL||parsed.feed_URL||'';
        }
        if(!this.feedUrl)throw new Error('The Reader feed URL is missing');
        path='/rest/v1.1/read/following/mine/'+(following?'new?source=android&url=':'delete?url=')+formEncode(this.feedUrl);
      }else path=readerFollowPath(this.address.siteId,following);
      let reply=await this.transport.request(path,'POST');this.check(generation);
      // Original explicitly falls back by URL for a deleted site's unfollow403.
      if(reply.status===403&&!following&&siteUrl&&!this.externalFeed){
        const encoded=formEncode(siteUrl);
        reply=await this.transport.request('/rest/v1.1/read/following/mine/delete?url='+encoded,'POST');this.check(generation);
      }
      if(!readerFollowSucceeded(reply,following))throw new Error('Could not change following');
      return true;
    }catch(error){if(generation===this.generation)this.state.following=previous;throw error as Error;}
    finally{if(generation===this.generation)this.state.busyFollow=false;}
  }
}
