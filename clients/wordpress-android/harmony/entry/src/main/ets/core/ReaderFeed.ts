// ReaderPostLogic / ReaderPostTable, frozen WordPress Android 23.6 and 23.7.
// The model fields below are source projections, not a replacement HTML parser.
// Callers must retain the complete DTO and use the existing original codecs.
export type ReaderFeedAction='newer'|'older'|'gap'|'refresh';
export type ReaderFeedResult='unchanged'|'changed'|'new';
export type ReaderFeedVersion='23.6'|'23.7';
export interface ReaderFeedTag {slug:string;type:number;endpoint:string;}
export interface ReaderFeedTarget {kind:'tag'|'blog'|'feed';tag?:ReaderFeedTag;id?:string;}
export interface ReaderFeedRow {
  blogId:string;postId:string;feedId:string;feedItemId:string;
  title:string;excerpt:string;content:string;likes:number;comments:number;
  following:boolean;liked:boolean;commentsOpen:boolean;useExcerpt:boolean;
  published:string;dateLiked:string;dateTagged:string;score:number;rawResponse:string;
  bookmarked?:boolean;
}
export interface ReaderFeedSnapshot {rows:ReaderFeedRow[];gapKey:string;}
export interface ReaderFeedUpdate {snapshot:ReaderFeedSnapshot;result:ReaderFeedResult;}
export const READER_FEED_REQUEST_SIZE:number=20;
export const READER_FEED_DISPLAY_SIZE:number=200;
// Utils3.10 DateTimeUtils.iso8601UTCFromDate uses yyyy-MM-dd'T'HH:mm:ssZ
// then replaces +0000 with Z. Keep the source's second precision for saves.
export function readerSavedTimestamp(milliseconds:number):string {return new Date(milliseconds).toISOString().replace(/\.\d{3}Z$/,'Z');}
export function readerRelativeEndpoint(endpoint:string):string {
  if(endpoint.startsWith('http')){
    const read=endpoint.indexOf('/read/');if(read>=0)return endpoint.substring(read+1);
    const version=endpoint.indexOf('/v1/');if(version>=0)return endpoint.substring(version+4);
  }
  return endpoint;
}
// sanitizeSlug is deliberately the original ReaderUtils.sanitizeWithDashes
// stage. Its URI-valid fast path must not be replaced by generic slugification.
export function readerTagEndpoint(tag:ReaderFeedTag,storedEndpoint:string,sanitizeSlug:(slug:string)=>string):string|null {
  if(tag.endpoint)return readerRelativeEndpoint(tag.endpoint);
  if(storedEndpoint)return readerRelativeEndpoint(storedEndpoint);
  if(tag.type===0)return null;
  return 'read/tags/'+sanitizeSlug(tag.slug)+'/posts';
}
function formEncode(value:string):string {
  // java.net.URLEncoder UTF-8, including its space/+ and punctuation rules.
  return encodeURIComponent(value).replace(/%20/g,'+').replace(/[!'()~]/g,(part:string)=>'%'+part.charCodeAt(0).toString(16).toUpperCase());
}
export function readerFeedPath(target:ReaderFeedTarget,action:ReaderFeedAction,relativeEndpoint:string,before:string=''):string {
  let path:string;
  if(target.kind==='tag'){
    if(!relativeEndpoint)throw new Error('The Reader tag has no stored endpoint');
    path=relativeEndpoint+'?number=20&order=DESC';
    if((action==='older'||action==='gap')&&before)path+='&before='+formEncode(before);
    path+='&meta=site,likes';
  }else{
    if(!target.id||!/^\d+$/.test(target.id))throw new Error('Invalid Reader stream identifier');
    path='read/'+(target.kind==='blog'?'sites/':'feed/')+target.id+'/posts/?meta=site,likes';
    if(action==='older'&&before)path+='&before='+formEncode(before);
  }
  return '/rest/v1.2/'+path;
}
export function readerFeedRowKey(row:ReaderFeedRow):string {return row.blogId+'|'+row.postId;}
export function sameReaderFeedPost(a:ReaderFeedRow,b:ReaderFeedRow):boolean {
  return a.blogId===b.blogId&&a.postId===b.postId&&a.feedId===b.feedId&&a.feedItemId===b.feedItemId
    &&a.likes===b.likes&&a.comments===b.comments&&a.following===b.following&&a.liked===b.liked
    &&a.commentsOpen===b.commentsOpen&&a.useExcerpt===b.useExcerpt&&a.title===b.title
    &&a.excerpt===b.excerpt&&a.content===b.content;
}
// comparePosts uses getBlogPost(..., true): the global post-table projection
// excludes the text column. Preserve that source quirk; comparing two complete
// cached documents would incorrectly classify nonempty content as unchanged.
export function compareReaderFeedPosts(server:ReaderFeedRow[],globalRows:ReaderFeedRow[]):ReaderFeedResult {
  let changed=false;
  for(const row of server){const old=globalRows.find((candidate:ReaderFeedRow)=>readerFeedRowKey(candidate)===readerFeedRowKey(row));
    if(!old)return 'new';if(!sameReaderFeedPost(row,{...old,content:''}))changed=true;}
  return changed?'changed':'unchanged';
}
function sortValue(row:ReaderFeedRow,tag?:ReaderFeedTag):string|number {
  if(tag?.type===0&&tag.endpoint.endsWith('/read/liked'))return row.dateLiked;
  if(tag?.type===0&&tag.endpoint.endsWith('/read/following'))return row.published;
  if(tag?.type===4)return row.score;
  if(tag&&(tag.type===5||tag.endpoint.toLowerCase().includes('/read/tags/')))return row.dateTagged;
  return row.published;
}
export function sortReaderFeedRows(rows:ReaderFeedRow[],tag?:ReaderFeedTag):ReaderFeedRow[] {
  return rows.slice().sort((a:ReaderFeedRow,b:ReaderFeedRow)=>{
    const left=sortValue(a,tag),right=sortValue(b,tag);return left===right?0:left<right?1:-1;
  });
}
export function readerFeedBefore(snapshot:ReaderFeedSnapshot,action:ReaderFeedAction,tag?:ReaderFeedTag):string {
  const rows=sortReaderFeedRows(snapshot.rows,tag);
  const row=action==='gap'?rows.find((item:ReaderFeedRow)=>readerFeedRowKey(item)===snapshot.gapKey):rows[rows.length-1];
  if(!row)return '';return String(sortValue(row,tag));
}
// This returns complete stream associations; the display limit belongs to the
// query/UI, not to the global model store (which other streams may reference).
export function mergeReaderFeed(snapshot:ReaderFeedSnapshot,serverRows:ReaderFeedRow[],globalRows:ReaderFeedRow[],action:ReaderFeedAction,tag?:ReaderFeedTag):ReaderFeedUpdate {
  const result=compareReaderFeedPosts(serverRows,globalRows);
  let rows=snapshot.rows.slice(),gapKey=snapshot.gapKey;
  if(result==='unchanged')return {result,snapshot:{rows,gapKey:action==='gap'?'':gapKey}};
  let incoming=serverRows.slice(),newGap='';
  const deleteBeforeGap=():void=>{
    const marker=rows.find((item:ReaderFeedRow)=>readerFeedRowKey(item)===gapKey);
    if(marker){const value=sortValue(marker,tag);rows=rows.filter((item:ReaderFeedRow)=>sortValue(item,tag)>=value);}
    gapKey='';
  };
  if(tag){
    if(action==='newer'&&incoming.length>=2&&rows.length>0&&!incoming.some((item:ReaderFeedRow)=>rows.some((old:ReaderFeedRow)=>readerFeedRowKey(old)===readerFeedRowKey(item)))){
      newGap=readerFeedRowKey(incoming[incoming.length-2]);incoming.pop();if(gapKey)deleteBeforeGap();
    }else if(action==='gap')deleteBeforeGap();
    else if(action==='refresh'){rows=[];gapKey='';}
  }
  for(const item of incoming){const index=rows.findIndex((old:ReaderFeedRow)=>readerFeedRowKey(old)===readerFeedRowKey(item));
    if(index<0)rows.push(item);else rows[index]=item;}
  if(newGap)gapKey=newGap;
  return {result,snapshot:{rows:sortReaderFeedRows(rows,tag),gapKey}};
}
// Both flags are persisted separately in 23.7. A request start is not a
// completed update, and failed completion still ends the update lifecycle.
export class ReaderFeedLoadState {
  requested:boolean=false;updated:boolean=false;updating:boolean=false;
  constructor(private version:ReaderFeedVersion){}
  start():void {this.updating=true;if(this.version==='23.7')this.requested=true;else this.updated=true;}
  finish():void {this.updating=false;this.updated=true;}
  acceptsDataLoaded():boolean {return this.updated;}
  forceRefresh(listType:string):boolean {return listType==='TAGS'||(this.version==='23.6'&&listType==='FOLLOWED_BLOGS');}
}
