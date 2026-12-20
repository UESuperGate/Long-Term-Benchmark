import { HttpReply } from './WordPress';
import { StatsVisitsContext, StatsVisitsStorage, StatsVisitsTransport } from './StatsVisits';

export interface StatsLatestPost {
  id:string;title:string;url:string;publishedAt:number;featuredImage:string;
  views:number;likes:number;comments:number;dayViews:StatsLatestPostDay[];
}
export interface StatsLatestPostDay {period:string;views:number;}
export interface StatsLatestPostShare {mimeType:'text/plain';text:string;subject:string;}
export function hasStatsLatestPostData(post:StatsLatestPost):boolean {return post.views>0||post.comments>0||post.likes>0;}
export function statsLatestPostChart(post:StatsLatestPost):StatsLatestPostDay[] {
  // LatestPostSummaryMapper takes the final30 entries without sorting or
  // changing the repository's complete source series.
  return post.dayViews.slice(-30).map((day:StatsLatestPostDay)=>({period:day.period,views:day.views}));
}
export function statsLatestPostShare(post:StatsLatestPost):StatsLatestPostShare {
  // StatsNavigator sends raw URL as EXTRA_TEXT and raw API title as SUBJECT.
  // The UI's decoded plain title must not replace that original subject.
  return {mimeType:'text/plain',text:post.url,subject:post.title};
}
type IntegerValue=number|string|null;
interface LatestPostReply {
  found?:IntegerValue;
  posts?:LatestPostItem[]|null;
}
interface LatestPostItem {
  ID:IntegerValue;title?:string|null;URL?:string|null;date?:string|null;
  featured_image?:string|null;like_count?:IntegerValue;
  discussion?:{comment_count?:IntegerValue}|null;
}
interface LatestPostStatsReply {views?:IntegerValue;fields?:string[]|null;data?:(number|string)[][]|null;}
interface LatestPostCacheEntry {account:string;siteId:string;fetchedAt:number;post:StatsLatestPost;}
interface LatestPostCache {schema:number;entries:LatestPostCacheEntry[];}

function integer(value:IntegerValue|undefined):number {
  if(value===undefined||value===null)return 0;
  if((typeof value!=='number'&&typeof value!=='string')||!/^[-+]?\d+$/.test(String(value)))throw new Error('Invalid latest-post count');
  const number=Number(value);if(!Number.isSafeInteger(number))throw new Error('Latest-post count exceeds supported precision');return number;
}
function body(reply:HttpReply):string {
  if(reply.status<200||reply.status>=300)throw new Error('Could not load latest post (HTTP '+reply.status+').');
  return reply.body;
}
function site(siteId:string):string {
  if(!/^\d+$/.test(siteId)||Number(siteId)<=0)throw new Error('Invalid statistics site');return '/rest/v1.1/sites/'+siteId;
}
export function latestPostListPath(siteId:string):string {
  return site(siteId)+'/posts?order_by=date&number=1&type=post&fields=ID%2Ctitle%2CURL%2Cdiscussion%2Clike_count%2Cdate%2Cfeatured_image';
}
export function latestPostStatsPath(siteId:string,postId:string):string {
  if(!/^\d+$/.test(postId)||Number(postId)<=0)throw new Error('Invalid latest post');return site(siteId)+'/stats/post/'+postId;
}
// LatestPostInsightsStore chooses posts[0] only when found>0. The response's
// title remains HTML here; the presentation layer must decode it as source UI does.
export function decodeLatestPostList(reply:HttpReply):StatsLatestPost|null {
  const response=JSON.parse(body(reply)) as LatestPostReply;
  if(!response||typeof response!=='object'||Array.isArray(response))throw new Error('Invalid latest-post response');
  if(integer(response.found)<=0||!response.posts?.length)return null;
  const post=response.posts[0],id=integer(post.ID);
  if(id<=0)throw new Error('Invalid latest post');
  const publishedAt=post.date?Date.parse(post.date):0;if(!Number.isFinite(publishedAt))throw new Error('Invalid latest-post date');
  return {id:String(id),title:post.title||'',url:post.URL||'',publishedAt,featuredImage:post.featured_image||'',
    views:0,likes:integer(post.like_count),comments:integer(post.discussion?.comment_count),dayViews:[]};
}
export function decodeLatestPostStatistics(post:StatsLatestPost,reply:HttpReply):StatsLatestPost {
  const response=JSON.parse(body(reply)) as LatestPostStatsReply;
  if(!response||typeof response!=='object'||Array.isArray(response))throw new Error('Invalid latest-post statistics');
  const result=JSON.parse(JSON.stringify(post)) as StatsLatestPost;result.views=integer(response.views);
  // Original InsightsMapper specifically requires these first two fields;
  // an unrelated/reordered series must not be interpreted as views.
  result.dayViews=response.fields&&response.data&&response.fields[0]==='period'&&response.fields[1]==='views'?
    response.data.map((row:(number|string)[])=>{
      if(typeof row[0]!=='string'||row.length<2)throw new Error('Invalid latest-post series');
      return {period:row[0],views:integer(row[1])};
    }):[];
  return result;
}
function copy(post:StatsLatestPost):StatsLatestPost {return JSON.parse(JSON.stringify(post)) as StatsLatestPost;}
function validPost(post:StatsLatestPost):boolean {
  return !!post&&typeof post.id==='string'&&/^\d+$/.test(post.id)&&Number(post.id)>0&&
    typeof post.title==='string'&&typeof post.url==='string'&&typeof post.featuredImage==='string'&&Number.isFinite(post.publishedAt)&&
    [post.views,post.likes,post.comments].every((value:number)=>Number.isSafeInteger(value))&&Array.isArray(post.dayViews)&&
    post.dayViews.every((day:StatsLatestPostDay)=>!!day&&typeof day.period==='string'&&Number.isSafeInteger(day.views));
}

export class StatsLatestPostRepository {
  private state:LatestPostCache={schema:1,entries:[]};
  private context:StatsVisitsContext={account:'',siteId:''};
  private generation:number=0;
  private pending:Promise<void>=Promise.resolve();
  constructor(private storage:StatsVisitsStorage,private transport:StatsVisitsTransport,private now:()=>number=()=>Date.now()){}
  async open():Promise<void> {
    const text=await this.storage.read();if(!text)return;
    const state=JSON.parse(text) as LatestPostCache;
    if(!state||state.schema!==1||!Array.isArray(state.entries)||state.entries.some((entry:LatestPostCacheEntry)=>
      !entry||typeof entry.account!=='string'||!entry.account||typeof entry.siteId!=='string'||!/^\d+$/.test(entry.siteId)||
      Number(entry.siteId)<=0||!Number.isFinite(entry.fetchedAt)||!validPost(entry.post)))throw new Error('Saved latest-post statistics could not be opened');
    this.state=state;
  }
  select(context:StatsVisitsContext):void {this.generation++;this.context={account:context.account,siteId:context.siteId};}
  private checkContext():void {
    if(!this.context.account)throw new Error('Sign in to load latest post');
    if(this.transport.checkContext)this.transport.checkContext(this.context.account,this.context.siteId);
  }
  private check(generation:number):void {if(generation!==this.generation)throw new Error('The latest-post account or site changed');this.checkContext();}
  private entry():LatestPostCacheEntry|null {
    this.checkContext();return this.state.entries.find((row:LatestPostCacheEntry)=>row.account===this.context.account&&row.siteId===this.context.siteId)||null;
  }
  cached():StatsLatestPost|null {const entry=this.entry();return entry?copy(entry.post):null;}
  async fetch(forced:boolean=false):Promise<StatsLatestPost|null> {
    this.checkContext();const generation=this.generation,context={account:this.context.account,siteId:this.context.siteId};
    const cached=this.entry(),now=this.now();
    if(!forced&&cached&&cached.fetchedAt>now-5*60*1000&&cached.fetchedAt<=now)return copy(cached.post);
    const listReply=await this.transport.get(latestPostListPath(context.siteId),forced);this.check(generation);
    const post=decodeLatestPostList(listReply);
    // The pinned store makes no detail call or new cache write on an empty list.
    if(!post)return null;
    const statsReply=await this.transport.get(latestPostStatsPath(context.siteId,post.id),forced);this.check(generation);
    const result=decodeLatestPostStatistics(post,statsReply);
    const change=this.pending.catch(()=>{}).then(async()=>{
      this.check(generation);
      const state:LatestPostCache=JSON.parse(JSON.stringify(this.state)) as LatestPostCache;
      state.entries=state.entries.filter((entry:LatestPostCacheEntry)=>entry.account!==context.account||entry.siteId!==context.siteId);
      state.entries.push({account:context.account,siteId:context.siteId,fetchedAt:this.now(),post:copy(result)});
      await this.storage.write(JSON.stringify(state));this.state=state;this.check(generation);
    });
    this.pending=change;await change;return copy(result);
  }
  flush():Promise<void> {return this.pending;}
}
