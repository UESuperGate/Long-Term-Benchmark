import { HttpReply } from './WordPress';
import { ReaderFeedAction, ReaderFeedRow, ReaderFeedSnapshot, ReaderFeedTarget, ReaderFeedUpdate,
  READER_FEED_DISPLAY_SIZE, mergeReaderFeed, readerFeedBefore, readerFeedPath, readerFeedRowKey } from './ReaderFeed';
import { decodeReaderFeed } from './ReaderFeedModel';

// Authentication belongs to the transport, including an explicit guest session.
// An account switch must invalidate both the network result and queued writes.
export interface ReaderFeedTransport {get(path:string):Promise<HttpReply>;checkContext(account:string):void;}
export interface ReaderFeedStorage {readFeed(account:string):Promise<string>;writeFeed(account:string,value:string):Promise<void>;}
interface ReaderFeedStream {key:string;snapshot:ReaderFeedSnapshot;}
interface ReaderFeedState {schema:number;streams:ReaderFeedStream[];}
function streamKey(target:ReaderFeedTarget):string {
  if(target.kind==='tag'){
    if(!target.tag)throw new Error('The Reader tag is missing');
    // ReaderTag identity uses slug/type, not the mutable endpoint.
    return 'tag|'+target.tag.type+'|'+target.tag.slug.toLowerCase();
  }
  if(!target.id||!/^\d+$/.test(target.id))throw new Error('Invalid Reader stream identifier');
  return target.kind+'|'+target.id;
}
function clone(snapshot:ReaderFeedSnapshot):ReaderFeedSnapshot {return JSON.parse(JSON.stringify(snapshot)) as ReaderFeedSnapshot;}
export const READER_BOOKMARK_TARGET:ReaderFeedTarget={kind:'tag',tag:{slug:'bookmarked-posts',type:5,endpoint:''}};
function globalRows(state:ReaderFeedState):ReaderFeedRow[]{
  const rows:ReaderFeedRow[]=[];
  for(const stream of state.streams)for(const row of stream.snapshot.rows){
    if(!rows.some((item:ReaderFeedRow)=>readerFeedRowKey(item)===readerFeedRowKey(row)))rows.push(row);
  }return rows;
}

export class ReaderFeedRepository {
  private generation:number=0;
  private states:Map<string,ReaderFeedState>=new Map();
  private writes:Promise<void>=Promise.resolve();
  constructor(private transport:ReaderFeedTransport,private storage?:ReaderFeedStorage){}
  cancel():void {this.generation++;}
  private check(account:string,generation:number):void {
    if(this.generation!==generation)throw new Error('The Reader stream changed');
    this.transport.checkContext(account);
  }
  private async state(account:string,generation:number):Promise<ReaderFeedState> {
    this.check(account,generation);
    let state=this.states.get(account);
    if(!state){
      await this.writes.catch(()=>{});this.check(account,generation);
      const raw=this.storage?await this.storage.readFeed(account):'';this.check(account,generation);
      if(raw){try{
        const parsed=JSON.parse(raw) as ReaderFeedState;
        if(parsed.schema===1&&Array.isArray(parsed.streams)&&parsed.streams.every((stream:ReaderFeedStream)=>
          typeof stream.key==='string'&&typeof stream.snapshot?.gapKey==='string'&&Array.isArray(stream.snapshot.rows)&&
          stream.snapshot.rows.every((row:ReaderFeedRow)=>typeof row.blogId==='string'&&typeof row.postId==='string'&&typeof row.rawResponse==='string'))){state=parsed;}
      }catch(error){}}
      if(!state)state={schema:1,streams:[]};this.states.set(account,state);
    }
    return state;
  }
  async cached(account:string,target:ReaderFeedTarget):Promise<ReaderFeedSnapshot> {
    const state=await this.state(account,this.generation),key=streamKey(target);
    const stream=state.streams.find((item:ReaderFeedStream)=>item.key===key);
    return stream?clone(stream.snapshot):{rows:[],gapKey:''};
  }
  async update(account:string,target:ReaderFeedTarget,action:ReaderFeedAction,resolvedEndpoint:string=''):Promise<ReaderFeedUpdate> {
    const generation=++this.generation,key=streamKey(target),state=await this.state(account,generation);
    const existing=state.streams.find((item:ReaderFeedStream)=>item.key===key);
    const snapshot=existing?clone(existing.snapshot):{rows:[],gapKey:''};
    if(target.tag?.type===5)throw new Error('Saved posts are local Reader records');
    const path=readerFeedPath(target,action,resolvedEndpoint,readerFeedBefore(snapshot,action,target.tag));
    const reply=await this.transport.get(path);this.check(account,generation);
    const server=decodeReaderFeed(reply);this.check(account,generation);let update:ReaderFeedUpdate|null=null;
    const write=this.writes.catch(()=>{}).then(async()=>{
      this.check(account,generation);
      // Local bookmark/engagement writes may have completed during the GET.
      // Rebase on the serialized current state, as the original SQLite response
      // handler does, instead of replaying an obsolete pre-request snapshot.
      const current=this.states.get(account)||state,global=globalRows(current);
      const selected=current.streams.find((item:ReaderFeedStream)=>item.key===key);
      for(const row of server)row.bookmarked=global.some((old:ReaderFeedRow)=>readerFeedRowKey(old)===readerFeedRowKey(row)&&old.bookmarked===true);
      update=mergeReaderFeed(selected?selected.snapshot:{rows:[],gapKey:''},server,global,action,target.tag);
      const next:ReaderFeedState=JSON.parse(JSON.stringify(current)) as ReaderFeedState;
      const index=next.streams.findIndex((item:ReaderFeedStream)=>item.key===key),stream:ReaderFeedStream={key,snapshot:clone(update.snapshot)};
      if(index<0)next.streams.push(stream);else next.streams[index]=stream;
      if(this.storage)await this.storage.writeFeed(account,JSON.stringify(next));
      this.check(account,generation);this.states.set(account,next);
    });
    this.writes=write;await write;
    if(!update)throw new Error('Reader update did not commit');
    const committed=update as ReaderFeedUpdate;return {result:committed.result,snapshot:clone(committed.snapshot)};
  }
  async setBookmark(account:string,row:ReaderFeedRow,bookmarked:boolean,date:string):Promise<void>{
    const generation=this.generation,state=await this.state(account,generation),key=streamKey(READER_BOOKMARK_TARGET);
    const write=this.writes.catch(()=>{}).then(async()=>{
      this.check(account,generation);const next:ReaderFeedState=JSON.parse(JSON.stringify(this.states.get(account)||state)) as ReaderFeedState;
      for(const stream of next.streams)for(const old of stream.snapshot.rows)if(readerFeedRowKey(old)===readerFeedRowKey(row))old.bookmarked=bookmarked;
      let stream=next.streams.find((item:ReaderFeedStream)=>item.key===key);
      if(!stream){stream={key,snapshot:{rows:[],gapKey:''}};next.streams.push(stream);}
      const index=stream.snapshot.rows.findIndex((old:ReaderFeedRow)=>readerFeedRowKey(old)===readerFeedRowKey(row));
      if(bookmarked){const saved:ReaderFeedRow={...row,bookmarked:true,dateTagged:date};if(index<0)stream.snapshot.rows.push(saved);else stream.snapshot.rows[index]=saved;}
      // Unsave retains a false-flag association for the actual Undo card. Only
      // an explicit saved-list refresh/purge removes it, like the source table.
      stream.snapshot.rows.sort((a:ReaderFeedRow,b:ReaderFeedRow)=>a.dateTagged===b.dateTagged?0:a.dateTagged<b.dateTagged?1:-1);
      if(this.storage)await this.storage.writeFeed(account,JSON.stringify(next));this.check(account,generation);this.states.set(account,next);
    });this.writes=write;await write;
  }
  async purgeUnsaved(account:string):Promise<void>{
    const generation=this.generation,state=await this.state(account,generation),key=streamKey(READER_BOOKMARK_TARGET);
    const write=this.writes.catch(()=>{}).then(async()=>{
      this.check(account,generation);const next:ReaderFeedState=JSON.parse(JSON.stringify(this.states.get(account)||state)) as ReaderFeedState;
      const stream=next.streams.find((item:ReaderFeedStream)=>item.key===key);if(stream)stream.snapshot.rows=stream.snapshot.rows.filter((row:ReaderFeedRow)=>row.bookmarked===true);
      if(this.storage)await this.storage.writeFeed(account,JSON.stringify(next));this.check(account,generation);this.states.set(account,next);
    });this.writes=write;await write;
  }
  async visible(account:string,target:ReaderFeedTarget):Promise<ReaderFeedSnapshot> {
    const snapshot=await this.cached(account,target);return {rows:snapshot.rows.slice(0,READER_FEED_DISPLAY_SIZE),gapKey:snapshot.gapKey};
  }
  // The shared native ReaderStore clear runs after draining this queue at logout.
  async drainAndForget():Promise<void> {this.cancel();await this.writes.catch(()=>{});this.states.clear();}
}
