import { HttpReply } from './WordPress';
import { StatsPeriod, StatsVisitsContext, StatsVisitsStorage, StatsVisitsTransport, decodeStatsVisits, statsVisitsPath } from './StatsVisits';

// FluxC InsightsMapper plus AllTimeInsightsRestClient/SummaryRestClient/
// TodayInsightsRestClient. Today is a distinct INSIGHTS block, not an OVERVIEW
// cache query with a smaller limit (which would select an older period).
export interface StatsAllTime { date:string; visitors:number; views:number; posts:number; bestDay:string; bestDayViews:number; }
export interface StatsSummary { likes:number; comments:number; followers:number; }
export interface StatsPopular { dayOfWeek:number; hour:number; dayPercent:number; hourPercent:number; }
export function hasStatsAllTimeData(value:StatsAllTime):boolean {return value.posts>0||value.views>0||value.visitors>0||value.bestDayViews>0;}
export function hasStatsTodayData(value:StatsPeriod):boolean {return value.comments>0||value.views>0||value.likes>0||value.visitors>0;}
type CountValue=number|string|null;
interface AllTimeReply { date?:string|null; stats?:{visitors?:CountValue;views?:CountValue;posts?:CountValue;views_best_day?:string|null;views_best_day_total?:CountValue}|null; }
interface SummaryReply { likes?:CountValue;comments?:CountValue;followers?:CountValue; }
interface PopularReply {highest_day_of_week?:CountValue;highest_hour?:CountValue;highest_day_percent?:CountValue;highest_hour_percent?:CountValue;}
type InsightKind='all_time'|'summary'|'today'|'popular';
interface InsightEntry {account:string;siteId:string;kind:InsightKind;date:string;fetchedAt:number;allTime?:StatsAllTime;summary?:StatsSummary;today?:StatsPeriod;popular?:StatsPopular;}
interface InsightCache {schema:number;entries:InsightEntry[];}

function count(value:CountValue|undefined):number {
  if(value===undefined||value===null)return 0;
  if((typeof value!=='number'&&typeof value!=='string')||!/^[-+]?\d+$/.test(String(value)))throw new Error('Invalid insight count');
  const number=Number(value);if(!Number.isSafeInteger(number))throw new Error('Insight count exceeds supported precision');return number;
}
function checkedBody(reply:HttpReply):string {
  if(reply.status<200||reply.status>=300)throw new Error('Could not load insights (HTTP '+reply.status+').');
  return reply.body;
}
export function statsInsightPath(siteId:string,kind:'all_time'|'summary'|'popular'):string {
  if(!/^\d+$/.test(siteId)||Number(siteId)<=0)throw new Error('Invalid statistics site');
  return '/rest/v1.1/sites/'+siteId+'/stats'+(kind==='summary'?'/summary':kind==='popular'?'/insights':'');
}
export function decodeStatsAllTime(reply:HttpReply):StatsAllTime {
  const response=JSON.parse(checkedBody(reply)) as AllTimeReply;
  if(!response||typeof response!=='object'||Array.isArray(response))throw new Error('Invalid all-time statistics');
  const stats=response.stats;
  if(stats!==undefined&&stats!==null&&(typeof stats!=='object'||Array.isArray(stats)))throw new Error('Invalid all-time statistics');
  return {date:typeof response.date==='string'?response.date:'',visitors:count(stats?.visitors),views:count(stats?.views),
    posts:count(stats?.posts),bestDay:typeof stats?.views_best_day==='string'?stats.views_best_day:'',bestDayViews:count(stats?.views_best_day_total)};
}
export function decodeStatsSummary(reply:HttpReply):StatsSummary {
  const response=JSON.parse(checkedBody(reply)) as SummaryReply;
  if(!response||typeof response!=='object'||Array.isArray(response))throw new Error('Invalid statistics summary');
  return {likes:count(response.likes),comments:count(response.comments),followers:count(response.followers)};
}
function percentage(value:CountValue|undefined):number {
  if(value===undefined||value===null)return 0;
  if(typeof value!=='number'&&typeof value!=='string')throw new Error('Invalid insight percentage');
  const result=Number(value);if(!String(value).trim()||!Number.isFinite(result))throw new Error('Invalid insight percentage');return result;
}
export function decodeStatsPopular(reply:HttpReply):StatsPopular {
  const response=JSON.parse(checkedBody(reply)) as PopularReply;
  if(!response||typeof response!=='object'||Array.isArray(response))throw new Error('Invalid popular statistics');
  return {dayOfWeek:count(response.highest_day_of_week),hour:count(response.highest_hour),
    dayPercent:percentage(response.highest_day_percent),hourPercent:percentage(response.highest_hour_percent)};
}
// StatsDateUtils uses zero-based Monday, not Calendar's one-based Sunday.
export function statsPopularWeekday(day:number):string {return ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'][day]||'';}
export function hasStatsPopularActivity(value:StatsPopular):boolean {return value.dayPercent!==0||value.hourPercent!==0;}
function copyEntry(value:InsightEntry):InsightEntry {return JSON.parse(JSON.stringify(value)) as InsightEntry;}
function validCounts(values:number[]):boolean {return values.every((value:number)=>Number.isSafeInteger(value));}
function validEntry(entry:InsightEntry):boolean {
  if(!entry||typeof entry.account!=='string'||!entry.account.trim()||typeof entry.siteId!=='string'||!/^\d+$/.test(entry.siteId)||
    Number(entry.siteId)<=0||typeof entry.date!=='string'||!Number.isFinite(entry.fetchedAt))return false;
  if(entry.kind==='all_time'){
    const value=entry.allTime;return entry.date===''&&!!value&&typeof value.date==='string'&&typeof value.bestDay==='string'&&validCounts([value.visitors,value.views,value.posts,value.bestDayViews]);
  }
  if(entry.kind==='summary'){
    const value=entry.summary;return entry.date===''&&!!value&&validCounts([value.likes,value.comments,value.followers]);
  }
  if(entry.kind==='today'){
    const value=entry.today;return /^\d{4}-\d{2}-\d{2}$/.test(entry.date)&&!!value&&typeof value.period==='string'&&validCounts([value.views,value.visitors,value.likes,value.reblogs,value.comments,value.posts]);
  }
  if(entry.kind==='popular'){
    const value=entry.popular;return entry.date===''&&!!value&&validCounts([value.dayOfWeek,value.hour])&&Number.isFinite(value.dayPercent)&&Number.isFinite(value.hourPercent);
  }
  return false;
}

export class StatsInsightsRepository {
  private state:InsightCache={schema:1,entries:[]};
  private context:StatsVisitsContext={account:'',siteId:''};
  private generation:number=0;
  private pending:Promise<void>=Promise.resolve();
  constructor(private storage:StatsVisitsStorage,private transport:StatsVisitsTransport,private now:()=>number=()=>Date.now()){}
  async open():Promise<void> {
    const text=await this.storage.read();if(!text)return;
    const state=JSON.parse(text) as InsightCache;
    if(!state||state.schema!==1||!Array.isArray(state.entries)||state.entries.some((entry:InsightEntry)=>!validEntry(entry)))throw new Error('Saved insights could not be opened');
    this.state=state;
  }
  select(context:StatsVisitsContext):void {this.generation++;this.context={account:context.account,siteId:context.siteId};}
  private checkContext():void {
    if(!this.context.account)throw new Error('Sign in to load insights');
    if(this.transport.checkContext)this.transport.checkContext(this.context.account,this.context.siteId);
  }
  private check(generation:number):void {if(generation!==this.generation)throw new Error('The insights account or site changed');}
  private cached(kind:InsightKind,date:string):InsightEntry|null {
    this.checkContext();
    const context=this.context,entry=this.state.entries.find((row:InsightEntry)=>row.account===context.account&&row.siteId===context.siteId&&row.kind===kind&&row.date===date);
    return entry?copyEntry(entry):null;
  }
  cachedAllTime():StatsAllTime|null {const entry=this.cached('all_time','');return entry?.allTime||null;}
  cachedSummary():StatsSummary|null {const entry=this.cached('summary','');return entry?.summary||null;}
  cachedPopular():StatsPopular|null {const entry=this.cached('popular','');return entry?.popular||null;}
  cachedToday(date:string):StatsPeriod|null {this.checkContext();statsVisitsPath(this.context.siteId,'DAYS',date,1);const entry=this.cached('today',date);return entry?.today||null;}
  async fetchAllTime(forced:boolean=false):Promise<StatsAllTime> {return (await this.fetch('all_time','',forced)).allTime as StatsAllTime;}
  async fetchSummary(forced:boolean=false):Promise<StatsSummary> {return (await this.fetch('summary','',forced)).summary as StatsSummary;}
  async fetchPopular(forced:boolean=false):Promise<StatsPopular> {return (await this.fetch('popular','',forced)).popular as StatsPopular;}
  async fetchToday(date:string,forced:boolean=false):Promise<StatsPeriod> {return (await this.fetch('today',date,forced)).today as StatsPeriod;}
  private async fetch(kind:InsightKind,date:string,forced:boolean):Promise<InsightEntry> {
    this.checkContext();
    const generation=this.generation,context={account:this.context.account,siteId:this.context.siteId};
    const path=kind==='today'?statsVisitsPath(context.siteId,'DAYS',date,1):statsInsightPath(context.siteId,kind);
    const cached=this.cached(kind,date),now=this.now();
    if(!forced&&cached&&cached.fetchedAt>now-5*60*1000&&cached.fetchedAt<=now)return cached;
    const reply=await this.transport.get(path,forced);this.check(generation);
    const entry:InsightEntry={account:context.account,siteId:context.siteId,kind,date,fetchedAt:this.now()};
    if(kind==='all_time')entry.allTime=decodeStatsAllTime(reply);
    else if(kind==='summary')entry.summary=decodeStatsSummary(reply);
    else if(kind==='popular')entry.popular=decodeStatsPopular(reply);
    else {
      const visits=decodeStatsVisits(reply,1,'DAYS');
      entry.today=visits.periods[0]||{period:'',views:0,visitors:0,likes:0,reblogs:0,comments:0,posts:0};
    }
    const change=this.pending.catch(()=>{}).then(async()=>{
      this.check(generation);
      const state:InsightCache=JSON.parse(JSON.stringify(this.state)) as InsightCache;
      state.entries=state.entries.filter((row:InsightEntry)=>!(row.account===context.account&&row.siteId===context.siteId&&row.kind===kind&&row.date===date));
      state.entries.push(copyEntry(entry));await this.storage.write(JSON.stringify(state));this.state=state;this.check(generation);this.checkContext();
    });
    this.pending=change;await change;return copyEntry(entry);
  }
  flush():Promise<void> {return this.pending;}
}
