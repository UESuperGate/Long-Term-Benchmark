import { ArticleDocument, PageRef, languageHost } from './WikiModel';
import { trustedResource } from './Reader';

interface RelatedPage { thumbnail?:{source?:string;}; }
interface RelatedResponse { error?:{info?:string;code?:string;};query?:{pages?:RelatedPage[];}; }
export function relatedUrl(page:PageRef):string {
  // Keep the query and encoding identical to the pinned PCS Footer request.
  const values:Record<string,string>={format:'json',formatversion:'2',origin:'*',action:'query',prop:'pageimages|description|info',inprop:'varianttitles',piprop:'thumbnail',pithumbsize:'250',pilimit:'3',generator:'search',gsrsearch:'morelike:'+page.title,gsrnamespace:'0',gsrlimit:'3',gsrqiprofile:'classic_noboostlinks',uselang:'content',smaxage:'86400',maxage:'86400'};
  return 'https://'+languageHost(page.language)+'.wikipedia.org/w/api.php?'+Object.keys(values).map((key)=>key+'='+encodeURIComponent(values[key]).replace(/%20/g,'+')).join('&');
}
export function readerResources(document:ArticleDocument):string[] {
  if(document.format!=='mobile-html' || !document.html.includes('/data/javascript/mobile/pcs'))return [];
  return ['https://'+languageHost(document.page.language)+'.wikipedia.org/api/rest_v1/data/i18n/pcs',relatedUrl(document.page)];
}
export function isRelatedUrl(url:string):boolean {return trustedResource(url) && url.includes('/w/api.php?format=json&formatversion=2&origin=*&action=query&prop=pageimages%7Cdescription%7Cinfo&') && url.includes('&gsrsearch=morelike%3A');}
export function relatedImages(text:string):string[] {
  const data=JSON.parse(text) as RelatedResponse;
  if(data.error)throw new Error(data.error.info || data.error.code || 'Related articles are unavailable');
  const result:string[]=[];
  (data.query?.pages || []).forEach((page)=>{const url=page.thumbnail?.source;if(url && trustedResource(url) && !result.includes(url))result.push(url);});return result;
}
