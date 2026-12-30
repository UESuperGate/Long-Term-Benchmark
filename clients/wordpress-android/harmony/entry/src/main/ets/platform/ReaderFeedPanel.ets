import { Runtime } from '../app/Runtime';
import { NativeCloudAccount } from './CloudAccount';
import { CLOUD_API_ORIGIN, READER_SOURCE_VERSION, TEST_READER_DOM_TRACE } from '../core/ProductProfile';
import { ReaderFeedAction, ReaderFeedTag, ReaderFeedTarget, ReaderFeedSnapshot, ReaderFeedLoadState, readerRelativeEndpoint, readerSavedTimestamp } from '../core/ReaderFeed';
import { ReaderFeedPost } from '../core/ReaderFeedModel';
import { ReaderPostAddress } from '../core/ReaderPost';
import { ReaderPostPanel } from './ReaderPostPanel';
import { ReaderMenuItem, ReaderMenuLabels } from '../core/ReaderMenu';
import { wordPressReaderSanitizeSlug } from '../core/vendor/WordPressReaderSlug';
import common from '@ohos.app.ability.common';
import { decodeCloudIdentity } from '../core/CloudIdentity';
import { readerFeedDestination } from '../core/ReaderFeedOpen';
import { ReaderUrlPanel } from './ReaderUrlPanel';
import { NativeReaderFeedRow, ReaderFeedCard } from './ReaderFeedCard';
import { NativeDrafts } from './NativeDrafts';
import { readerNetworkAvailable } from './ReaderResources';
interface ReaderFeedSqlStream {key:string;snapshot:ReaderFeedSnapshot;}
interface ReaderFeedSqlState {streams:ReaderFeedSqlStream[];}
interface ReaderFeedSqlRow {stream:string;siteId:string;postId:string;bookmarked:boolean;dateTagged:string;}

@Component
export struct ReaderFeedPanel {
  onBackReady:(handler:()=>boolean)=>void=()=>{};
  onSignIn:()=>void=()=>{};
  @State private rows:NativeReaderFeedRow[]=[];
  @State private address:ReaderPostAddress|null=null;
  @State private title:string='Followed sites';
  @State private author:string='';
  @State private busy:boolean=false;
  @State private error:string='';
  @State private gapKey:string='';
  @State private loaded:boolean=false;
  @State private menuItems:ReaderMenuItem[]=[];
  @State private menuError:string='';
  @State private selectedIndex:number=0;
  @State private webAddress:string='';
  private webBack:(()=>boolean)|null=null;
  private active:boolean=false;
  private operation:number=0;
  private account:string='';
  // ReaderUtils.getDefaultTagFromDbOrCreateInMemory supplies this legitimate
  // default when no menu has been cached. Unknown DEFAULT tags get no fallback.
  @State private tag:ReaderFeedTag={slug:'following',type:0,endpoint:CLOUD_API_ORIGIN+'/rest/v1.3/read/following'};
  private target:ReaderFeedTarget={kind:'tag',tag:this.tag};
  private rowModels:Map<string,NativeReaderFeedRow>=new Map();
  private loadState:ReaderFeedLoadState=new ReaderFeedLoadState(READER_SOURCE_VERSION);
  private model():NativeCloudAccount {if(!Runtime.cloud)throw new Error('Reader is unavailable');return Runtime.cloud;}
  aboutToAppear():void {
    this.active=true;this.onBackReady(()=>this.back());this.initialize();
  }
  aboutToDisappear():void {this.active=false;this.operation++;this.model().readerFeed.cancel();this.onBackReady(()=>false);}
  private current(id:number):boolean {return this.active&&id===this.operation;}
  private show(snapshot:ReaderFeedSnapshot):void {
    const next:NativeReaderFeedRow[]=[],models:Map<string,NativeReaderFeedRow>=new Map();
    for(const source of snapshot.rows.slice(0,200)){
      const post=source as ReaderFeedPost,key=post.blogId+'|'+post.postId;
      let row=this.rowModels.get(key);
      if(row)row.post=post;else row=new NativeReaderFeedRow(post);
      next.push(row);models.set(key,row);
    }
    // Keep shared identities across a topic change even if the interim empty
    // array is coalesced into the same frame. Retain only the current200 rows.
    this.rowModels=models;this.rows=next;this.gapKey=snapshot.gapKey;
  }
  private async traceSql(action:string):Promise<void>{
    if(!TEST_READER_DOM_TRACE)return;
    const raw=await this.model().persistedReaderFeed(this.account),state=JSON.parse(raw) as ReaderFeedSqlState;
    const rows:ReaderFeedSqlRow[]=[];
    for(const stream of state.streams)for(const post of stream.snapshot.rows)rows.push({stream:stream.key,siteId:post.blogId,postId:post.postId,bookmarked:post.bookmarked===true,dateTagged:post.dateTagged});
    const context=getContext(this) as common.UIAbilityContext;
    await new NativeDrafts(context.filesDir+'/reader-feed-sql.json').write(JSON.stringify({action,session:this.account.startsWith('guest:')?'guest':'authenticated',rows}));
  }
  private async initialize():Promise<void>{
    const id=++this.operation;this.busy=true;
    try{
      await Runtime.cloudReady;if(!this.current(id))return;
      if(this.model().authentication.snapshot().phase==='authenticated'){
        const identity=decodeCloudIdentity(await this.model().api.get('/rest/v1.1/me'));
        if(!this.current(id))return;this.model().bindIdentity(identity);
      }
      this.account=this.model().readerFeedHttp.accountKey();
      const context=getContext(this) as common.UIAbilityContext;
      const labels:ReaderMenuLabels={following:context.resourceManager.getStringSync($r('app.string.reader_following_display_name').id),
        discover:context.resourceManager.getStringSync($r('app.string.reader_discover_display_name').id),
        liked:context.resourceManager.getStringSync($r('app.string.reader_my_likes_display_name').id),
        bookmarked:context.resourceManager.getStringSync($r('app.string.reader_save_for_later_display_name').id),
        bookmarkedTitle:context.resourceManager.getStringSync($r('app.string.reader_save_for_later_title').id)};
      this.title=labels.following;
      const localTopics=await this.model().readerMenu.cached(this.account);
      if(!this.current(id))return;
      this.menuItems=localTopics.filter((item:ReaderMenuItem)=>item.type!==7);
      try{
        const items=await this.model().readerMenu.update(this.account,this.model().authentication.snapshot().phase==='authenticated',
          context.resourceManager.getConfigurationSync().locale,labels,wordPressReaderSanitizeSlug);
        if(!this.current(id))return;this.menuItems=items.filter((item:ReaderMenuItem)=>item.type!==7);this.menuError='';
      }catch(error){if(this.current(id))this.menuError=(error as Error).message;}
      if(!this.current(id))return;
      const following=this.menuItems.findIndex((item:ReaderMenuItem)=>item.type===0&&item.endpoint.endsWith('/read/following'));
      if(following>=0){this.selectedIndex=following;this.tag=this.menuItems[following];this.target={kind:'tag',tag:this.tag};this.title=this.menuItems[following].displayName||this.menuItems[following].title;}
      const cached=await this.model().readerFeed.cached(this.account,this.target);if(!this.current(id))return;this.show(cached);
    }catch(error){if(this.current(id))this.error=(error as Error).message;}
    finally{if(this.current(id))this.busy=false;}
    if(this.current(id))await this.load('newer');
  }
  private async load(action:ReaderFeedAction):Promise<void>{
    if(this.busy||!this.active)return;const id=++this.operation;this.busy=true;this.error='';this.loadState.start();
    try{
      if(this.tag.type===5){
        if(action==='refresh')await this.model().readerFeed.purgeUnsaved(this.account);
        const cached=await this.model().readerFeed.cached(this.account,this.target);
        if(this.current(id)){this.show(cached);this.loaded=true;}return;
      }
      const update=await this.model().readerFeed.update(this.account,this.target,action,readerRelativeEndpoint(this.tag.endpoint));
      if(this.current(id)){this.show(update.snapshot);this.loaded=true;}
    }catch(error){if(this.current(id))this.error=(error as Error).message;}
    finally{if(this.current(id)){this.loadState.finish();this.busy=false;}}
  }
  private async selectTopic(index:number):Promise<void>{
    if(this.busy||index<0||index>=this.menuItems.length)return;
    this.model().readerFeed.cancel();const id=++this.operation;this.busy=true;this.selectedIndex=index;this.tag=this.menuItems[index];this.target={kind:'tag',tag:this.tag};
    this.title=this.menuItems[index].displayName||this.menuItems[index].title;this.loaded=false;this.rows=[];this.gapKey='';
    try{const cached=await this.model().readerFeed.cached(this.account,this.target);if(this.current(id))this.show(cached);}
    catch(error){if(this.current(id))this.error=(error as Error).message;}
    finally{if(this.current(id))this.busy=false;}
    if(this.current(id))await this.load('newer');
  }
  private async bookmark(post:ReaderFeedPost,bookmarked:boolean):Promise<void>{
    if(this.busy)return;const id=++this.operation;this.busy=true;this.error='';
    try{await this.model().readerFeed.setBookmark(this.account,post,bookmarked,readerSavedTimestamp(Date.now()));
      const cached=await this.model().readerFeed.cached(this.account,this.target);if(this.current(id))this.show(cached);
      // Online local saves outside Saved attach a real background Web view,
      // matching ReaderPostWebViewCachingFragment. A cache-preload failure
      // must not roll back the already committed bookmark or hide its UI.
      try{this.model().queueReaderPreload(this.account,post,bookmarked,this.tag.type===5,readerNetworkAvailable());}catch(error){}
      // Controlled read-only evidence queries the actual native store again,
      // independently of the repository's in-memory snapshot. Trace failure
      // must never turn a committed product action into an application error.
      if(TEST_READER_DOM_TRACE){try{await this.traceSql(bookmarked?'save':'unsave');}catch(error){}}
    }catch(error){if(this.current(id))this.error=(error as Error).message;}
    finally{if(this.current(id))this.busy=false;}
  }
  private async open(post:ReaderFeedPost):Promise<void>{
    if(this.busy)return;const id=++this.operation;this.busy=true;this.error='';
    try{
      const destination=readerFeedDestination(post);
      if(destination.kind==='url'){if(this.current(id))this.webAddress=destination.url||'';return;}
      const address=destination.address;if(!address)throw new Error('The Reader post address is missing');
      if(destination.seed)await this.model().reader.seed(this.account,address,post.rawResponse);
      if(this.current(id)){this.author=this.model().readerDisplayName();this.address=address;}
    }
    catch(error){if(this.current(id))this.error=(error as Error).message;}
    finally{if(this.current(id))this.busy=false;}
  }
  private back():boolean {
    if(this.webAddress){if(this.webBack&&this.webBack())return true;this.webAddress='';return true;}
    if(this.address){this.model().reader.cancel();this.model().readerActions.cancel();this.model().readerComments.cancel();this.address=null;return true;}
    return false;
  }
  build(){
    Column(){
    if(this.webAddress){ReaderUrlPanel({address:this.webAddress,onClose:()=>{this.webAddress='';},onBackReady:(handler:()=>boolean):void=>{this.webBack=handler;}}).layoutWeight(1)}
    else{
    Scroll(){Column({space:12}){
      if(this.address){ReaderPostPanel({address:this.address,authorName:this.author,backLabel:'Back to Reader',onBack:()=>{this.back();},onSessionExpired:()=>this.onSignIn()})}
      else{
        Text('Reader').id('reader-title').fontSize(24)
        Text(this.title).id('reader-stream-title').fontSize(18)
        if(this.menuItems.length){Select(this.menuItems.map((item:ReaderMenuItem):SelectOption=>({value:item.displayName||item.title})))
          .id('reader-topics').selected(this.selectedIndex).value(this.title).enabled(!this.busy).onSelect((index:number)=>this.selectTopic(index))}
        if(this.menuError){Text(this.menuError).id('reader-menu-error');Button('Try topics again').id('reader-menu-retry').enabled(!this.busy).onClick(()=>this.initialize())}
        if(this.busy){Text('Loading…').id('reader-loading')}
        if(this.error){Text(this.error).id('reader-error');Button('Try again').id('reader-retry').enabled(!this.busy).onClick(()=>this.load('newer'))}
        Button('Refresh').id('reader-refresh').enabled(!this.busy).onClick(()=>this.load(this.tag.type===5?'refresh':'newer'))
        if(this.loaded&&!this.rows.length&&!this.error){Text('No posts yet').id('reader-empty')}
        ForEach(this.rows,(row:NativeReaderFeedRow,index:number)=>{
          ReaderFeedCard({row:this.rows[index],busy:this.busy,savedList:this.tag.type===5,gapKey:this.gapKey,
            onOpen:(post:ReaderFeedPost):void=>{this.open(post);},
            onBookmark:(post:ReaderFeedPost,bookmarked:boolean):void=>{this.bookmark(post,bookmarked);},
            onGap:()=>{this.load('gap');}})
        },(row:NativeReaderFeedRow)=>row.key)
        if(this.rows.length&&this.rows.length<200&&this.tag.type!==5){Button('Older posts').id('reader-older').enabled(!this.busy).onClick(()=>this.load('older'))}
      }
    }.width('100%').padding(12)}.width('100%').layoutWeight(1)
    }
    }.width('100%').height('100%')
  }
}
