import { RpcStruct, RpcValue, RpcDate } from './XmlRpc';
export interface Post {id:string;title:string;content:string;excerpt:string;status:string;type:string;link:string;modified:string;parentId?:string;scheduledAt?:number;localDraftKey?:string;categoryIds?:number[];format?:string;siteRevision?:string;}
export const PAGE_STATUS_LABELS: string[] = ['Published', 'Drafts', 'Scheduled', 'Trash'];
export const PAGE_STATUS_FILTERS: string[] = ['publish,private', 'draft,pending', 'future', 'trash'];
export interface Comment {id:string;postId:string;author:string;content:string;status:string;}
export interface MediaSize {name:string;file:string;width:number;height:number;mime:string;url:string;}
export interface Media {id:string;title:string;url:string;mime:string;caption:string;description:string;thumbnail:string;parent:string;created:string;width:number;height:number;sizes:MediaSize[];altText?:string;}
function text(value:RpcValue|undefined):string{return typeof value==='string'||typeof value==='number'?String(value):'';}
export function postModel(value:RpcStruct):Post {
  const wireStatus=text(value.post_status);
  const publishedDate=value.post_date_gmt;
  const date=publishedDate instanceof RpcDate?publishedDate.value:text(publishedDate);
  const utc=/^(\d{4})-?(\d{2})-?(\d{2})[T ](\d{2}):(\d{2}):(\d{2})Z?$/.exec(date);
  const when=utc?Date.parse(`${utc[1]}-${utc[2]}-${utc[3]}T${utc[4]}:${utc[5]}:${utc[6]}Z`):NaN;
  // WordPress XML-RPC returns future content with wire status "publish".
  const status=wireStatus==='publish'&&when>Date.now()?'future':wireStatus;
  const post:Post={id:text(value.post_id),title:text(value.post_title),content:text(value.post_content),excerpt:text(value.post_excerpt),status,type:text(value.post_type),link:text(value.link),modified:JSON.stringify(value.post_modified_gmt),parentId:text(value.post_parent)};
  if(status==='future'&&Number.isFinite(when))post.scheduledAt=when;
  const terms=value.terms;
  if(Array.isArray(terms)){
    const categoryIds:number[]=[];
    for(const raw of terms){
      if(!raw||typeof raw!=='object'||Array.isArray(raw))continue;
      const term=raw as RpcStruct;
      const id=Number(text(term.term_id));
      if(term.taxonomy==='category'&&Number.isSafeInteger(id)&&id>0)categoryIds.push(id);
    }
    if(categoryIds.length)post.categoryIds=categoryIds;
  }
  const format=text(value.post_format);
  if(format)post.format=format;
  return post;
}
export function commentModel(value:RpcStruct):Comment{return {id:text(value.comment_id),postId:text(value.post_id),author:text(value.author),content:text(value.content),status:text(value.status)};}
export function mediaSizes(metadata:RpcStruct,originalUrl:string):MediaSize[] {
  const raw=metadata.sizes;if(!raw||typeof raw!=='object'||Array.isArray(raw))return [];
  const sizes=raw as RpcStruct,names=Object.keys(sizes),out:MediaSize[]=[];
  const clean=originalUrl.split(/[?#]/)[0];
  const slash=clean.lastIndexOf('/');
  const base=slash>=0?clean.substring(0,slash+1):clean;
  for(let index=0;index<names.length;index++){
    const name=names[index],entry=sizes[name];
    if(!entry||typeof entry!=='object'||Array.isArray(entry))continue;
    const row=entry as RpcStruct,file=text(row.file);if(!file||file.includes('..')||file.includes('/')||file.includes('\\'))continue;
    const width=Math.max(0,Number(row.width)||0),height=Math.max(0,Number(row.height)||0);
    if(!width||!height)continue;
    out.push({name,file,width,height,mime:text(row['mime-type'])||text(row.mime_type)||mediaMime(file),url:base+file});
  }
  return out.sort((left,right)=>left.name.localeCompare(right.name));
}
export function mediaModel(value:RpcStruct):Media{
  const url=text(value.link),metadata=value.metadata && typeof value.metadata==='object'&&!Array.isArray(value.metadata)?value.metadata as RpcStruct:{};
  return {id:text(value.attachment_id),title:text(value.title),url,mime:text(value.mime_type)||mediaMime(url.split(/[?#]/)[0]),caption:text(value.caption),description:text(value.description),thumbnail:text(value.thumbnail),parent:text(value.parent),created:value.date_created_gmt instanceof RpcDate?value.date_created_gmt.value:text(value.date_created_gmt),width:Math.max(0,Number(metadata.width)||0),height:Math.max(0,Number(metadata.height)||0),sizes:mediaSizes(metadata,url)};
}
export function mediaUpdate(value:Media):RpcStruct{return {post_title:value.title,post_content:value.description,post_excerpt:value.caption};}
export function newPost(type:string):Post{return {id:'',title:'',content:'',excerpt:'',status:'draft',type,link:'',modified:''};}
export function postRevision(post:Post):string {
  return JSON.stringify([post.title,post.content,post.excerpt,post.status,post.parentId||'0',post.scheduledAt||0,
    post.format||'standard',(post.categoryIds||[]).slice().sort((a,b)=>a-b)]);
}
export function postChangedOnSite(local:Post,remote:Post):boolean {
  return remote.modified!==local.modified || (local.siteRevision!==undefined && local.siteRevision!==postRevision(remote));
}
export function draftKey(post:Post):string{return post.localDraftKey||post.id;}
export function copyPageDraft(page:Post,key:string):Post {
  const draft=newPost('page');
  draft.title=page.title;draft.content=page.content;draft.localDraftKey=key;
  draft.categoryIds=page.categoryIds?.slice();draft.format=page.format;
  return draft;
}
export function postContent(post:Post,status:string,now:number=Date.now()):RpcStruct {
  const content:RpcStruct={post_type:post.type,post_title:post.title,post_content:post.content,post_excerpt:post.excerpt,post_status:status};
  if(post.localDraftKey&&!post.id){
    if(post.categoryIds?.length)content.terms={category:post.categoryIds};
    if(post.format&&post.format!=='standard')content.post_format=post.format;
  }
  if(status==='future'){
    const when=post.scheduledAt??NaN;
    if(!Number.isFinite(when)||when-now<60_000)throw new Error('Choose a publish time at least one minute in the future.');
    content.post_date_gmt=new RpcDate(new Date(when).toISOString().slice(0,19).replace(/-/g,'')+'Z');
  }else if(status==='publish'&&post.status==='future'){
    content.post_date_gmt=new RpcDate(new Date(now).toISOString().slice(0,19).replace(/-/g,'')+'Z');
  }
  return content;
}
const MEDIA_MIME_TYPES:Record<string,string>={
  jpg:'image/jpeg',jpeg:'image/jpeg',png:'image/png',gif:'image/gif',webp:'image/webp',
  heic:'image/heic',heif:'image/heif',avif:'image/avif',svg:'image/svg+xml',
  mp4:'video/mp4',m4v:'video/mp4',mov:'video/quicktime',webm:'video/webm',wmv:'video/x-ms-wmv',
  avi:'video/avi',mpg:'video/mpeg',ogv:'video/ogg','3gp':'video/3gpp','3g2':'video/3gpp2',
  mp3:'audio/mpeg',ogg:'audio/ogg',wav:'audio/wav',m4a:'audio/mp4',
  pdf:'application/pdf',txt:'text/plain',doc:'application/msword',
  docx:'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  ppt:'application/vnd.ms-powerpoint',pps:'application/vnd.ms-powerpoint',
  pptx:'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  ppsx:'application/vnd.openxmlformats-officedocument.presentationml.slideshow',
  odt:'application/vnd.oasis.opendocument.text',xls:'application/vnd.ms-excel',
  xlsx:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',key:'application/keynote',zip:'application/zip'
};

export function mediaMime(name:string):string {
  const extension=name.split('.').pop()!.toLowerCase();
  return Object.prototype.hasOwnProperty.call(MEDIA_MIME_TYPES,extension)?MEDIA_MIME_TYPES[extension]:'';
}
