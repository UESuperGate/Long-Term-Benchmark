import common from '@ohos.app.ability.common';
import { Credentials, HttpReply, Site, WordPress } from '../core/WordPress';
import { WordPressHttp } from '../platform/WordPressHttp';
import { SecureCredentials } from '../platform/SecureCredentials';
import { discoverSite } from '../core/Discovery';
import { Drafts, LocalDraft } from '../core/Drafts';
import { Post, draftKey } from '../core/Content';
import { NativeDrafts } from '../platform/NativeDrafts';
import { UploadFile, UploadQueue } from '../core/UploadQueue';
import { pickMediaFiles, pickPhotosAndVideos } from '../platform/MediaPicker';
import { RestSession, RestRequestOptions, applicationPasswordSession, authenticatedSiteRest, requestRestNonce, siteRoot } from '../core/SiteRest';
import fs from '@ohos.file.fs';
import { TEST_APPLICATION_PASSWORD_INPUT, CLOUD_CLIENT_ID, CLOUD_CLIENT_SECRET, CLOUD_AUTH_PROTOCOL, CLOUD_LOGIN_ENDPOINT,
  CLOUD_TOKEN_ENDPOINT, CLOUD_API_ORIGIN } from '../core/ProductProfile';
import { NativeCloudAccount } from '../platform/CloudAccount';

export class Runtime {
  static ready:Promise<void>=Promise.resolve();
  static api:WordPress|null=null;
  static sites:Site[]=[];
  static selected:Site|null=null;
  static cloud:NativeCloudAccount|null=null;
  static cloudReady:Promise<void>=Promise.resolve();
  private static secure:SecureCredentials=new SecureCredentials();
  private static credentials:Credentials|null=null;
  private static rest:RestSession|null=null;
  private static restPending:Promise<RestSession>|null=null;
  private static restGeneration:number=0;
  private static filesDir:string='';
  private static drafts:Drafts;
  private static uploads:UploadQueue;
  private static editing:LocalDraft|null=null;
  private static draftTimer:number=-1;
  private static uploadBusy:boolean=false;
  private static uploadGeneration:number=0;
  private static signingOut:boolean=false;
  static draftError:string='';
  static draftStatus:string='';
  static draftChanged:()=>void=()=>{};
  static uploadStatus:string='';
  static uploadMediaId:string='';
  static uploadRetryAvailable:boolean=false;
  static uploadChanged:()=>void=()=>{};
  static uploadFailed(error:Error):void {
    Runtime.uploadStatus='Upload failed: '+error.message;
    Runtime.uploadChanged();
  }
  static flushEditor:(()=>Promise<void>)|null=null;
  static async background():Promise<void> {
    try{if(Runtime.flushEditor)await Runtime.flushEditor();}
    finally{
      await Runtime.flushDraft();
      await Runtime.processUploadQueue();
    }
  }
  static draftFailed(error:Error):void {Runtime.draftError=error.message;Runtime.draftStatus='Local draft not saved: '+error.message;Runtime.draftChanged();}
  static initialize(context:common.UIAbilityContext):void {
    Runtime.filesDir=context.filesDir;
    Runtime.secure.configure(context.filesDir);
    Runtime.cloud=new NativeCloudAccount(context,{clientId:CLOUD_CLIENT_ID,clientSecret:CLOUD_CLIENT_SECRET,protocol:CLOUD_AUTH_PROTOCOL,
      loginEndpoint:CLOUD_LOGIN_ENDPOINT,tokenEndpoint:CLOUD_TOKEN_ENDPOINT},CLOUD_API_ORIGIN);
    Runtime.cloudReady=Runtime.cloud.initialize();
    Runtime.cloudReady.catch(()=>{});
    Runtime.drafts=new Drafts(new NativeDrafts(context.filesDir+'/drafts.json'));
    Runtime.uploads=new UploadQueue(new NativeDrafts(context.filesDir+'/upload-queue.json'));
    Runtime.ready=Promise.all([Runtime.restore(),Runtime.drafts.open(),Runtime.uploads.open()]).then(()=>{Runtime.refreshUploadStatus();});
  }
  private static async restore():Promise<void> {
    const saved=await Runtime.secure.read();if(!saved)return;
    const credentials=JSON.parse(saved) as Credentials|null;
    if(credentials){Runtime.credentials=credentials;Runtime.api=new WordPress(new WordPressHttp(),credentials);Runtime.rest=null;Runtime.restPending=null;}
  }
  static async login(credentials:Credentials):Promise<void> {
    const discovered=await discoverSite(new WordPressHttp(),credentials.endpoint);credentials={endpoint:discovered.endpoint,username:credentials.username,password:credentials.password};
    const api=new WordPress(new WordPressHttp(),credentials),sites=await api.sites();
    if(!sites.length)throw new Error('No sites are available for this account');
    await Runtime.secure.write(JSON.stringify(credentials));
    Runtime.credentials=credentials;Runtime.api=api;Runtime.sites=sites;Runtime.rest=null;Runtime.restPending=null;Runtime.select(sites[0]);
  }
  static select(site:Site):void {
    if(!Runtime.credentials)throw new Error('Sign in to continue');
    // Each authenticated site supplies its own XML-RPC endpoint, as in FluxC.
    Runtime.selected=site;Runtime.api=new WordPress(new WordPressHttp(),{endpoint:site.endpoint,username:Runtime.credentials.username,password:Runtime.credentials.password});
    Runtime.uploadGeneration++;
    Runtime.invalidateRestSession();
    Runtime.refreshUploadStatus();
  }
  static async refreshSites():Promise<void> {
    if(!Runtime.api)return;Runtime.sites=await Runtime.api.sites();
    if(Runtime.sites.length)Runtime.select(Runtime.sites[0]);
  }
  static async logout():Promise<void> {
    Runtime.uploadGeneration++;
    Runtime.signingOut=true;
    try{
      await Runtime.flushDraft();
      if(Runtime.credentials){
        await Runtime.drafts.clear(Runtime.credentials.username);
        if(Runtime.uploads)await Runtime.uploads.clear(Runtime.credentials.username);
      }
      Runtime.editing=null;Runtime.uploadStatus='';Runtime.uploadMediaId='';
      await Runtime.secure.write('null');Runtime.credentials=null;Runtime.api=null;Runtime.sites=[];Runtime.selected=null;Runtime.invalidateRestSession();
    }finally{Runtime.signingOut=false;}
  }
  static refreshUploadStatus():void {
    Runtime.uploadRetryAvailable=false;
    if(!Runtime.credentials||!Runtime.selected||!Runtime.uploads){Runtime.uploadStatus='';Runtime.uploadMediaId='';Runtime.uploadChanged();return;}
    const owner=Runtime.credentials.username;
    const site=Runtime.draftSite();
    const items=Runtime.uploads.list(owner,site);
    const latest=items.length?items[items.length-1]:null;
    if(!latest){Runtime.uploadStatus='';Runtime.uploadMediaId='';Runtime.uploadChanged();return;}
    const failed=items.find(item=>item.status==='failed');
    Runtime.uploadRetryAvailable=Runtime.uploads.canRetry(owner,site);
    if(items.some(item=>item.status==='uploading'))Runtime.uploadStatus='Uploading in background…';
    else if(items.some(item=>item.status==='queued'))Runtime.uploadStatus='Upload queued';
    else if(failed)Runtime.uploadStatus=failed.error?'Upload failed: '+failed.error:'Upload failed';
    else Runtime.uploadStatus='Background upload complete';
    Runtime.uploadMediaId=latest.mediaId||'';
    Runtime.uploadChanged();
  }
  static async retryFailedUploads():Promise<void> {
    if(Runtime.signingOut||!Runtime.credentials||!Runtime.selected||Runtime.uploadBusy)return;
    await Runtime.uploads.retryFailed(Runtime.credentials.username,Runtime.draftSite());
    await Runtime.processUploadQueue();
  }
  static async queueSelectedMedia(context:common.UIAbilityContext):Promise<void> {
    await Runtime.queueMediaFromPicker(()=>pickMediaFiles(context));
  }
  static async uploadSelectedMedia(context:common.UIAbilityContext, photosAndVideos:boolean):Promise<boolean> {
    const queued=await Runtime.queueMediaFromPicker(
      photosAndVideos?()=>pickPhotosAndVideos():()=>pickMediaFiles(context));
    if(queued)await Runtime.processUploadQueue();
    return queued;
  }
  static mediaSelectionVersion():number {
    if(Runtime.signingOut||!Runtime.credentials||!Runtime.selected||!Runtime.api)throw new Error('Sign in to continue');
    return Runtime.uploadGeneration;
  }
  static async queuePickedMedia(files:UploadFile[],generation:number):Promise<boolean> {
    if(!files.length)return false;
    if(generation!==Runtime.mediaSelectionVersion())throw new Error('The selected WordPress site changed');
    const owner=Runtime.credentials!.username;
    const site=Runtime.draftSite();
    await Runtime.uploads.enqueueBatch(owner,site,files);
    Runtime.refreshUploadStatus();
    return true;
  }
  private static async queueMediaFromPicker(pick:()=>Promise<UploadFile[]>):Promise<boolean> {
    const generation=Runtime.mediaSelectionVersion();
    return Runtime.queuePickedMedia(await pick(),generation);
  }
  static async processUploadQueue():Promise<void> {
    if(Runtime.uploadBusy||Runtime.signingOut||!Runtime.credentials||!Runtime.selected||!Runtime.api||!Runtime.uploads)return;
    const generation=Runtime.uploadGeneration;
    const api=Runtime.api;
    const siteId=Runtime.selected.id;
    const queue=Runtime.uploads;
    const owner=Runtime.credentials.username,site=Runtime.draftSite();
    Runtime.uploadBusy=true;
    try{
      while(generation===Runtime.uploadGeneration){
        const item=queue.nextPending(owner,site);
        if(!item)break;
        await queue.mark(item.id,'uploading','','',true);Runtime.refreshUploadStatus();
        if(generation!==Runtime.uploadGeneration){await queue.mark(item.id,'queued','','',true);break;}
        try{
          const uploaded=await api.upload(siteId,item.name,item.mime,item.base64);
          const mediaId=String(uploaded['id']||uploaded['attachment_id']||'');
          if(!mediaId||!/^\d+$/.test(mediaId))throw new Error('The site did not return a media id');
          await queue.mark(item.id,'complete',mediaId,'',true);
        }catch(error){
          await queue.mark(item.id,'failed','',(error as Error).message,true);
        }
      }
    }finally{Runtime.uploadBusy=false;await Runtime.uploads.flush();Runtime.refreshUploadStatus();}
  }
  private static readPasswordFile(path:string):string {
    try{
      const file=fs.openSync(path,fs.OpenMode.READ_ONLY);
      try{
        const size=fs.statSync(file.fd).size;if(size<=0||size>256)return '';
        const buffer=new ArrayBuffer(size);fs.readSync(file.fd,buffer);
        const bytes=new Uint8Array(buffer);let text='';
        for(let index=0;index<bytes.length;index++)text+=String.fromCharCode(bytes[index]);
        return text.trim();
      }finally{fs.closeSync(file);}
    }catch(error){return '';}
  }
  private static async applicationPassword():Promise<string> {
    if(!TEST_APPLICATION_PASSWORD_INPUT)return '';
    // Prefer the app private file; /data/local/tmp and a host-staged uploads file cover shell sandbox limits.
    const local=Runtime.filesDir?Runtime.readPasswordFile(Runtime.filesDir+'/wordpress-application-password.txt'):'';
    if(local)return local;
    const tmp=Runtime.readPasswordFile('/data/local/tmp/wordpress-application-password.txt');
    if(tmp)return tmp;
    if(!Runtime.selected)return '';
    try{
      const reply=await new WordPressHttp().get(siteRoot(Runtime.selected.url)+'/wp-content/uploads/ltb-application-password.txt');
      const text=(reply.body||'').trim();
      if(reply.status===200&&text.length>0&&text.length<=256&&text.indexOf('<')<0)return text;
    }catch(error){}
    return '';
  }
  private static invalidateRestSession():void {
    Runtime.restGeneration++;
    Runtime.rest=null;
    Runtime.restPending=null;
  }
  private static checkRestGeneration(generation:number):void {
    if (generation !== Runtime.restGeneration) throw new Error('The selected site or account changed');
  }
  static async restSession():Promise<RestSession> {
    const credentials=Runtime.credentials;
    if(!credentials||!Runtime.selected)throw new Error('Sign in to continue');
    const site=siteRoot(Runtime.selected.url),username=credentials.username;
    const generation=Runtime.restGeneration;
    if(Runtime.rest&&Runtime.rest.site===site&&Runtime.rest.username===username)return Runtime.rest;
    if(Runtime.restPending)return Runtime.restPending;
    Runtime.restPending=(async()=>{
      // Prefer Application Passwords when provisioned; Ohos POST→302 cookie nonce is unreliable.
      const application=await Runtime.applicationPassword();
      Runtime.checkRestGeneration(generation);
      if(application)return applicationPasswordSession(site,username,application);
      return await requestRestNonce(new WordPressHttp(),site,username,credentials.password);
    })().then(session=>{
      Runtime.checkRestGeneration(generation);
      Runtime.rest=session;
      Runtime.restPending=null;
      return session;
    }).catch((error:Error)=>{
      if (generation === Runtime.restGeneration) Runtime.restPending=null;
      throw error;
    });
    return Runtime.restPending;
  }
  static async siteRest(path:string,options:RestRequestOptions={}):Promise<HttpReply> {
    const generation=Runtime.restGeneration;
    const session=await Runtime.restSession();
    Runtime.checkRestGeneration(generation);
    const reply=await authenticatedSiteRest(new WordPressHttp(),session,path,options);
    Runtime.checkRestGeneration(generation);
    if(reply.status===401||reply.status===403){
      if (Runtime.rest === session) Runtime.rest=null;
      const retry=await Runtime.restSession();
      Runtime.checkRestGeneration(generation);
      const refreshed=await authenticatedSiteRest(new WordPressHttp(),retry,path,options);
      Runtime.checkRestGeneration(generation);
      return refreshed;
    }
    return reply;
  }
  private static draftSite():string {if(!Runtime.selected)throw new Error('Select a site');return Runtime.selected.endpoint+'#'+Runtime.selected.id;}
  static localDraft(post:Post):LocalDraft|null {return Runtime.drafts.get(Runtime.credentials!.username,Runtime.draftSite(),draftKey(post),post.type);}
  static localPageCopies():Post[] {return Runtime.drafts.localCopies(Runtime.credentials!.username,Runtime.draftSite(),'page');}
  static captureDraft(post:Post):void {
    Runtime.editing={owner:Runtime.credentials!.username,site:Runtime.draftSite(),post:JSON.parse(JSON.stringify(post)) as Post,saved:Date.now()};Runtime.draftStatus='Saving on this device…';Runtime.draftChanged();
    if(Runtime.draftTimer>=0)clearTimeout(Runtime.draftTimer);
    Runtime.draftTimer=setTimeout(()=>{Runtime.draftTimer=-1;Runtime.flushDraft().catch((error:Error)=>Runtime.draftFailed(error));},300);
  }
  static async flushDraft():Promise<void> {
    if(Runtime.draftTimer>=0){clearTimeout(Runtime.draftTimer);Runtime.draftTimer=-1;}
    const editing=Runtime.editing;if(editing){await Runtime.drafts.save(editing.owner,editing.site,editing.post);if(Runtime.editing===editing)Runtime.editing=null;}
    if(Runtime.drafts)await Runtime.drafts.flush();Runtime.draftError='';if(editing){Runtime.draftStatus='Draft saved on this device';Runtime.draftChanged();}
  }
  static async clearDraft(id:string,type:string):Promise<void> {
    if(Runtime.draftTimer>=0){clearTimeout(Runtime.draftTimer);Runtime.draftTimer=-1;}
    Runtime.editing=null;await Runtime.drafts.remove(Runtime.credentials!.username,Runtime.draftSite(),id,type);Runtime.draftStatus='';Runtime.draftChanged();
  }
}
