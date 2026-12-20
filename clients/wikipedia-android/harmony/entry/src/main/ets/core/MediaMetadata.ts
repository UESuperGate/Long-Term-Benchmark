import { ArticleDocument, PageRef, MediaDetails, MediaDerivative, TimedTextTrack, languageHost, normalizedTitle, htmlText } from './WikiModel';
import { imageTitle } from './Media';
import { trustedResource, canonicalResource } from './Reader';
import { trustedTimedText } from './VideoPlayer';

interface Value {value?:string;}
interface TimedTextInfo {src?:string;kind?:string;srclang?:string;label?:string;type?:string;}
interface Info {url?:string;thumburl?:string;descriptionurl?:string;mime?:string;width?:number;height?:number;size?:number;sha1?:string;derivatives?:MediaDerivative[];timedtext?:TimedTextInfo[];extmetadata?:Record<string,Value>;}
interface InfoPage {title?:string;imageinfo?:Info[];videoinfo?:Info[];}
interface InfoResponse {error?:{info?:string;code?:string;};query?:{pages?:InfoPage[];};}
export function mediaInfoUrl(page:PageRef,title:string,video:boolean=false):string {
  const prefix=video?'vi':'ii',name=normalizedTitle(title.includes(':')?title:'File:'+title);
  const values:Record<string,string>={titles:name,variant:page.language};
  values[prefix+'prop']='url|mime|size|sha1|extmetadata'+(video?'|derivatives|timedtext':'');values[prefix+'urlwidth']='1280';values[prefix+'extmetadatalanguage']=page.language;
  return 'https://'+languageHost(page.language)+'.wikipedia.org/w/api.php?format=json&formatversion=2&action=query&prop='+(video?'videoinfo':'imageinfo')+'&'+Object.keys(values).map((key)=>encodeURIComponent(key)+'='+encodeURIComponent(values[key])).join('&');
}
export function isMediaInfoUrl(url:string):boolean {return trustedResource(url) && /\/w\/api\.php\?format=json&formatversion=2&action=query&prop=(?:imageinfo|videoinfo)&/.test(url);}
export function parseTimedText(entries:TimedTextInfo[]|undefined):TimedTextTrack[] {
  if(!Array.isArray(entries))return [];
  const tracks:TimedTextTrack[]=[];
  for(const entry of entries){
    const src=(entry.src||'').trim(),kind=(entry.kind||'subtitles').trim(),srclang=(entry.srclang||'').trim(),label=htmlText(entry.label||srclang);
    if(!trustedTimedText(src) || !['subtitles','captions'].includes(kind) || !/^[a-z]{2,3}(?:-[A-Za-z0-9]+)*$/.test(srclang) || label.length>120)continue;
    if(tracks.some((track)=>track.src===src || track.srclang===srclang))continue;
    tracks.push({src,kind,srclang,label});
  }
  return tracks;
}
export function parseMediaInfo(text:string,title:string=''):MediaDetails {
  const response=JSON.parse(text) as InfoResponse;
  if(response.error)throw new Error(response.error.info || response.error.code || 'Media metadata unavailable');
  const page=response.query?.pages?.[0],info=page?.imageinfo?.[0] || page?.videoinfo?.[0];
  if(!info?.url)throw new Error('Image details are unavailable');
  const metadata=info.extmetadata;
  return {title:page?.title || title,url:canonicalResource(info.url),thumbnail:canonicalResource(info.thumburl || info.url),descriptionUrl:info.descriptionurl || '',mime:info.mime || '',width:info.width || 0,height:info.height || 0,
    artist:htmlText(metadata?.Artist?.value || ''),credit:htmlText(metadata?.Credit?.value || ''),license:htmlText(metadata?.LicenseShortName?.value || ''),licenseUrl:metadata?.LicenseUrl?.value || '',description:htmlText(metadata?.ImageDescription?.value || ''),attributionRequired:metadata?.AttributionRequired?.value==='true',derivatives:info.derivatives || [],sizeBytes:info.size && info.size>0?info.size:0,sha1:/^[a-f0-9]{40}$/.test(info.sha1 || '')?info.sha1:'',timedText:parseTimedText(info.timedtext)};
}
export function articleMediaInfo(document:ArticleDocument):string[] {
  const urls:string[]=[];
  const add=(title:string,video:boolean):void=>{if(!title || title==='File:')return;const url=mediaInfoUrl(document.page,title,video);if(!urls.includes(url))urls.push(url);};
  (document.media || []).filter((item)=>item.showInGallery && ['image','video'].includes(item.type)).forEach((item)=>add(item.title,item.type==='video'));
  const lead=document.summary?.thumbnail?.source;
  if(lead && trustedResource(lead))add(imageTitle(lead),false);
  return urls;
}
