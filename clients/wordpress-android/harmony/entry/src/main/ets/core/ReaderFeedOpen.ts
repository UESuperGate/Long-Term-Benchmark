import { ReaderFeedPost } from './ReaderFeedModel';
import { ReaderPostAddress } from './ReaderPost';
interface DiscoverFormat {slug?:string;}
interface DiscoverPost {blog_id?:number;post_id?:number;}
interface DiscoverData {permalink?:string;featured_post_wpcom_data?:DiscoverPost;discover_fp_post_formats?:DiscoverFormat[];}
interface PostMetadata {key?:string;value?:string;}
interface OpenDto {discover_metadata?:DiscoverData;metadata?:PostMetadata[];}
export interface ReaderFeedDestination {kind:'post'|'url';address?:ReaderPostAddress;url?:string;seed:boolean;}
export function readerFeedCacheAddress(post:ReaderFeedPost):ReaderPostAddress {
  const feed=(post.blogId==='0'&&post.feedId!=='0')||post.blogId===post.feedId;
  return feed?{siteId:post.blogId,postId:post.postId,feedId:post.feedId,feedItemId:post.feedItemId}:{siteId:post.blogId,postId:post.postId};
}
function nonzero(value:number|undefined):boolean {return typeof value==='number'&&Number.isSafeInteger(value)&&value!==0;}
function longText(value:string):string {
  // StringUtils.stringToLong delegates signed decimal Long.parseLong.
  if(!/^[+-]?\d+$/.test(value)||!Number.isSafeInteger(Number(value)))return '0';return String(Number(value));
}
export function readerFeedDestination(post:ReaderFeedPost):ReaderFeedDestination {
  const raw=JSON.parse(post.rawResponse) as OpenDto,data=raw.discover_metadata;
  if(data&&typeof data==='object'&&!Array.isArray(data)){
    let type='other';
    if(Array.isArray(data.discover_fp_post_formats))for(const format of data.discover_fp_post_formats){
      if(format?.slug==='site-pick'){type='site';break;}
      if(format&&['standard-pick','image-pick','quote-pick'].includes(format.slug||'')){type='editor';break;}
    }
    if(type==='editor'){
      const source=data.featured_post_wpcom_data;
      if(source&&nonzero(source.blog_id)&&nonzero(source.post_id))return {kind:'post',address:{siteId:String(source.blog_id),postId:String(source.post_id)},seed:false};
      if(typeof data.permalink==='string'&&data.permalink)return {kind:'url',url:data.permalink,seed:false};
    }
  }
  if(Array.isArray(raw.metadata))for(const item of raw.metadata){
    if(item?.key!=='xpost_origin'||typeof item.value!=='string'||!item.value.includes(':'))continue;
    // Java String.split drops trailing empty fields.
    const pair=item.value.split(':');while(pair.length&&pair[pair.length-1]==='')pair.pop();
    if(pair.length===2){const siteId=longText(pair[0]),postId=longText(pair[1]);
      if(siteId!=='0'&&postId!=='0')return {kind:'post',address:{siteId,postId},seed:false};
      break;
    }
  }
  return {kind:'post',seed:true,address:readerFeedCacheAddress(post)};
}
