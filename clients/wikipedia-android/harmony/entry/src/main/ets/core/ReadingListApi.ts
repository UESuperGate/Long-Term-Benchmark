import { HttpTransport, Article, languageHost, normalizedTitle } from './WikiModel';
import { readingListProjectOrigin, readingListProjectLanguage } from './ReadingListProjectOriginConfig';
export interface RemoteList { id:number; default?:boolean; name:string; description?:string; deleted?:boolean; }
export interface RemoteEntry { id:number; listId:number; project:string; title:string; deleted?:boolean; }
export interface RemoteLists { lists?:RemoteList[]; entries?:RemoteEntry[]; next?:string; id?:number; batch?:RemoteId[]; type?:string; title?:string; key?:string; errorKey?:string; detail?:string; 'continue-from'?:string; }
export interface RemoteId { id:number; }
export class ReadingListError extends Error {
  constructor(message:string, public status:number, public key:string) { super(message); }
  is(value:string): boolean { return this.key.includes(value); }
}
export function remoteArticle(entry:RemoteEntry): Article {
  const language=readingListProjectLanguage(entry.project);
  const title = normalizedTitle(entry.title).normalize('NFC');
  return { language,title,pageId:0,description:'',thumbnail:'',revision:0 };
}
function id(value:number): string { if (!Number.isSafeInteger(value) || value < 1) throw new Error('Invalid remote reading-list ID'); return String(value); }
export class ReadingListApi {
  firstDate: string = '';
  private origin:string;
  constructor(private transport:HttpTransport, language:string, originOverride:string = '') {
    if (originOverride && !/^http:\/\/(127\.0\.0\.1|10\.0\.2\.2|localhost):\d+$/.test(originOverride)) throw new Error('Integration origin must be loopback');
    this.origin=originOverride || 'https://'+languageHost(language)+'.wikipedia.org';
  }
  private async request(path:string, method:string = 'GET', body:string = '', token:string = '', next:string = ''): Promise<RemoteLists> {
    const query:string[]=[];if(token)query.push('csrf_token='+encodeURIComponent(token));if(next)query.push('next='+encodeURIComponent(next));
    const reply=await this.transport.request(this.origin+'/api/rest_v1/data/lists/'+path+(query.length?'?'+query.join('&'):''),method,body);
    let data:RemoteLists={};try{if(reply.body.trim())data=JSON.parse(reply.body) as RemoteLists;}catch(error){throw new ReadingListError('Invalid reading-list service response',reply.status,'invalid-response');}
    if(reply.status<200||reply.status>=300)throw new ReadingListError(data.detail || data.title || 'Reading-list service HTTP '+reply.status,reply.status,data.errorKey || data.title || data.type || data.key || '');
    // Only the initial snapshot/change page can establish a safe sync cursor.
    // Setup, entry pages and upload acknowledgements must never advance it.
    if(method==='GET' && !next && (path==='' || path.startsWith('changes/since/'))){
      const safe=data['continue-from'];
      if(safe!==undefined && (typeof safe!=='string' || !Number.isFinite(Date.parse(safe))))throw new Error('Invalid reading-list sync timestamp');
      this.firstDate=safe ? new Date(safe).toISOString() : reply.date && Number.isFinite(Date.parse(reply.date)) ? new Date(Date.parse(reply.date)-4000).toISOString() : '';
    }
    return data;
  }
  async setup(token:string): Promise<void> { try{await this.request('setup','POST','{}',token);}catch(error){if(!(error instanceof ReadingListError) || !error.is('already-set-up'))throw error as Error;} }
  async teardown(token:string): Promise<void> { try{await this.request('teardown','POST','{}',token);}catch(error){if(!(error instanceof ReadingListError) || !error.is('not-set-up'))throw error as Error;} }
  private async pages(path:string, field:string): Promise<RemoteLists> {
    let next='';const seen=new Set<string>(), lists:RemoteList[]=[], entries:RemoteEntry[]=[];
    for(let cycle=0;cycle<256;cycle++){
      const result=await this.request(path,'GET','','',next);
      if(field==='lists' && !Array.isArray(result.lists) || field==='entries' && !Array.isArray(result.entries) || field==='changes' && !Array.isArray(result.lists) && !Array.isArray(result.entries))throw new Error('Incomplete reading-list service response');
      (result.lists || []).forEach((list)=>{id(list.id);if(!list.deleted && (typeof list.name!=='string' || !list.name.trim()))throw new Error('Invalid remote reading list');});
      (result.entries || []).forEach((entry)=>{id(entry.id);});
      if(result.lists)lists.push(...result.lists);if(result.entries)entries.push(...result.entries);
      next=result.next || '';if(!next)return {lists,entries};
      if(seen.has(next))throw new Error('Reading-list continuation repeated');seen.add(next);
    }throw new Error('Reading-list continuation limit exceeded; sync remains pending');
  }
  async lists(): Promise<RemoteList[]> { return (await this.pages('','lists')).lists || []; }
  async entries(listId:number): Promise<RemoteEntry[]> { return (await this.pages(id(listId)+'/entries/','entries')).entries || []; }
  async changes(since:string): Promise<RemoteLists> { if(!Number.isFinite(Date.parse(since)))throw new Error('Invalid sync date');return this.pages('changes/since/'+encodeURIComponent(since),'changes'); }
  async create(token:string,name:string,description:string): Promise<number> { const result=await this.request('','POST',JSON.stringify({name,description}),token);id(result.id || 0);return result.id || 0; }
  async update(token:string,listId:number,name:string,description:string): Promise<void> { await this.request(id(listId),'PUT',JSON.stringify({name,description}),token); }
  async deleteList(token:string,listId:number): Promise<void> { await this.request(id(listId),'DELETE','',token); }
  async deleteEntry(token:string,listId:number,entryId:number): Promise<void> { await this.request(id(listId)+'/entries/'+id(entryId),'DELETE','',token); }
  async add(token:string,listId:number,pages:Article[]): Promise<number[]> {
    if(!pages.length || pages.length>50)throw new Error('Reading-list batch must contain 1 to 50 pages');
    const batch=pages.map((page)=>({
      project:readingListProjectOrigin(page.language),
      title:normalizedTitle(page.title).normalize('NFC').replace(/ /g,'_')
    }));
    const response=await this.request(id(listId)+'/entries/'+(batch.length===1?'':'batch'),'POST',JSON.stringify(batch.length===1?batch[0]:{batch}),token);
    const ids=batch.length===1?[response.id || 0]:(response.batch || []).map((value)=>value.id);
    if(ids.length!==batch.length)throw new Error('Incomplete remote entry acknowledgement');ids.forEach((value)=>id(value));return ids;
  }
}
