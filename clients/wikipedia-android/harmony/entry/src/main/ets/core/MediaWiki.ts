import { RevisionContext, validRevision } from './RevisionActions';
import { AuthRequest, AuthSubmission, RegistrationInfo, RegistrationSubmission, RegistrationUser, UsernameAvailability, authChallenge, authParameters, registrationParameters } from './Authentication';
import { RawNotifications, NotificationBatch, notificationItem } from './Notifications';
import { parseMediaInfo } from './MediaMetadata';
import { DescriptionContext, localDescription, descriptionEditable, validateDescription, updateShortDescription } from './Descriptions';
import { Article, ArticleDocument, Coordinate, LanguageCount, EditOutcome, EditSource, HttpTransport, LanguageLink, LoginOutcome, PageRef, Revision, SearchBatch, WikiSection, WikiUser, languageHost, normalizedTitle } from './WikiModel';
import { attributes, mobileSections } from './Reader';
import { TalkItem, TalkPage } from './WikiModel';
import { normalizeTalk } from './Talk';
import { ActivityItem, ActivityBatch, WatchFilters, WatchStatus, ContributorStats } from './WikiModel';
import { watchParameters } from './Activity';
import {
  AggregatedAgeModulePayload,
  FeedResponse,
  FeedCard,
  buildAggregatedAgePayload,
  feedDate,
  feedCards,
  utcDateForAge
} from './Feed';
import {
  ARTICLE_TOPIC_SEARCH_LIMIT,
  ARTICLE_TOPIC_SEARCH_PROFILE,
  ARTICLE_TOPIC_SEARCH_SORT,
  InterestPageTitle,
  articleTopicSearchTerm,
  mapArticlesByTopicPages
} from './FeedPersonalization';
import { featuredCandidates } from './FeaturedWidget';
import { PageSummary, PageImage, MediaItem, MediaSource, MediaDetails, MediaDerivative, RevisionBatch, DiffItem, htmlText } from './WikiModel';

export class WikiNetworkError extends Error {status:number;constructor(message:string,status:number=0){super(message);this.name='WikiNetworkError';this.status=status;}}
// Align REST content fetches with api(): transport loss plus transient HTTP
// statuses must remain WikiNetworkError so offline committed copies can fall back.
// Permanent misses (404) and malformed bodies stay ordinary Errors.
export function wikiTransportFailure(status: number): boolean {
  return status >= 500 || status === 408 || status === 429;
}
interface ApiError { code: string; info?: string; text?: string; }
interface Thumbnail { source: string; }
interface ContentSlot { content?: string; }
interface Slots { main?: ContentSlot; }
interface ApiRevision extends Revision { slots?: Slots; }
interface MetadataValue { value?: string; }
interface ImageMetadata { Artist?: MetadataValue; Credit?: MetadataValue; LicenseShortName?: MetadataValue; LicenseUrl?: MetadataValue; ImageDescription?: MetadataValue; AttributionRequired?: MetadataValue; }
interface ApiImageInfo { url?: string; thumburl?: string; descriptionurl?: string; mime?: string; width?: number; height?: number; extmetadata?: ImageMetadata; derivatives?: MediaDerivative[]; }
interface ApiPageProps { disambiguation?: string; }
interface ApiPage {actions?:{edit?:ApiError[]|boolean;};lastrevid?:number; varianttitles?:Record<string,string>;coordinates?:Coordinate[]; ns?: number; pageid: number; title: string; index?: number; description?: string; thumbnail?: Thumbnail; pageprops?: ApiPageProps; displaytitle?: string; missing?: boolean; watched?: boolean; watchlistexpiry?: string; revisions?: ApiRevision[]; langlinks?: LanguageLink[]; imageinfo?: ApiImageInfo[]; videoinfo?: ApiImageInfo[]; }
interface RestSummary {wikibase_item?:string;description_source?:string; coordinates?:Coordinate; title?: string; titles?: RestTitles; description?: string; extract?: string; thumbnail?: PageImage; originalimage?: PageImage; timestamp?: string; namespace?: RestNamespace; type?: string; }
interface RestTitles { canonical?: string; display?: string; }
interface RestNamespace { id: number; }
interface RestMediaItem { title: string; type: string; caption?: RestCaption; showInGallery?: boolean; srcset?: MediaSource[]; section_id?: number; }
interface RestCaption { text?: string; }
interface RestMedia { revision?: string; items?: RestMediaItem[]; }
interface Tokens {rollbacktoken?:string; logintoken?: string; csrftoken?: string; watchtoken?: string; createaccounttoken?:string; }
interface NamespaceInfo { id: number; name: string; canonical?: string; }
interface ContributorUser extends RegistrationUser {editcount?:number;registration?:string;missing?:boolean;invalid?:boolean;}
interface ApiUser extends WikiUser {rights?:string[];}
interface MonthlyEditorMetric { edit_count?: number; }
interface MonthlyEditorMetrics { items?: MonthlyEditorMetric[]; }
interface Query {general?:{mainpage?:string;lang?:string;wikiid?:string;rtl?:boolean;};users?:ContributorUser[]; allmessages?:{content?:string;}[]; notifications?:RawNotifications; echomarkread?:{result?:string;errors?:Record<string,ApiError>;}; authmanagerinfo?:{requests?:AuthRequest[];}; pages?: ApiPage[]; tokens?: Tokens; userinfo?: ApiUser; globaluserinfo?: {id?: number}; watchlist?: ActivityItem[]; usercontribs?: ActivityItem[]; namespaces?: Record<string, NamespaceInfo>; }
interface TalkInfo { threaditemshtml?: TalkItem[]; }
interface TalkEdit { result?: string; newrevid?: number; edit?: Edit; }
interface TalkSubscription { page: string; commentname: string; subscribe: boolean; }
interface Continue { gsroffset?: number; gpsOffset?: number; gpsoffset?: number; rvcontinue?: string; uccontinue?: string; wlcontinue?: string; gcmcontinue?:string;gclcontinue?:string; }
export interface CategoryBatch {pages:Article[];continuation:string;}
interface DiffResponse { diff?: DiffItem[]; source?: string; }
interface Parse { title: string; displaytitle?: string; pageid: number; revid: number; text: string; sections?: WikiSection[]; }
interface ClientLogin { status: string; username?: string; message?: string; requests?: AuthRequest[]; }
interface EditCaptcha { id?: string; question?: string; type?: string; mime?: string; }
interface Edit { result: string; newrevid?: number; title?: string; captcha?: EditCaptcha; }
interface WatchResult { title: string; watched?: boolean; unwatched?: boolean; expiry?: string; }
interface Response {success?:number;entity?:{lastrevid?:number;};result?:{success?:number;};rollback?:{revid?:number;title?:string;}; error?: ApiError; errors?: ApiError[]; query?: Query; continue?: Continue; parse?: Parse; clientlogin?: ClientLogin; createaccount?:ClientLogin; edit?: Edit; discussiontoolspageinfo?: TalkInfo; discussiontoolsedit?: TalkEdit; discussiontoolssubscribe?: TalkSubscription; subscriptions?: Record<string, number>; watch?: WatchResult[]; }

export class MediaWiki {
  constructor(private transport: HttpTransport, private originOverride: string = '') {
    if (originOverride && !/^http:\/\/(127\.0\.0\.1|10\.0\.2\.2|localhost):\d+$/.test(originOverride)) throw new Error('Integration origin must be loopback');
  }
  origin(language: string): string { return this.originOverride || 'https://' + languageHost(language) + '.wikipedia.org'; }
  async pageInfo(page:PageRef):Promise<Article> {
    const response=await this.api(page.language,{action:'query',titles:normalizedTitle(page.title),prop:'info|description|pageimages',inprop:'varianttitles|displaytitle',piprop:'thumbnail',pithumbsize:'330',redirects:'',converttitles:''});
    const resolved=this.articles(response,page.language)[0];if(!resolved)throw new Error('Page is unavailable');return resolved;
  }
  async categories(page:PageRef,continuation:string=''):Promise<CategoryBatch> {
    const params:Record<string,string>={action:'query',generator:'categories',titles:normalizedTitle(page.title),prop:'info',inprop:'varianttitles|displaytitle',gclshow:'!hidden',gcllimit:'500'};
    if(continuation)params.gclcontinue=continuation;const response=await this.api(page.language,params);return {pages:this.articles(response,page.language),continuation:response.continue?.gclcontinue || ''};
  }
  async categoryMembers(page:PageRef,subcategories:boolean,continuation:string='',count:number=30):Promise<CategoryBatch> {
    if(!Number.isInteger(count)||count<1||count>500)throw new Error('Invalid category page size');
    const params:Record<string,string>={action:'query',prop:'description|pageimages|info',pilicense:'any',piprop:'thumbnail',pithumbsize:'330',generator:'categorymembers',inprop:'varianttitles|displaytitle',gcmprop:'ids|title',gcmtitle:normalizedTitle(page.title),gcmtype:subcategories?'subcat':'page',gcmlimit:String(count)};
    if(continuation)params.gcmcontinue=continuation;const response=await this.api(page.language,params);return {pages:this.articles(response,page.language),continuation:response.continue?.gcmcontinue || ''};
  }
  async featuredFeedContent(language: string, date: string): Promise<FeedResponse> {
    const path = feedDate(date);
    return JSON.parse(await this.rest({ language, title: '' }, 'feed/featured/' + path)) as FeedResponse;
  }
  async yearInReviewConfiguration(language: string): Promise<string> {
    return this.rest({ language, title: '' }, 'feed/configuration');
  }
  async yearInReviewEditCount(language: string, account: string, year: number): Promise<number> {
    if (!account || !Number.isInteger(year) || year < 1000 || year > 9999) return 0;
    const response = await this.api(language, {
      action: 'query', meta: 'userinfo|globaluserinfo', uiprop: 'groups', guiprop: 'editcount'
    });
    const user = response.query?.userinfo;
    const globalId = response.query?.globaluserinfo?.id || 0;
    if (!user || user.anonymous || user.id <= 0 || user.name !== account || !Number.isSafeInteger(globalId) || globalId <= 0) return 0;
    // The public monthly metric only needs the verified numeric global account ID.
    const path = '/api/rest_v1/metrics/edits/v3/per_editor/' + globalId + '/all_page_types/monthly/' + year + '0101/' + year + '1231';
    const reply = await this.transport.request((this.originOverride || 'https://wikimedia.org') + path, 'GET', '');
    if (reply.status !== 200) return 0;
    const metrics = JSON.parse(reply.body) as MonthlyEditorMetrics | null;
    const items = metrics?.items;
    if (!Array.isArray(items)) return 0;
    let total = 0;
    for (const item of items) {
      const count = item?.edit_count;
      if (typeof count === 'number' && Number.isSafeInteger(count) && count >= 0) total += count;
    }
    return Number.isSafeInteger(total) ? total : 0;
  }
  async featuredFeed(language: string, date: string, today: string): Promise<FeedCard[]> {
    feedDate(today);
    const data = await this.featuredFeedContent(language, date);
    return feedCards(data, language, date, today);
  }
  /**
   * Android AggregatedFeedContentClient age request:
   * GET feed/featured/{UtcDate(age)} → age-tagged module payload.
   */
  async aggregatedFeedAge(language: string, age: number, today: string): Promise<AggregatedAgeModulePayload> {
    feedDate(today);
    const days = age | 0;
    if (days < 0) throw new Error('Invalid aggregated feed age');
    const date = utcDateForAge(today, days);
    const data = await this.featuredFeedContent(language, date);
    return buildAggregatedAgePayload(data, language, date, today, days);
  }
  async nearby(language:string,lat:number,lon:number,radius:number):Promise<Article[]> {
    if(!Number.isFinite(lat)||!Number.isFinite(lon)||Math.abs(lat)>90||Math.abs(lon)>180||!Number.isInteger(radius)||radius<10||radius>10000)throw new Error('Invalid nearby search location');
    const response=await this.api(language,{action:'query',generator:'geosearch',ggscoord:lat+'|'+lon,ggsradius:String(radius),ggslimit:'75',prop:'coordinates|description|pageimages|info',inprop:'varianttitles|displaytitle',pilicense:'any',piprop:'thumbnail',pithumbsize:'320',colimit:'75'});
    return this.articles(response,language).filter((page)=>page.coordinates&&page.coordinates.length>0);
  }
  async featuredArticle(language:string,date:string):Promise<Article> {
    const cards=await this.featuredFeed(language,date,date),featured=cards.find((card)=>card.kind==='featured');
    let title=featured?.pages[0]?.title || '';
    if(!title){
      const info=await this.api(language,{action:'query',meta:'siteinfo',siprop:'general'}),main=info.query?.general?.mainpage;
      if(!main)throw new Error('The main page is unavailable');
      const parsed=await this.api(language,{action:'parse',page:main,prop:'text'});
      for(const candidate of featuredCandidates(parsed.parse?.text || '')){
        const response=await this.api(language,{action:'query',titles:candidate,prop:'info',redirects:''}),page=response.query?.pages?.[0];
        if(page&&!page.missing&&page.ns!==6&&page.ns!==-1){title=page.title;break;}
      }
    }
    if(!title)throw new Error('No featured article is available');
    const summary=await this.summary({language,title});
    return {language,title:summary.title,pageId:0,revision:0,description:summary.description || summary.extract,thumbnail:summary.thumbnail?.source || '',namespace:summary.namespace};
  }
  async talkArchives(page: PageRef, continuation: number = 0): Promise<SearchBatch> {
    const response = await this.api(page.language, { action:'query', generator:'prefixsearch', gpsnamespace:'0', gpssearch:normalizedTitle(page.title) + '/', gpslimit:'10', gpsoffset:String(continuation), prop:'info', inprop:'displaytitle', converttitles:'' });
    return { pages:this.articles(response, page.language), continuation:response.continue?.gpsoffset ?? null };
  }
  async submitTalk(page: PageRef, commentId: string, subject: string, text: string, captchaId: string = '', captchaWord: string = ''): Promise<number> {
    if (!text.trim() || (!commentId && !subject.trim())) throw new Error('Enter a subject and message');
    const response = await this.withCsrfRetry(page.language, async (token: string) => {
      const params: Record<string,string> = { action:'discussiontoolsedit', paction:commentId ? 'addcomment' : 'addtopic', page:normalizedTitle(page.title), wikitext:text, token };
      if (commentId) params.commentid = commentId; else params.sectiontitle = subject;
      if (captchaId) { params.captchaid = captchaId; params.captchaword = captchaWord; }
      return this.api(page.language, params, true);
    });
    const outcome = response.discussiontoolsedit;
    const captcha = outcome?.edit?.captcha;
    if (outcome?.result === 'error' && captcha?.id) {
      throw new Error('CAPTCHA_REQUIRED:' + JSON.stringify({
        id: captcha.id,
        question: captcha.question || '',
        type: captcha.type || '',
      }));
    }
    if (outcome?.result !== 'success' || !outcome.newrevid) throw new Error('Discussion edit was not accepted; draft retained');
    return outcome.newrevid;
  }
  async talkSubscribed(page: PageRef, name: string): Promise<boolean> {
    const response = await this.api(page.language, { action:'discussiontoolsgetsubscriptions', commentname:name });
    return response.subscriptions?.[name] === 1;
  }
  async subscribeTalk(page: PageRef, name: string, subscribe: boolean): Promise<boolean> {
    const response = await this.withCsrfRetry(page.language, async (token: string) => {
      const params: Record<string,string> = { action:'discussiontoolssubscribe', page:page.title, commentname:name, token };
      if (subscribe) params.subscribe = '1';
      return this.api(page.language, params, true);
    });
    if (!response.discussiontoolssubscribe) throw new Error('Subscription was not confirmed');
    return response.discussiontoolssubscribe.subscribe;
  }
  async talk(page: PageRef): Promise<TalkPage> {
    const metadata = await this.api(page.language, { action: 'query', titles: normalizedTitle(page.title), prop: 'info', meta: 'siteinfo', siprop: 'namespaces', redirects: '' });
    const resolved = metadata.query?.pages?.[0];
    if (!resolved) throw new Error('Page namespace is unavailable');
    const namespace = resolved.ns ?? 0;
    const target = namespace % 2 === 0 ? namespace + 1 : namespace;
    const info = metadata.query?.namespaces?.[String(target)];
    if (!info) throw new Error('This page has no discussion namespace');
    const title = namespace === target ? resolved.title : info.name + ':' + (namespace === 0 ? resolved.title : resolved.title.slice(resolved.title.indexOf(':') + 1));
    try {
      const response = await this.api(page.language, { action: 'discussiontoolspageinfo', prop: 'threaditemshtml', page: title });
      if (!response.discussiontoolspageinfo) throw new Error('Discussion information is unavailable');
      return { page: { language: page.language, title }, items: (response.discussiontoolspageinfo.threaditemshtml || []).map((item) => normalizeTalk(item)) };
    } catch (error) {
      // Fresh articles often have no Talk page yet. Android still opens an empty
      // discussion surface so the first topic can create the page on publish.
      const message = (error as Error).message || '';
      if (/^(nosuchrevid|missingtitle|invalidtitle):/i.test(message)) {
        return { page: { language: page.language, title }, items: [] };
      }
      throw new Error(message || 'Discussion information is unavailable');
    }
  }
  private async api(language: string, params: Record<string, string>, post: boolean = false, repository:string=''): Promise<Response> {
    if(repository&&!['wikidata','commons'].includes(repository))throw new Error('Invalid description repository');
    const origin=repository?(repository==='wikidata'?'https://www.wikidata.org':'https://commons.wikimedia.org'):this.origin(language);
    const pairs = ['format=json', 'formatversion=2', 'errorformat=html', 'errorsuselocal=1', 'variant=' + encodeURIComponent(language)];
    Object.keys(params).forEach((key) => pairs.push(encodeURIComponent(key) + '=' + encodeURIComponent(params[key])));
    const payload = pairs.join('&');
    const reply = await this.transport.request(origin + '/w/api.php' + (post ? '' : '?' + payload), post ? 'POST' : 'GET', post ? payload : '').catch((error:Error)=>{throw new WikiNetworkError(error.message);});
    if(wikiTransportFailure(reply.status))throw new WikiNetworkError('Wikipedia request failed: HTTP '+reply.status,reply.status);
    if (reply.status < 200 || reply.status >= 300) throw new Error('Wikipedia request failed: HTTP ' + reply.status);
    const response = JSON.parse(reply.body) as Response;
    const error = response.error || (response.errors && response.errors[0]);
    if (error) throw new Error(error.code + ': ' + (error.info || error.text || 'Request failed'));
    return response;
  }
  private articles(response: Response, language: string): Article[] {
    const pages = response.query?.pages || [];
    return pages.filter((p) => !p.missing).sort((a, b) => (a.index || 0) - (b.index || 0)).map((p) => ({
      pageId: p.pageid, title: p.title, language, description: p.description || '', thumbnail: p.thumbnail?.source || '', revision: p.revisions?.[0]?.revid || 0, namespace: p.ns, coordinates:p.coordinates,displayTitle:p.varianttitles?.[language] || p.title
    }));
  }
  async search(query: string, language: string, continuation: number | null = null, local: Article[] = [], languages:string[] = [], places:boolean = false): Promise<SearchBatch> {
    if (!query.trim()) return { pages: [], continuation: null };
    const pages: Article[] = continuation === null && query.length >= 2 && !places ? local.slice() : [];
    const common: Record<string,string> = { action: 'query', converttitles: '', prop: 'description|pageimages|coordinates|info', piprop: 'thumbnail', pilicense: 'any', pithumbsize: '330', inprop: 'varianttitles|displaytitle' };
    let next: number | null = continuation;
    if (continuation === null) {
      const params = Object.assign({}, common, { redirects: '', generator: 'prefixsearch', gpsnamespace: '0', gpssearch: query, gpslimit: '20', gpsoffset: '0' });
      const prefix = await this.api(language, params); pages.push(...this.articles(prefix, language).filter((page)=>!places || page.coordinates!==undefined && page.coordinates!==null)); next = 0;
    }
    if (pages.length < 20) {
      const params = Object.assign({}, common, { generator: 'search', gsrnamespace: '0', gsrwhat: 'text', gsrinfo: '', gsrprop: 'redirecttitle', gsrsearch: query, gsrlimit: '20', gsroffset: String(next || 0) });
      const full = await this.api(language, params); pages.push(...this.articles(full, language).filter((page)=>!places || page.coordinates!==undefined && page.coordinates!==null)); next = full.continue?.gsroffset ?? null;
    }
    const languageCounts:LanguageCount[]=[];
    if(!pages.length && next===null){
      // Android counts raw query pages in each configured language, including
      // non-geographic results in Places. These are suggestions, not totals.
      for(const candidate of languages){
        let count=0;
        if(candidate!==language){
          const prefix=await this.api(candidate,Object.assign({},common,{redirects:'',generator:'prefixsearch',gpsnamespace:'0',gpssearch:query,gpslimit:'20',gpsoffset:'0'}));
          count=prefix.query?.pages?.length || 0;
          if(!count){
            const full=await this.api(candidate,Object.assign({},common,{generator:'search',gsrnamespace:'0',gsrwhat:'text',gsrinfo:'',gsrprop:'redirecttitle',gsrsearch:query,gsrlimit:'20'}));
            count=full.query?.pages?.length || 0;
          }
        }
        languageCounts.push({language:candidate,count});
      }
    }
    const seen = new Set<string>();
    return { languageCounts, pages: pages.filter((p) => { if (seen.has(p.title)) return false; seen.add(p.title); return true; }), continuation: next };
  }
  async article(page: PageRef): Promise<ArticleDocument> {
    if (this.originOverride) return this.loopbackArticle(page);
    const title = normalizedTitle(page.title);
    const reply = await this.transport.request(this.origin(page.language) + '/api/rest_v1/page/mobile-html/' + encodeURIComponent(title), 'GET', '', page.language).catch((error:Error)=>{throw new WikiNetworkError(error.message);});
    if (wikiTransportFailure(reply.status)) throw new WikiNetworkError('Article content is unavailable: HTTP ' + reply.status,reply.status);
    if (reply.status !== 200 || !/<html\b/i.test(reply.body)) throw new Error('Article content is unavailable: HTTP ' + reply.status);
    const html = reply.body; const metadata: Record<string, string> = {};
    const tags = html.match(/<meta\b[^>]+>/gi) || [];
    tags.forEach((tag) => { const a = attributes(tag); if (a.property) metadata[a.property] = a.content; });
    const revision = /Special:Redirect\/revision\/(\d+)/.exec(html);
    const canonical = /<title>([^<]+)<\/title>/i.exec(html);
    const canonicalTitle = canonical ? htmlText(canonical[1]) : title;
    const identity: PageRef = { title: canonicalTitle, language: page.language };
    const summary = await this.summary(identity);
    const revisionId = revision ? Number(revision[1]) : 0;
    const media = await this.mediaList(identity, revisionId);
    return { page: { title: canonicalTitle, displayTitle: summary.displayTitle, language: page.language, pageId: Number(metadata['mw:pageId'] || 0), description: summary.description, thumbnail: summary.thumbnail?.source || '', revision: revisionId, namespace: summary.namespace,coordinates:summary.coordinates?[summary.coordinates]:[] }, html, sections: mobileSections(html), format: 'mobile-html', summary, media };
  }
  private async rest(page: PageRef, endpoint: string): Promise<string> {
    const reply = await this.transport.request(this.origin(page.language) + '/api/rest_v1/' + endpoint, 'GET', '', page.language).catch((error:Error)=>{throw new WikiNetworkError(error.message);});
    if (wikiTransportFailure(reply.status)) throw new WikiNetworkError('Wikipedia content request failed: HTTP ' + reply.status,reply.status);
    if (reply.status !== 200) throw new Error('Wikipedia content request failed: HTTP ' + reply.status);
    return reply.body;
  }
  // Private MediaWiki fixtures have no PCS/REST; keep production public paths unchanged.
  private shortDescription(text:string):string {
    const match=/\{\{[Ss]hort description\|(?:1=)?([^}|]+)/.exec(text);return match?match[1].trim():'';
  }
  private async loopbackArticle(page:PageRef):Promise<ArticleDocument> {
    const parsed=await this.api(page.language,{action:'parse',page:normalizedTitle(page.title),prop:'text|displaytitle|revid|sections|properties'});
    const html=parsed.parse?.text;if(!html)throw new Error('Article content is unavailable');
    const summary=await this.summary(page);const revisionId=parsed.parse?.revid||0;
    summary.displayTitle=parsed.parse?.displaytitle||summary.displayTitle;
    return {page:{title:summary.title,displayTitle:summary.displayTitle,language:page.language,pageId:parsed.parse?.pageid||0,description:summary.description,thumbnail:summary.thumbnail?.source||'',revision:revisionId,namespace:summary.namespace},html,sections:mobileSections(html),format:'mobile-html',summary,media:[]};
  }
  async summary(page: PageRef): Promise<PageSummary> {
    if(this.originOverride){
      const info=await this.api(page.language,{action:'query',titles:normalizedTitle(page.title),meta:'siteinfo',siprop:'general',prop:'info|pageimages|revisions',rvslots:'main',rvprop:'content',rvsection:'0',piprop:'thumbnail',pithumbsize:'330',redirects:'',converttitles:''});
      const first=info.query?.pages?.[0];if(!first||first.missing)throw new Error('Article summary is unavailable');
      const lead=first.revisions?.[0]?.slots?.main?.content||'';const description=this.shortDescription(lead)||first.description||'';
      const rtl=info.query?.general?.rtl;
      return {title:first.title,displayTitle:first.title,description,extract:'',thumbnail:first.thumbnail?{source:first.thumbnail.source,width:0,height:0}:null,originalImage:null,timestamp:'',namespace:first.ns||0,type:'standard',descriptionSource:localDescription(page.language)?'local':(first.description?'central':undefined),
        contentDirection:typeof rtl==='boolean'?(rtl?'rtl':'ltr'):undefined};
    }
    const data = JSON.parse(await this.rest(page, 'page/summary/' + encodeURIComponent(normalizedTitle(page.title)))) as RestSummary;
    if (!data.titles?.canonical && !data.title) throw new Error('Article summary is unavailable');
    const title = data.titles?.canonical || data.title || page.title;
    return { title, displayTitle: data.titles?.display || title,
      description: data.description || '', extract: data.extract || '', thumbnail: data.thumbnail || null, originalImage: data.originalimage || null,
      timestamp: data.timestamp || '', namespace: data.namespace?.id || 0, type: data.type || 'standard', coordinates:data.coordinates,wikibaseItem:data.wikibase_item,descriptionSource:data.description_source };
  }
  async mediaList(page: PageRef, revision: number): Promise<MediaItem[]> {
    if(this.originOverride)return [];
    const data = JSON.parse(await this.rest(page, 'page/media-list/' + encodeURIComponent(normalizedTitle(page.title)) + (revision ? '/' + revision : ''))) as RestMedia;
    if (!Array.isArray(data.items)) throw new Error('Article media list is unavailable');
    return data.items.map((item) => ({ title: item.title, type: item.type, caption: item.caption?.text || '', showInGallery: item.showInGallery === true,
      sources: item.srcset || [], section: item.section_id || 0 }));
  }
  async mediaDetails(page: PageRef, title: string, video: boolean = false): Promise<MediaDetails> {
    const params: Record<string, string> = { action: 'query', titles: title.includes(':') ? title : 'File:' + title, prop: video ? 'videoinfo' : 'imageinfo' };
    const prefix = video ? 'vi' : 'ii'; params[prefix + 'prop'] = 'url|mime|size|sha1|extmetadata' + (video ? '|derivatives|timedtext' : '');
    params[prefix + 'urlwidth'] = '1280'; params[prefix + 'extmetadatalanguage'] = page.language;
    const response = await this.api(page.language, params);
    return parseMediaInfo(JSON.stringify(response),title);
  }
  async random(language: string): Promise<Article[]> {
    const response = await this.api(language, { action: 'query', generator: 'random', grnnamespace: '0', grnlimit: '10', prop: 'description|pageimages', piprop: 'thumbnail', pithumbsize: '330' });
    return this.articles(response, language);
  }
  /**
   * Android InterestSelectionRepository.getArticlesByTopic /
   * Service.getArticlesByTopic(articletopic:$topic^95, classic_noboostlinks, random).
   */
  async articlesByTopic(
    language: string,
    queryTopicId: string,
    limit: number = ARTICLE_TOPIC_SEARCH_LIMIT
  ): Promise<InterestPageTitle[]> {
    if (!Number.isInteger(limit) || limit < 1 || limit > 50) throw new Error('Invalid articletopic page size');
    const response = await this.api(language, {
      action: 'query',
      generator: 'search',
      redirects: '',
      converttitles: '',
      prop: 'description|pageimages|pageprops|info|extracts',
      exchars: '500',
      exintro: '1',
      explaintext: '1',
      piprop: 'thumbnail',
      pilicense: 'any',
      gsrnamespace: '0',
      inprop: 'varianttitles|displaytitle',
      pithumbsize: '330',
      gsrsearch: articleTopicSearchTerm(queryTopicId),
      gsrlimit: String(limit),
      gsrqiprofile: ARTICLE_TOPIC_SEARCH_PROFILE,
      gsrsort: ARTICLE_TOPIC_SEARCH_SORT
    });
    return mapArticlesByTopicPages(response.query?.pages || [], language);
  }
  async languageLinks(page: PageRef): Promise<LanguageLink[]> {
    const response = await this.api(page.language, { action: 'query', prop: 'langlinks', lllimit: '500', llprop: 'autonym', redirects: '', converttitles: '', titles: page.title });
    return response.query?.pages?.[0]?.langlinks || [];
  }
  async revisions(page: PageRef): Promise<Revision[]> {
    return (await this.revisionPage(page)).items;
  }
  async revisionPage(page: PageRef, continuation: string = ''): Promise<RevisionBatch> {
    const params: Record<string, string> = { action: 'query', prop: 'revisions', rvslots: 'main', rvprop: 'timestamp|user|ids|comment|tags|size', rvlimit: '30', titles: page.title };
    if (continuation) params.rvcontinue = continuation;
    const response = await this.api(page.language, params);
    return { items:response.query?.pages?.[0]?.revisions || [], continuation:response.continue?.rvcontinue || '' };
  }
  async revisionContext(language:string,id:number):Promise<RevisionContext> {
    validRevision(id);
    const reply=await this.api(language,{action:'query',revids:String(id),prop:'revisions|info',rvprop:'ids|timestamp|user|userid|comment|size|flags',inprop:'watched',meta:'userinfo',uiprop:'rights|groups'});
    const page=reply.query?.pages?.[0],revision=page?.revisions?.find((item:ApiRevision)=>item.revid===id),user=reply.query?.userinfo;
    if(!page||!revision||!user)throw new Error('Revision details are unavailable');
    return {page:{language,title:page.title},revision,latest:page.lastrevid||0,user:{id:user.id,name:user.name,groups:user.groups||[],anonymous:user.id===0},rights:user.rights||[],watched:page.watched===true};
  }
  async nextRevision(page:PageRef,id:number):Promise<number> {
    validRevision(id);
    const reply=await this.api(page.language,{action:'query',prop:'revisions',titles:page.title,rvprop:'ids',rvstartid:String(id),rvdir:'newer',rvlimit:'2'});
    const revisions=reply.query?.pages?.[0]?.revisions;
    if(!revisions?.length)throw new Error('Adjacent revision is unavailable');
    return revisions.find((revision:ApiRevision)=>revision.revid>id)?.revid || id;
  }
  async thankRevision(language:string,id:number):Promise<void> {
    validRevision(id);
    const reply=await this.withCsrfRetry(language,(token:string)=>this.api(language,{action:'thank',rev:String(id),token,assert:'user'},true));
    if(reply.result?.success!==1)throw new Error('Thanks was not confirmed');
  }
  async undoRevision(page:PageRef,id:number,author:string,comment:string,after:number=0):Promise<EditOutcome> {
    validRevision(id);if(after!==0){validRevision(after);if(after>=id)throw new Error('Invalid undo revision range');}
    const messages=await this.api(page.language,{action:'query',meta:'allmessages',ammessages:'undo-summary',amargs:String(id)+'|'+author});
    const summary=((messages.query?.allmessages?.[0]?.content||'')+' '+comment).trim();
    const reply=await this.withCsrfRetry(page.language,(token:string)=>{
      const params:Record<string,string>={action:'edit',title:page.title,undo:String(id),summary,token,assert:'user',matags:'app-undo'};
      if(after)params.undoafter=String(after);
      return this.api(page.language,params,true);
    });
    if(reply.edit?.result!=='Success'||!reply.edit.newrevid)throw new Error('Undo was not confirmed');
    return {revision:reply.edit.newrevid,title:reply.edit.title||page.title};
  }
  async rollbackRevision(page:PageRef,author:string):Promise<EditOutcome> {
    if(!author.trim())throw new Error('Revision author is unavailable');
    const messages=await this.api(page.language,{action:'query',meta:'allmessages',ammessages:'revertpage'});
    const token=await this.token(page.language,'rollback');
    const params:Record<string,string>={action:'rollback',title:page.title,user:author,token,assert:'user',matags:'app-rollback'};
    const summary=messages.query?.allmessages?.[0]?.content;if(summary)params.summary=summary;
    const reply=await this.api(page.language,params,true);
    if(!reply.rollback?.revid)throw new Error('Rollback was not confirmed');
    return {revision:reply.rollback.revid,title:reply.rollback.title||page.title};
  }
  async revisionDiff(page: PageRef, from: number, to: number): Promise<DiffItem[]> {
    if (!Number.isSafeInteger(from) || from < 0 || !Number.isSafeInteger(to) || to <= 0) throw new Error('Invalid revision');
    const endpoint = from > 0 ? String(from) + '/compare/' + to : String(to);
    const reply = await this.transport.request(this.origin(page.language) + '/w/rest.php/v1/revision/' + endpoint, 'GET', '', page.language);
    if (reply.status !== 200) throw new Error('Revision comparison is unavailable: HTTP ' + reply.status);
    const data = JSON.parse(reply.body) as DiffResponse;
    if (from === 0 && typeof data.source === 'string') return [{ type:1, lineNumber:1, text:data.source, highlightRanges:[] }];
    if (!Array.isArray(data.diff)) throw new Error('Revision comparison is unavailable');
    return data.diff;
  }
  async user(language: string): Promise<WikiUser> {
    const response = await this.api(language, { action: 'query', meta: 'userinfo', uiprop: 'groups|blockinfo|editcount' });
    const user = response.query?.userinfo; if (!user) throw new Error('Account response missing');
    return { name: user.name, id: user.id, groups: user.groups || [], anonymous: user.id === 0 };
  }
  async contributorStats(language:string,username:string):Promise<ContributorStats> {
    if(!username.trim())throw new Error('Enter a contributor username');
    const wiki=languageHost(language).replace(/-/g,'_')+'wiki';
    const response=await this.api(language,{action:'query',list:'users',ususers:username.trim(),usprop:'editcount|groups|registration|rights',meta:'allmessages',ammessages:'project-localized-name-'+wiki});
    const user=response.query?.users?.[0];if(!user||user.missing||user.invalid)throw new Error('Contributor information is unavailable');
    if(!Number.isSafeInteger(user.editcount)||user.editcount!<0)throw new Error('Contributor edit count is unavailable');
    return {name:user.name,edits:user.editcount!,registration:user.registration||'',project:response.query?.allmessages?.[0]?.content||wiki};
  }
  async contributions(language: string, username: string, continuation: string = '', namespace: string = '', filter: string = '', oldest: boolean = false): Promise<ActivityBatch> {
    if (!username.trim()) throw new Error('Enter a contributor username');
    if (namespace && !/^\d+(?:\|\d+)*$/.test(namespace)) throw new Error('Invalid namespace filter');
    if (filter && !['minor','!minor','new','!new','top','!top'].includes(filter)) throw new Error('Invalid contribution filter');
    const params: Record<string,string> = { action:'query', list:'usercontribs', ucprop:'ids|title|timestamp|comment|size|flags|sizediff|tags', ucuser:username.trim(), uclimit:'500', ucdir:oldest ? 'newer' : 'older' };
    if (continuation) params.uccontinue = continuation; if (namespace) params.ucnamespace = namespace; if (filter) params.ucshow = filter;
    const response = await this.api(language, params);
    if (!Array.isArray(response.query?.usercontribs)) throw new Error('Contributions are unavailable');
    return { items:response.query.usercontribs.map((item) => Object.assign({}, item, { user:username.trim() })), continuation:response.continue?.uccontinue || '' };
  }
  async watchlist(language: string, filters: WatchFilters, continuation: string = ''): Promise<ActivityBatch> {
    const params = Object.assign({ action:'query', list:'watchlist', wllimit:'500', wlprop:'ids|title|flags|comment|parsedcomment|timestamp|sizes|user|loginfo' }, watchParameters(filters));
    if (!filters.types.length) return { items:[], continuation:'' };
    if (continuation) params.wlcontinue = continuation;
    const response = await this.api(language, params);
    if (!Array.isArray(response.query?.watchlist)) throw new Error('Watchlist is unavailable; sign in to your account');
    return { items:response.query.watchlist, continuation:response.continue?.wlcontinue || '' };
  }
  async watchStatus(page: PageRef): Promise<WatchStatus> {
    const response = await this.api(page.language, { action:'query', prop:'info', titles:page.title, inprop:'watched', converttitles:'', redirects:'' });
    const item = response.query?.pages?.[0]; if (!item) throw new Error('Watch status is unavailable');
    return { watched:item.watched === true, expiry:item.watchlistexpiry || '' };
  }
  async csrfToken(language: string): Promise<string> { return this.token(language,'csrf'); }
  private async withCsrfRetry<T>(language: string, run: (token: string) => Promise<T>): Promise<T> {
    const token = await this.token(language, 'csrf');
    try {
      return await run(token);
    } catch (error) {
      const message = ((error as Error)?.message || '').toLowerCase();
      if (!message.startsWith('badtoken:')) {
        throw error;
      }
      const freshToken = await this.token(language, 'csrf');
      return await run(freshToken);
    }
  }
  private async token(language: string, type: string): Promise<string> {
    const response = await this.api(language, { action: 'query', meta: 'tokens', type });
    const t = response.query?.tokens; const value = type === 'login' ? t?.logintoken : type === 'watch' ? t?.watchtoken : type === 'rollback' ? t?.rollbacktoken : t?.csrftoken;
    if (!value) throw new Error('Authentication token missing'); return value;
  }
  async login(language: string, username: string, password: string, continuation: string = '', code: string = ''): Promise<LoginOutcome> {
    return this.authenticate(language,{username,password,token:continuation,code,kind:continuation?'totp':'password'});
  }
  async authenticate(language:string,value:AuthSubmission):Promise<LoginOutcome> {
    const token=value.token || await this.token(language,'login');
    const params=authParameters(value,token);
    let response=await this.api(language,params,true),result=response.clientlogin;
    if(!result)throw new Error('Unexpected login response');
    if(result.status==='UI' && authChallenge(result.requests || [],this.origin(language)).kind==='module'){
      // Pinned LoginClient chooses TOTP once. Unsupported MFA remains explicit.
      response=await this.api(language,{action:'clientlogin',rememberMe:'',logintoken:token,logincontinue:'1',newModule:'totp'},true);result=response.clientlogin;
      if(!result)throw new Error('Unexpected authentication module response');
    }
    let requests=result.requests || [];
    if(result.status!=='PASS' && result.status!=='UI'){
      const manager=await this.api(language,{action:'query',meta:'authmanagerinfo',amirequestsfor:'login'});
      const candidates=manager.query?.authmanagerinfo?.requests || [];
      if(candidates.some((request)=>!!request.fields?.captchaId?.value))requests=candidates.filter((request)=>!!request.fields?.captchaId?.value);
    }
    return {status:result.status,username:result.username || '',message:htmlText(result.message || ''),token,requests:JSON.stringify(requests),challenge:authChallenge(requests,this.origin(language))};
  }
  async logout(language: string): Promise<void> {
    // WikipediaApp.resetAfterLogOut runs from invokeOnCompletion, including a
    // failed remote POST. A failed local secure-store clear still propagates.
    try{await this.withCsrfRetry(language, (token: string) => this.api(language, { action: 'logout', token }, true));}
    catch(error){console.warn('Remote logout unavailable; clearing local session');}
    await this.transport.clearSession();
  }
  async registrationInfo(language:string):Promise<RegistrationInfo> {
    const response=await this.api(language,{action:'query',meta:'authmanagerinfo|tokens',amirequestsfor:'create',type:'createaccount'});
    const token=response.query?.tokens?.createaccounttoken;
    if(!token)throw new Error('Registration token is unavailable');
    const requests=response.query?.authmanagerinfo?.requests || [];
    const challenge=authChallenge(requests.filter(request=>!!request.fields?.captchaId?.value),this.origin(language));
    if(requests.some(request=>(request.provider || request.id || '').toLowerCase().includes('hcaptcha')))challenge.kind='hcaptcha';
    if(challenge.kind==='unsupported')challenge.kind='none';
    return {token,challenge};
  }
  async usernameAvailability(language:string,username:string):Promise<UsernameAvailability> {
    if(!username.trim())throw new Error('Enter a username');
    const response=await this.api(language,{action:'query',list:'users',usprop:'groups|cancreate',ususers:username.trim()});
    const user=response.query?.users?.[0];if(!user)throw new Error('Username availability is unavailable');
    const issue=user.cancreateerror?.[0];return {available:user.cancreate===true,message:htmlText(issue?.html || issue?.message || issue?.key || (user.cancreate?'Username is available':'Username is unavailable'))};
  }
  async notifications(language:string,continuation:string='',wikis:string='*'):Promise<NotificationBatch> {
    const params:Record<string,string>={action:'query',meta:'notifications',notformat:'model',notlimit:'max',notwikis:wikis,notfilter:'read|!read',assert:'user'};
    if(continuation)params.notcontinue=continuation;
    const response=await this.api(language,params),items=response.query?.notifications;
    if(!items || !Array.isArray(items.list))throw new Error('Notifications are unavailable');
    return {items:items.list.map(notificationItem),continuation:items.continue || ''};
  }
  async markNotifications(language:string,ids:string[],read:boolean,wiki:string=''):Promise<void> {
    if(!ids.length || ids.length>50 || ids.some(id=>!/^\d+$/.test(id)))throw new Error('Select between 1 and 50 notifications');
    if(wiki && !/^[a-z0-9_-]+$/.test(wiki))throw new Error('Invalid notification wiki');
    const response=await this.withCsrfRetry(language,(token:string)=>{
      const params:Record<string,string>={action:'echomarkread',token,assert:'user'};
      if(wiki)params.wikis=wiki;
      params[read?'list':'unreadlist']=ids.join('|');
      return this.api(language,params,true);
    });
    const result=response.query?.echomarkread;
    if(result?.result!=='success' || (result.errors && Object.keys(result.errors).length))throw new Error('Notification state was not confirmed');
  }
  async register(language:string,value:RegistrationSubmission):Promise<string> {
    const response=await this.api(language,registrationParameters(value),true);
    if(response.createaccount?.status!=='PASS')throw new Error(htmlText(response.createaccount?.message || 'Account creation was not accepted'));
    return response.createaccount.username || value.username.trim();
  }
  async editSections(page: PageRef): Promise<WikiSection[]> {
    const response = await this.api(page.language, { action:'parse', page:page.title, prop:'sections' });
    if (!response.parse || !Array.isArray(response.parse.sections)) throw new Error('Section list is unavailable');
    // Use server section indexes; reader heading positions can include transclusions.
    return response.parse.sections;
  }
  async editSource(page: PageRef, section: string = ''): Promise<EditSource> {
    if (section && !/^\d+$/.test(section)) throw new Error('This section must be edited at its source page');
    const params: Record<string,string> = { action: 'query', prop: 'revisions|info', rvslots: 'main', rvprop: 'content|timestamp|ids', rvlimit: '1', converttitles: '', titles: page.title };
    if (section) params.rvsection = section;
    const response = await this.api(page.language, params);
    const revision = response.query?.pages?.[0]?.revisions?.[0];
    if (!revision || revision.slots?.main?.content === undefined) throw new Error('Source is unavailable');
    return { text: revision.slots.main.content, revision: revision.revid, timestamp: revision.timestamp };
  }
  async descriptionContext(page:PageRef):Promise<DescriptionContext> {
    // Android Service.getWikiTextForSectionWithInfo + MwQueryPage.getErrorForAction("edit").
    const response=await this.api(page.language,{action:'query',prop:'revisions|info',meta:'siteinfo',siprop:'general',rvslots:'main',rvprop:'content|timestamp|ids',rvlimit:'1',rvsection:'0',converttitles:'',intestactions:'edit',intestactionsdetail:'full',titles:page.title});
    const first=response.query?.pages?.[0],permission=first?.actions?.edit;
    // Missing/empty action errors mean editing is allowed; only explicit errors block.
    const errors:ApiError[]=Array.isArray(permission)?permission:(permission===false?[{code:'permissiondenied',info:'You do not have permission to edit this page'}]:[]);
    if(errors.length)throw new Error(errors[0].code+': '+htmlText(errors[0].info||errors[0].text||'Editing is restricted'));
    const revision=first?.revisions?.[0];if(!revision||revision.slots?.main?.content===undefined)throw new Error('The article lead is unavailable');
    const general=response.query?.general;
    return {text:revision.slots.main.content,revision:revision.revid,language:general?.lang&&general.lang!=='zh'?general.lang:page.language,site:general?.wikiid||''};
  }
  async submitDescription(page:PageRef,value:string,comment:string,summary:PageSummary):Promise<EditOutcome> {
    if(!descriptionEditable(page.language,summary))throw new Error('This page does not support description editing');
    const text=value.trim(),validation=validateDescription(text,page.language);if(validation.error)throw new Error(validation.error);
    // Re-read the lead and permission immediately before publishing, as Android does.
    const context=await this.descriptionContext(page);
    if(localDescription(page.language)){
      const summaryText=(summary.description?'Updated short description':'Added short description')+(comment.trim()?', '+comment.trim():'');
      return this.submitEdit(page,updateShortDescription(context.text,text),summaryText,context.revision,'0');
    }
    if(!context.site)throw new Error('The Wikipedia site identifier is unavailable');
    // Non-English descriptions write to Wikidata with a Wikidata CSRF token.
    const tokenResponse=await this.api(page.language,{action:'query',meta:'tokens',type:'csrf'},false,'wikidata'),token=tokenResponse.query?.tokens?.csrftoken;
    if(!token||token==='+\\')throw new Error('Sign in to Wikidata before editing descriptions');
    const response=await this.api(page.language,{action:'wbsetdescription',language:context.language,uselang:context.language,site:context.site,title:page.title,value:text,summary:comment.trim(),token,assert:'user',errorlang:'uselang'},true,'wikidata');
    if(response.success!==1||!response.entity?.lastrevid)throw new Error('Description edit was not confirmed; draft retained');
    return {revision:response.entity.lastrevid,title:page.title};
  }
  // Android DescriptionEditViewModel ADD_CAPTION / TRANSLATE_CAPTION → Commons wbsetlabel.
  async submitCaption(page:PageRef,value:string,comment:string,language:string=''):Promise<EditOutcome> {
    const title=page.title.trim();
    if(!/^File:/i.test(title))throw new Error('Commons captions require a File page');
    const lang=(language||page.language||'en').trim();
    const text=value.trim(),validation=validateDescription(text,lang,true);if(validation.error)throw new Error(validation.error);
    const tokenResponse=await this.api(page.language,{action:'query',meta:'tokens',type:'csrf'},false,'commons'),token=tokenResponse.query?.tokens?.csrftoken;
    if(!token||token==='+\\')throw new Error('Sign in to Commons before editing captions');
    const response=await this.api(page.language,{action:'wbsetlabel',language:lang,uselang:lang,site:'commonswiki',title,value:text,summary:comment.trim(),token,assert:'user',errorlang:'uselang'},true,'commons');
    if(response.success!==1||!response.entity?.lastrevid)throw new Error('Caption edit was not confirmed; draft retained');
    return {revision:response.entity.lastrevid,title};
  }
  async submitEdit(page: PageRef, text: string, summary: string, revision: number, section: string = '', captchaId: string = '', captchaWord: string = ''): Promise<EditOutcome> {
    if (section && !/^\d+$/.test(section)) throw new Error('Invalid edit section');
    try {
      const response = await this.withCsrfRetry(page.language, (token: string) => {
        const params: Record<string,string> = { action: 'edit', title: page.title, text, summary, baserevid: String(revision), token, assert: 'user' };
        if (section) params.section = section;
        if (captchaId) { params.captchaid = captchaId; params.captchaword = captchaWord; }
        return this.api(page.language, params, true);
      });
      if (response.edit?.result === 'Failure' && response.edit.captcha?.id) {
        throw new Error('CAPTCHA_REQUIRED:' + JSON.stringify({
          id: response.edit.captcha.id,
          question: response.edit.captcha.question || '',
          type: response.edit.captcha.type || '',
        }));
      }
      if (response.edit?.result !== 'Success') throw new Error('Edit was not accepted; draft retained');
      return { revision: response.edit.newrevid || revision, title: response.edit.title || page.title };
    } catch (error) {
      const message = (error as Error).message || '';
      if (message.startsWith('editconflict:')) throw new Error('EDIT_CONFLICT');
      throw error;
    }
  }
  async previewEdit(page: PageRef, text: string): Promise<string> {
    const reply = await this.transport.request(this.origin(page.language) + '/api/rest_v1/transform/wikitext/to/mobile-html/' + encodeURIComponent(normalizedTitle(page.title)),
      'POST', JSON.stringify({ wikitext: text }), page.language);
    if (reply.status !== 200 || !/<(?:html|section|body)\b/i.test(reply.body)) throw new Error('Preview is unavailable: HTTP ' + reply.status + '. Your draft is retained.');
    return reply.body;
  }
  async watch(page: PageRef, remove: boolean = false, expiry: string = 'never'): Promise<void> {
    if (!['never','1 week','1 month','3 months','6 months'].includes(expiry)) throw new Error('Invalid watch duration');
    const token = await this.token(page.language, 'watch');
    const params: Record<string,string> = { action: 'watch', titles: page.title, token, converttitles: '', redirects: '' };
    if (remove) params.unwatch = '1'; else params.expiry = expiry;
    const response = await this.api(page.language, params, true);
    if (!response.watch?.some((item) => remove ? item.unwatched === true : item.watched === true)) throw new Error('Watchlist change was not confirmed');
  }
}
