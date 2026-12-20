import { ReaderPostAddress,decodeReaderPost } from '../core/ReaderPost';
import { ReaderFeedPost } from '../core/ReaderFeedModel';
import { readerFeedCacheAddress } from '../core/ReaderFeedOpen';
import { ReaderPreloadQueue } from '../core/ReaderPreload';
import { ReaderCommentsRepository } from '../core/ReaderComments';
import common from '@ohos.app.ability.common';
import { NativeReaderStore } from './ReaderStore';
import { CloudAuthentication, CloudAuthConfiguration } from '../core/CloudAuthentication';
import { SecureCredentials } from './SecureCredentials';
import { WordPressHttp } from './WordPressHttp';
import { CloudRest } from '../core/CloudRest';
import { StatsVisitsRepository } from '../core/StatsVisits';
import { NativeDrafts } from './NativeDrafts';
import { StatsInsightsRepository } from '../core/StatsInsights';
import { StatsLatestPostRepository } from '../core/StatsLatestPost';
import { ReaderPostRepository } from '../core/ReaderPost';
import { ReaderActions } from '../core/ReaderActions';
import { ReaderFeedRepository } from '../core/ReaderFeedRepository';
import { NativeReaderFeedHttp } from './ReaderFeedHttp';
import { ReaderMenuRepository } from '../core/ReaderMenu';
import { CloudIdentity } from '../core/CloudIdentity';
import { TEST_READER_DOM_TRACE } from '../core/ProductProfile';

// Independent AES-GCM file, authenticated-data namespace and Asset key from
// the existing self-hosted credentials. Configuration is supplied by app assembly.
export function createCloudAccount(filesDir:string,configuration:CloudAuthConfiguration):CloudAuthentication {
  const storage=new SecureCredentials('cloud-account');
  storage.configure(filesDir);
  return new CloudAuthentication(new WordPressHttp(),storage,configuration);
}

export class NativeCloudAccount {
  authentication:CloudAuthentication;
  api:CloudRest;
  statistics:StatsVisitsRepository;
  insights:StatsInsightsRepository;
  latestPost:StatsLatestPostRepository;
  reader:ReaderPostRepository;
  readerActions:ReaderActions;
  readerComments:ReaderCommentsRepository;
  readerFeed:ReaderFeedRepository;
  readerFeedHttp:NativeReaderFeedHttp;
  readerMenu:ReaderMenuRepository;
  readerPreloads:ReaderPreloadQueue=new ReaderPreloadQueue();
  private accountDisplayName:string='';private accountDisplayVersion:number=-1;
  private readerStorage:NativeReaderStore;
  private filesDir:string='';
  async persistedReaderFeed(account:string):Promise<string>{
    this.readerFeedHttp.checkContext(account);const raw=await this.readerStorage.readFeed(account);this.readerFeedHttp.checkContext(account);return raw;
  }
  queueReaderPreload(account:string,post:ReaderFeedPost,bookmarked:boolean,savedList:boolean,online:boolean):boolean {
    if(!bookmarked||savedList||!online)return false;
    this.readerFeedHttp.checkContext(account);
    // Source reads the existing complete post table entry. Do not invent a
    // post API request or resolve a Discover wrapper to another article here.
    const document=decodeReaderPost(readerFeedCacheAddress(post),{status:200,body:post.rawResponse});
    return this.readerPreloads.enqueue(account,document,savedList,online);
  }
  bindIdentity(identity:CloudIdentity):void {
    this.api.bindAccountIdentity(identity.id);this.accountDisplayName=identity.displayName;this.accountDisplayVersion=this.authentication.sessionVersion();
  }
  readerDisplayName():string {return this.accountDisplayVersion===this.authentication.sessionVersion()?this.accountDisplayName:this.authentication.snapshot().username;}
  constructor(context:common.UIAbilityContext,configuration:CloudAuthConfiguration,apiOrigin:string='https://public-api.wordpress.com') {
    const filesDir=context.filesDir;
    this.filesDir=filesDir;
    this.authentication=createCloudAccount(filesDir,configuration);
    this.api=new CloudRest(this.authentication,new WordPressHttp(),apiOrigin);
    this.statistics=new StatsVisitsRepository(new NativeDrafts(filesDir+'/cloud-statistics.json'),this.api);
    this.insights=new StatsInsightsRepository(new NativeDrafts(filesDir+'/cloud-insights.json'),this.api);
    this.latestPost=new StatsLatestPostRepository(new NativeDrafts(filesDir+'/cloud-latest-post.json'),this.api);
    const readerStorage=new NativeReaderStore(context);
    this.readerStorage=readerStorage;
    this.readerFeedHttp=new NativeReaderFeedHttp(this.authentication,this.api,apiOrigin);
    this.readerFeed=new ReaderFeedRepository(this.readerFeedHttp,readerStorage);
    this.readerMenu=new ReaderMenuRepository(this.readerFeedHttp,readerStorage);
    this.reader=new ReaderPostRepository(this.readerFeedHttp,readerStorage);
    this.readerComments=new ReaderCommentsRepository(this.readerFeedHttp,readerStorage,(account:string,address:ReaderPostAddress)=>this.reader.incrementComments(account,address));
    this.readerActions=new ReaderActions(this.api);
  }
  async initialize():Promise<void> {await Promise.all([this.authentication.restore(),this.statistics.open(),this.insights.open(),this.latestPost.open()]);}
  selectStatisticsSite(siteId:string):void {
    const account=this.authentication.snapshot();
    if(account.phase!=='authenticated')throw new Error('Sign in to load statistics');
    this.reader.cancel();
    this.readerComments.cancel();
    this.readerActions.cancel();
    this.statistics.select({account:this.api.accountKey(),siteId});
    this.insights.select({account:this.api.accountKey(),siteId});
    this.latestPost.select({account:this.api.accountKey(),siteId});
  }
  async logout():Promise<void> {
    this.readerPreloads.clear();
    await this.readerMenu.drain();
    await this.readerFeed.drainAndForget();
    this.reader.cancel();
    this.readerComments.cancel();
    this.readerActions.cancel();
    this.statistics.select({account:'',siteId:''});
    this.insights.select({account:'',siteId:''});
    this.latestPost.select({account:'',siteId:''});
    try{
      await this.reader.clearCache();
      if(TEST_READER_DOM_TRACE){try{
        const readerRows=await this.readerStorage.rowCount();
        await new NativeDrafts(this.filesDir+'/reader-cache-cleanup.json').write(JSON.stringify({readerRows}));
      }catch(error){}}
    }finally{await this.authentication.logout();}
  }
}
