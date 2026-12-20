import { PageRef, languageHost, normalizedTitle, validLanguage } from './WikiModel';

export interface ArticleLink { page:PageRef; anchor:string; }
export function articleLink(value:string):ArticleLink|null {
  const match=/^(?:https?|wikipedia):\/\/([a-z0-9-]+)(?:\.m)?\.wikipedia\.org(\/[^#?]*)?(?:\?([^#]*))?(?:#(.*))?$/i.exec(value.trim());
  if(!match)return null;
  let language=validLanguage(match[1]),path=match[2] || '/',title='';
  const query:Record<string,string>={};
  (match[3] || '').split('&').filter((part)=>!!part).forEach((part)=>{const at=part.indexOf('=');query[decodeURIComponent(at<0?part:part.slice(0,at))]=decodeURIComponent((at<0?'':part.slice(at+1)).replace(/\+/g,' '));});
  if(query.oldid || query.diff || (query.action && query.action!=='view'))return null;
  if(path.startsWith('/wiki/'))title=decodeURIComponent(path.slice(6));
  else if(path==='/w/index.php')title=query.title || '';
  else {
    const variant=/^\/([a-z]{2,3}(?:-[a-z]+)?)\/(.+)$/.exec(path);
    if(!variant)return null;
    const next=validLanguage(variant[1]);if(languageHost(next)!==languageHost(language))return null;
    language=next;title=decodeURIComponent(variant[2]);
  }
  if(query.variant){const variant=validLanguage(query.variant);if(languageHost(variant)!==languageHost(language))return null;language=variant;}
  return {page:{language,title:normalizedTitle(title)},anchor:decodeURIComponent(match[4] || '')};
}
