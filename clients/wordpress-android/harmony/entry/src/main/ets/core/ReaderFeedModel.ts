import { HttpReply } from './WordPress';
import { ReaderFeedRow } from './ReaderFeed';
import { wordPressReaderTitleText } from './vendor/WordPressReaderTitle';
import { wordPressReaderExcerptText, wordPressReaderHtml4Text } from './vendor/WordPressReaderBody';

interface ReaderFeedDiscussion {comments_open?:boolean;comment_count?:number;}
interface ReaderFeedAuthor {name?:string;URL?:string;avatar_URL?:string;has_avatar?:boolean;}
interface ReaderFeedSite {ID?:number;name?:string;URL?:string;is_private?:boolean;jetpack?:boolean;organization_id?:number;}
interface ReaderFeedMetaData {site?:ReaderFeedSite;}
interface ReaderFeedMeta {data?:ReaderFeedMetaData;}
interface ReaderFeedDto {
  ID?:number;site_ID?:number;feed_ID?:number;feed_item_ID?:number;
  title?:string;excerpt?:string;content?:string;URL?:string;site_URL?:string;site_name?:string;
  date?:string;date_liked?:string;tagged_on?:string;score?:number;like_count?:number;comment_count?:number;
  i_like?:boolean;is_following?:boolean;comments_open?:boolean;use_excerpt?:boolean;
  is_external?:boolean;site_is_private?:boolean;is_jetpack?:boolean;site_is_atomic?:boolean;
  is_seen?:boolean;author?:ReaderFeedAuthor;discussion?:ReaderFeedDiscussion;meta?:ReaderFeedMeta;
  discover_metadata?:Object;
}
interface ReaderFeedEnvelope {posts?:ReaderFeedDto[];}
export interface ReaderFeedPost extends ReaderFeedRow {
  rawTitle:string;rawExcerpt:string;siteName:string;siteUrl:string;url:string;
  external:boolean;privateSite:boolean;privateAtomic:boolean;jetpack:boolean;
  discover:boolean;seen:boolean;seenSupported:boolean;organizationId:number;
  authorName:string;authorUrl:string;authorAvatar:string;
}
function text(value:string|undefined):string {return typeof value==='string'?value:'';}
function integer(value:number|undefined):number {
  if(value===undefined)return 0;
  if(!Number.isSafeInteger(value))throw new Error('Reader numeric identifier/count exceeds the supported exact range');
  return value;
}
// ReaderPost.fromJson retains every unprojected attachment, railcar, tag and
// Discover field in rawResponse. Original title/excerpt codecs are used here;
// feed summaries must never use the Stats/HTML5 title projection.
export function decodeReaderFeedPost(value:ReaderFeedDto):ReaderFeedPost {
  if(!value||typeof value!=='object'||Array.isArray(value))throw new Error('Invalid Reader feed post');
  const site=value.meta?.data?.site,discussion=value.discussion;
  const discover=value.discover_metadata;
  return {blogId:String(integer(site?site.ID:value.site_ID)),postId:String(integer(value.ID)),
    feedId:String(integer(value.feed_ID)),feedItemId:String(integer(value.feed_item_ID)),
    title:wordPressReaderTitleText(text(value.title)),excerpt:wordPressReaderExcerptText(text(value.excerpt)),
    rawTitle:text(value.title),rawExcerpt:text(value.excerpt),content:text(value.content),
    likes:integer(value.like_count),comments:integer(discussion?discussion.comment_count:value.comment_count),
    following:value.is_following===true,liked:value.i_like===true,
    commentsOpen:discussion?discussion.comments_open===true:value.comments_open===true,useExcerpt:value.use_excerpt===true,
    published:text(value.date),dateLiked:text(value.date_liked),dateTagged:text(value.tagged_on),
    score:typeof value.score==='number'?value.score:0,
    siteName:site?text(site.name):wordPressReaderHtml4Text(text(value.site_name)),
    siteUrl:site?text(site.URL):text(value.site_URL),url:text(value.URL),external:value.is_external===true,
    privateSite:site?site.is_private===true:value.site_is_private===true,
    privateAtomic:value.site_is_atomic===true,jetpack:site?site.jetpack===true:value.is_jetpack===true,
    discover:!!discover&&typeof discover==='object'&&!Array.isArray(discover),
    seen:value.is_seen===true,seenSupported:value.is_seen!==undefined,
    organizationId:site?integer(site.organization_id):0,
    authorName:wordPressReaderHtml4Text(text(value.author?.name)),authorUrl:text(value.author?.URL),
    authorAvatar:value.author?.has_avatar===false?'':text(value.author?.avatar_URL),
    rawResponse:JSON.stringify(value)};
}
export function decodeReaderFeed(reply:HttpReply):ReaderFeedPost[] {
  if(reply.status<200||reply.status>=300)throw new Error('Could not load the Reader feed');
  const envelope=JSON.parse(reply.body) as ReaderFeedEnvelope;
  if(!envelope||typeof envelope!=='object'||Array.isArray(envelope))throw new Error('Invalid Reader feed response');
  // JSONObject.optJSONArray returns null for a missing/non-array posts member.
  return Array.isArray(envelope.posts)?envelope.posts.map((post:ReaderFeedDto)=>decodeReaderFeedPost(post)):[];
}
export function readerFeedCanLike(post:ReaderFeedPost):boolean {return (!post.external||post.jetpack)&&!post.discover;}
