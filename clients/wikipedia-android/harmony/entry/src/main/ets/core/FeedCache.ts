import { StateStorage, validLanguage } from './WikiModel';
import { FeedCard, feedDate } from './Feed';

interface CachedFeed { language:string; date:string; saved:number; cards:FeedCard[]; }
interface FeedStore { schema:number; entries:CachedFeed[]; }
export interface FeedResult { cards:FeedCard[]; cached:boolean; warning:string; }
export class FeedCache {
  private entries: CachedFeed[] = [];
  constructor(private storage:StateStorage, private now:()=>number = ()=>Date.now()) {}
  async open(): Promise<void> {
    const text = await this.storage.read(); if (!text) return;
    const value = JSON.parse(text) as FeedStore;
    if (value.schema !== 1 || !Array.isArray(value.entries) || value.entries.some((entry)=>!Array.isArray(entry.cards))) throw new Error('Explore cache needs recovery');
    this.entries = value.entries;
  }
  async load(language:string, date:string, fetch:()=>Promise<FeedCard[]>): Promise<FeedResult> {
    validLanguage(language); feedDate(date);
    let cards:FeedCard[];
    try { cards = await fetch(); }
    catch (error) {
      const cached = this.entries.find((entry)=>entry.language===language && entry.date===date);
      if (!cached) throw error as Error;
      return { cards:JSON.parse(JSON.stringify(cached.cards)) as FeedCard[], cached:true, warning:(error as Error).message };
    }
    const entry:CachedFeed = { language,date,saved:this.now(),cards:JSON.parse(JSON.stringify(cards)) as FeedCard[] };
    const entries = this.entries.filter((old)=>old.language!==language || old.date!==date).concat([entry]).sort((a,b)=>b.saved-a.saved).slice(0,14);
    const store:FeedStore = { schema:1,entries };
    try { await this.storage.write(JSON.stringify(store)); this.entries=entries; }
    catch (error) { return { cards,cached:false,warning:'Explore loaded, but could not be saved: '+(error as Error).message }; }
    return { cards,cached:false,warning:'' };
  }
}
