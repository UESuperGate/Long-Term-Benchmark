import { HttpReply } from './WordPress';
import { StatsGranularity } from './WordPressStatsAndPlans';
import { statsPeriodRange } from './StatsPeriod';

// FluxC 2.55.1 VisitAndViewsRestClient, TimeStatsMapper and StatsRequestSqlUtils.
export interface StatsPeriod {
  period:string; views:number; visitors:number; likes:number;
  reblogs:number; comments:number; posts:number;
}
export interface StatsVisits { date:string; periods:StatsPeriod[]; }
export interface StatsVisitsStorage { read():Promise<string>; write(value:string):Promise<void>; }
export interface StatsVisitsTransport { get(path:string,forced:boolean):Promise<HttpReply>; checkContext?(account:string,siteId:string):void; }
export interface StatsVisitsContext { account:string; siteId:string; }
interface VisitsResponse { date?:string; fields?:string[]; data?:(string|number|null)[][]; }
interface CacheEntry { account:string; siteId:string; granularity:StatsGranularity; date:string; quantity:number; fetchedAt:number; visits:StatsVisits; }
interface CacheState { schema:number; entries:CacheEntry[]; }

export function statsVisitsPath(siteId:string,granularity:StatsGranularity,date:string,quantity:number=15):string {
  if(!/^\d+$/.test(siteId)||Number(siteId)<=0||!/^\d{4}-\d{2}-\d{2}$/.test(date)||!Number.isInteger(quantity)||quantity<1)throw new Error('Invalid statistics request');
  const units:Record<string,string>={DAYS:'day',WEEKS:'week',MONTHS:'month',YEARS:'year'};
  if(!units[granularity])throw new Error('Invalid statistics granularity');
  return '/rest/v1.1/sites/'+siteId+'/stats/visits?unit='+units[granularity]+'&quantity='+quantity+'&date='+encodeURIComponent(date);
}

export function decodeStatsVisits(reply:HttpReply,quantity:number=15,granularity?:StatsGranularity):StatsVisits {
  if(reply.status<200||reply.status>=300)throw new Error('Could not load statistics (HTTP '+reply.status+').');
  const source=JSON.parse(reply.body) as VisitsResponse;
  if(!source||typeof source.date!=='string'||!source.date.trim()||!Array.isArray(source.fields)||!Array.isArray(source.data))throw new Error('Invalid statistics response');
  const fields=source.fields;
  function count(row:(string|number|null)[],name:string):number {
    const index=fields.indexOf(name),value=index<0?null:row[index];
    if(value===undefined||value===null)return 0;
    if((typeof value!=='number'&&typeof value!=='string')||!/^[-+]?\d+$/.test(String(value)))throw new Error('Invalid statistics count');
    const result=Number(value);
    if(!Number.isSafeInteger(result))throw new Error('Statistics count exceeds supported precision');
    return result;
  }
  const periods:StatsPeriod[]=[];
  const periodIndex=fields.indexOf('period');
  for(let index=0;index<source.data.length&&periods.length<quantity;index++){
    const row=source.data[index];
    if(!Array.isArray(row))continue;
    const period=periodIndex<0?null:row[periodIndex];
    if(typeof period!=='string'||!period.trim())continue;
    if(granularity&&!statsPeriodRange(granularity,period))throw new Error('Invalid statistics period');
    periods.push({period,views:count(row,'views'),visitors:count(row,'visitors'),likes:count(row,'likes'),
      reblogs:count(row,'reblogs'),comments:count(row,'comments'),posts:count(row,'posts')});
  }
  return {date:source.date,periods};
}

function copiedVisits(visits:StatsVisits):StatsVisits { return JSON.parse(JSON.stringify(visits)) as StatsVisits; }

// Callers provide a timezone-normalized date and an account-bound authenticated transport.
// The disk adapter must atomically replace its own cache file, as for local drafts.
export class StatsVisitsRepository {
  private state:CacheState={schema:1,entries:[]};
  private pending:Promise<void>=Promise.resolve();
  private generation:number=0;
  private context:StatsVisitsContext={account:'',siteId:''};
  constructor(private storage:StatsVisitsStorage,private transport:StatsVisitsTransport,private now:()=>number=()=>Date.now()){}
  async open():Promise<void> {
    const text=await this.storage.read();if(!text)return;
    const state=JSON.parse(text) as CacheState;
    if(state.schema!==1||!Array.isArray(state.entries)||state.entries.some((entry:CacheEntry)=>
      !entry||typeof entry.account!=='string'||!entry.account.trim()||typeof entry.siteId!=='string'||!/^\d+$/.test(entry.siteId)||
      !['DAYS','WEEKS','MONTHS','YEARS'].includes(entry.granularity)||typeof entry.date!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(entry.date)||
      !Number.isInteger(entry.quantity)||entry.quantity<1||!Number.isFinite(entry.fetchedAt)||!entry.visits||typeof entry.visits.date!=='string'||!entry.visits.date.trim()||
      !Array.isArray(entry.visits.periods)||entry.visits.periods.some((row:StatsPeriod)=>
        !row||typeof row.period!=='string'||!row.period.trim()||[row.views,row.visitors,row.likes,row.reblogs,row.comments,row.posts].some((value:number)=>!Number.isSafeInteger(value)))))throw new Error('Saved statistics could not be opened');
    // Old prototype caches used an ISO week-number shape. Ignore such entries
    // rather than exposing the wrong calendar range or blocking account login.
    state.entries=state.entries.filter((entry:CacheEntry)=>entry.visits.periods.every((row:StatsPeriod)=>!!statsPeriodRange(entry.granularity,row.period)));
    this.state=state;
  }
  select(context:StatsVisitsContext):void {
    this.generation++;
    this.context={account:context.account,siteId:context.siteId};
  }
  cached(granularity:StatsGranularity,date:string,quantity:number=15):StatsVisits|null {
    const context=this.context;
    if(!context.account)return null;
    if(this.transport.checkContext)this.transport.checkContext(context.account,context.siteId);
    statsVisitsPath(context.siteId,granularity,date,quantity);
    const cached=this.state.entries.find((entry:CacheEntry)=>entry.account===context.account&&entry.siteId===context.siteId&&entry.granularity===granularity&&entry.date===date&&entry.quantity>=quantity);
    if(!cached)return null;
    const result=copiedVisits(cached.visits);result.periods=result.periods.slice(0,quantity);return result;
  }
  private check(generation:number):void {
    if(generation!==this.generation)throw new Error('The statistics account or site changed');
  }
  async fetch(granularity:StatsGranularity,date:string,forced:boolean=false,quantity:number=15):Promise<StatsVisits> {
    const generation=this.generation,context=this.context;
    if(!context.account)throw new Error('Sign in to load statistics');
    if(this.transport.checkContext)this.transport.checkContext(context.account,context.siteId);
    const path=statsVisitsPath(context.siteId,granularity,date,quantity);
    const cached=this.state.entries.find((entry:CacheEntry)=>entry.account===context.account&&entry.siteId===context.siteId&&entry.granularity===granularity&&entry.date===date&&entry.quantity>=quantity);
    const now=this.now();
    if(!forced&&cached&&cached.fetchedAt>now-5*60*1000&&cached.fetchedAt<=now){
      const visits=copiedVisits(cached.visits);visits.periods=visits.periods.slice(0,quantity);return visits;
    }
    const visits=decodeStatsVisits(await this.transport.get(path,forced),quantity,granularity);
    this.check(generation);
    const change=this.pending.catch(()=>{}).then(async()=>{
      this.check(generation);
      const state=JSON.parse(JSON.stringify(this.state)) as CacheState;
      state.entries=state.entries.filter((entry:CacheEntry)=>!(entry.account===context.account&&entry.siteId===context.siteId&&entry.granularity===granularity&&entry.date===date&&entry.quantity===quantity));
      state.entries.push({account:context.account,siteId:context.siteId,granularity,date,quantity,fetchedAt:this.now(),visits:copiedVisits(visits)});
      await this.storage.write(JSON.stringify(state));
      this.state=state;
      this.check(generation);
      if(this.transport.checkContext)this.transport.checkContext(context.account,context.siteId);
    });
    this.pending=change;
    await change;
    return copiedVisits(visits);
  }
  flush():Promise<void> {return this.pending;}
}
