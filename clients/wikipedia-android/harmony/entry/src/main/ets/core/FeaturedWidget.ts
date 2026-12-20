import { Article, StateStorage, htmlText, validLanguage } from './WikiModel';
import { attributes } from './Reader';

// WidgetFeaturedPageWorker begins after the first heading and ignores empty links.
export function featuredCandidates(html:string):string[] {
  const heading=html.indexOf('</h2>'),start=heading<0?0:heading+5,result:string[]=[];
  const pattern=/<a\s+([^>]*?)>([\s\S]*?)<\/a>/gi;pattern.lastIndex=start;
  let match:RegExpExecArray|null;
  while((match=pattern.exec(html))!==null){
    const href=attributes(match[1])['href'] || '';
    if(!href.startsWith('/wiki/')||!htmlText(match[2]).trim())continue;
    let title:string;
    try{title=decodeURIComponent(href.substring(6).split('#')[0]).replace(/_/g,' ');}catch(_){continue;}
    if(title&&!result.includes(title))result.push(title);
  }
  return result;
}
interface FeaturedCache {language:string;saved:number;page:Article;}
export interface FeaturedWidgetResult {page:Article;stale:boolean;}
export class FeaturedWidgetCache {
  constructor(private storage:StateStorage,private now:()=>number=()=>Date.now()){}
  async load(language:string,fetch:()=>Promise<Article>,force:boolean=false):Promise<FeaturedWidgetResult> {
    validLanguage(language);const raw=await this.storage.read();let previous:FeaturedCache|null=null;
    if(raw){try{const parsed=JSON.parse(raw) as FeaturedCache;if(parsed.language===language&&parsed.page?.language===language&&parsed.page.title&&Number.isFinite(parsed.saved))previous=parsed;}catch(_){/* A damaged optional cache must not prevent a fresh fetch. */}}
    const now=this.now();
    if(!force&&previous&&now>=previous.saved&&now-previous.saved<3600000&&new Date(previous.saved).toISOString().substring(0,10)===new Date(now).toISOString().substring(0,10))return {page:previous.page,stale:false};
    try{
      const page=await fetch();if(page.language!==language||!page.title)throw new Error('Featured article is unavailable');
      const next:FeaturedCache={language,saved:now,page};await this.storage.write(JSON.stringify(next));return {page,stale:false};
    }catch(error){if(previous)return {page:previous.page,stale:true};throw error as Error;}
  }
}
