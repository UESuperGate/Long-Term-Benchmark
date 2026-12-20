import { HttpReply } from './WordPress';
import { ReaderFeedTag } from './ReaderFeed';
import { wordPressReaderHtml4Text } from './vendor/WordPressReaderBody';
export interface ReaderMenuItem extends ReaderFeedTag {title:string;displayName:string;}
export interface ReaderMenuLabels {following:string;discover:string;liked:string;bookmarked:string;bookmarkedTitle:string;}
interface ReaderMenuTopic {title?:string;display_name?:string;slug?:string;URL?:string;}
interface ReaderMenuReply {default?:Record<string,ReaderMenuTopic>;subscribed?:Record<string,ReaderMenuTopic>;}
export interface ReaderMenuStorage {readMenu(account:string):Promise<string>;writeMenu(account:string,value:string):Promise<void>;}
export interface ReaderMenuTransport {get(path:string):Promise<HttpReply>;checkContext(account:string):void;}
function text(value:string|undefined):string {return typeof value==='string'?value:'';}
function slugFromEndpoint(endpoint:string):string {
  if(!endpoint.endsWith('/posts'))return '';
  const start=endpoint.indexOf('/read/tags/');if(start<0)return '';
  const end=endpoint.indexOf('/',start+11);return end<0?'':endpoint.substring(start+11,end);
}
export function createReaderMenuItem(slug:string,displayName:string,title:string,endpoint:string,type:number,sanitize:(title:string)=>string):ReaderMenuItem {
  if(!slug)slug=type===5?'bookmarked-posts':title?sanitize(title):slugFromEndpoint(endpoint);
  return {slug,displayName,title,endpoint,type};
}
export function decodeReaderMenu(reply:HttpReply,labels:ReaderMenuLabels,sanitize:(title:string)=>string):ReaderMenuItem[] {
  if(reply.status<200||reply.status>=300)throw new Error('Could not load Reader topics');
  const value=JSON.parse(reply.body) as ReaderMenuReply;
  if(!value||typeof value!=='object'||Array.isArray(value))throw new Error('Invalid Reader topics response');
  const rows:ReaderMenuItem[]=[];
  for(const group of ['default','subscribed']){
    const topics=group==='default'?value.default:value.subscribed;
    if(!topics||typeof topics!=='object'||Array.isArray(topics))continue;
    for(const key of Object.keys(topics)){
      const topic=topics[key];if(!topic||typeof topic!=='object'||Array.isArray(topic))continue;
      const endpoint=text(topic.URL);let type=group==='default'?0:1;
      if(type===0&&endpoint.includes('/read/list/'))type=3;
      const row=createReaderMenuItem(wordPressReaderHtml4Text(text(topic.slug)),wordPressReaderHtml4Text(text(topic.display_name)),wordPressReaderHtml4Text(text(topic.title)),endpoint,type,sanitize);
      // These labels are app resources in the original, not untranslated API text.
      if(type===0){if(endpoint.endsWith('/read/following'))row.displayName=labels.following;
        else if(endpoint.endsWith('/read/liked'))row.displayName=labels.liked;
        else if(endpoint.endsWith('read/sites/53424024/posts'))row.displayName=labels.discover;}
      rows.push(row);
    }
  }
  rows.push(createReaderMenuItem('',labels.bookmarked,labels.bookmarkedTitle,'',5,sanitize));
  // Internal Discover-card association tag is retained, but not a network menu.
  rows.push(createReaderMenuItem('','','','',7,sanitize));
  return rows;
}
function sameTag(a:ReaderMenuItem,b:ReaderMenuItem):boolean {return a.type===b.type&&a.slug.toLowerCase()===b.slug.toLowerCase();}
export function mergeReaderMenu(local:ReaderMenuItem[],server:ReaderMenuItem[],authenticated:boolean):ReaderMenuItem[]{
  // Original logged-out updater must preserve locally followed topics.
  if(authenticated)return server.slice();
  const rows=local.slice();for(const row of server){const index=rows.findIndex((old:ReaderMenuItem)=>sameTag(row,old));if(index<0)rows.push(row);else rows[index]=row;}return rows;
}
export class ReaderMenuRepository {
  private generation:number=0;private writes:Promise<void>=Promise.resolve();
  constructor(private transport:ReaderMenuTransport,private storage:ReaderMenuStorage){}
  cancel():void {this.generation++;}
  private check(account:string,generation:number):void {if(generation!==this.generation)throw new Error('Reader topics changed');this.transport.checkContext(account);}
  async cached(account:string):Promise<ReaderMenuItem[]> {
    const generation=this.generation;this.check(account,generation);await this.writes.catch(()=>{});
    const raw=await this.storage.readMenu(account);this.check(account,generation);if(!raw)return [];
    try{const rows=JSON.parse(raw) as ReaderMenuItem[];
      if(Array.isArray(rows)&&rows.every((row:ReaderMenuItem)=>typeof row.slug==='string'&&typeof row.endpoint==='string'&&typeof row.title==='string'&&typeof row.displayName==='string'&&Number.isInteger(row.type)))return rows;
    }catch(error){}return [];
  }
  async update(account:string,authenticated:boolean,language:string,labels:ReaderMenuLabels,sanitize:(title:string)=>string):Promise<ReaderMenuItem[]> {
    const generation=++this.generation,local=await this.cached(account);
    const locale=encodeURIComponent(language).replace(/%20/g,'+').replace(/[!'()~]/g,(part:string)=>'%'+part.charCodeAt(0).toString(16).toUpperCase());
    const reply=await this.transport.get('/rest/v1.3/read/menu?locale='+locale);this.check(account,generation);
    const rows=mergeReaderMenu(local,decodeReaderMenu(reply,labels,sanitize),authenticated);
    const write=this.writes.catch(()=>{}).then(async()=>{this.check(account,generation);await this.storage.writeMenu(account,JSON.stringify(rows));this.check(account,generation);});
    this.writes=write;await write;return rows;
  }
  async drain():Promise<void>{this.cancel();await this.writes.catch(()=>{});}
}
