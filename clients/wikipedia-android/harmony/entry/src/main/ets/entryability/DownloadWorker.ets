import { RemoteConfigurationStore } from '../core/RemoteConfiguration';
import { hasReadingSyncDemand, readingSyncHasWork } from '../core/ReadingSyncDemand';
import WorkSchedulerExtensionAbility from '@ohos.WorkSchedulerExtensionAbility';
import workScheduler from '@ohos.resourceschedule.workScheduler';
import { Offline } from '../core/Offline';
import { NativeResourceStorage, NativeStateStorage } from '../platform/NativeStorage';
import { DownloadLease } from '../platform/DownloadLease';
import { DownloadScheduler } from '../platform/DownloadScheduler';
import { WikiHttp } from '../platform/WikiHttp';
import { READING_LIST_ORIGIN_OVERRIDE } from '../core/ReadingListOriginConfig';
import { DownloadTransport } from '../platform/DownloadTransport';
import { Library } from '../core/Library';
import { MediaWiki } from '../core/MediaWiki';
import { MEDIAWIKI_ORIGIN_OVERRIDE } from '../core/MediaWikiOriginConfig';
import { SavedDownloads, SavedDownloadEnvironment, retainedDownloadKeys } from '../core/SavedDownloads';
import { Article, ArticleDocument } from '../core/WikiModel';
import { ReadingListApi } from '../core/ReadingListApi';
import { ReadingListSync } from '../core/ReadingListSync';
import fs from '@ohos.file.fs';
import process from '@ohos.process';
import { BusinessError } from '@ohos.base';
interface WorkerJobEvidence {key:string;status:string;total:number;committed:number;}

export default class DownloadWorker extends WorkSchedulerExtensionAbility {
  private active: Promise<void> | null = null;
  private queue: Offline | null = null;
  private preparation:SavedDownloads|null=null;
  private stopped: boolean = false;
  private http:WikiHttp|null=null;
  private workId:number=0;
  private recoveryDelay:number=0;
  private record(event:string,workId:number=this.workId,errorCode:number=0):void {
    try {
      const path=this.context.filesDir+'/download-worker-events.jsonl';
      const truncate=fs.accessSync(path) && fs.statSync(path).size>65536;
      const file=fs.openSync(path,fs.OpenMode.READ_WRITE|fs.OpenMode.CREATE|(truncate?fs.OpenMode.TRUNC:fs.OpenMode.APPEND));
      const jobs:WorkerJobEvidence[]=this.queue?this.queue.snapshot().map((job):WorkerJobEvidence=>({key:job.key,status:job.status,total:job.resources.length,committed:job.resources.filter((resource)=>!!resource.record).length})):[];
      try{fs.writeSync(file.fd,JSON.stringify({at:Date.now(),workId,event,jobs,pid:process.pid,errorCode})+'\n');fs.fsyncSync(file.fd);}finally{fs.closeSync(file);}
    }catch(error){console.warn('Wikipedia worker observation unavailable');}
  }
  onWorkStart(work: workScheduler.WorkInfo): void {
    this.record('callback_start',work.workId);
    console.info('Wikipedia DownloadWorker onWorkStart ' + work.workId);
    if (this.active) return;
    this.workId=work.workId;
    this.stopped = false;
    this.recoveryDelay=0;
    this.active = this.run().catch((error: Error) => {this.record('run_failed',this.workId,(error as BusinessError).code || -1);console.error('Wikipedia download worker: ' + error.message);})
      .finally(async() => {
        // A consumed one-shot callback (including lease contention) must not
        // strand durable work until the periodic job. Re-arm only after the
        // writer has released its lease. Keep callbacks serialized until the
        // registration finishes; the normal 30-second retry floor also lets
        // this consumed extension callback finish before another opportunity.
        // Only unclaimed explicit user requests can re-arm sync. A consumed
        // failed attempt stays data-pending for manual or periodic recovery.
        try{await DownloadScheduler.recover(this.context.applicationInfo.name,this.context.filesDir,Math.max(30000,this.recoveryDelay),true);this.record('recovery_registered');}
        catch(error){this.record('recovery_failed',this.workId,(error as BusinessError).code || -1);console.error('Wikipedia worker recovery registration failed');}
        finally{this.active=null;}
      });
  }
  onWorkStop(work: workScheduler.WorkInfo): void {
    this.record('callback_stop',work.workId);
    console.info('Wikipedia DownloadWorker onWorkStop ' + work.workId);
    // The periodic and pending-recovery jobs have independent OS callbacks.
    // A stop for a completed or ignored job must not cancel the active owner.
    if(!this.active || work.workId!==this.workId)return;
    this.stopped = true;
    if(this.http)this.http.cancel();
    if(this.preparation)this.preparation.pause().catch((error:Error)=>console.error(error.message));
    if (this.queue) this.queue.pause().catch((error: Error) => console.error(error.message));
  }
  private async run(): Promise<void> {
    this.record('lease_attempt');
    const lease = new DownloadLease('worker');
    if(!lease.tryAcquire(this.context.filesDir)){this.recoveryDelay=30000;this.record('lease_busy');console.info('Wikipedia DownloadWorker deferred to active owner');return;}
    this.record('lease_acquired');
    console.info('Wikipedia DownloadWorker acquired queue lease');
    let timer = -1;
    let syncLibrary:Library|null=null,claimedOwner='',claimed=-1,generation=0;
    try {
      if (this.stopped) return;
      const http=new WikiHttp();this.http=http;
      const library = new Library(new NativeStateStorage(this.context.filesDir)); await library.open();await library.recoverInterruptedReadingSync();syncLibrary=library;
      const settings = library.snapshot().settings;
      const transport=new DownloadTransport(http,settings.downloadWifiOnly || false,this.context);
      await transport.open();
      this.queue = new Offline(new NativeStateStorage(this.context.filesDir, 'offline.json'),
        new NativeResourceStorage(this.context.filesDir), transport, () => {}, (settings.offlineQuotaMb || 512) * 1024 * 1024);
      await this.queue.open();
      await this.queue.setAutomaticEnabled(settings.downloadSaved!==false);
      await this.queue.retain(retainedDownloadKeys(library.snapshot().saved));
      this.record('queue_loaded');
      if (this.stopped) return;
      timer = setTimeout(() => {this.stopped=true;http.cancel();if(this.preparation)this.preparation.pause().catch((error:Error)=>console.error(error.message));if (this.queue) this.queue.pause().catch((error: Error) => console.error(error.message)); }, 90 * 1000);
      const started=Date.now(),api=new MediaWiki(http,MEDIAWIKI_ORIGIN_OVERRIDE),queue=this.queue;
      this.preparation=new SavedDownloads(new NativeStateStorage(this.context.filesDir,'saved-downloads.json'));
      await this.preparation.open();await this.preparation.reconcile(library.snapshot().saved,settings.downloadSaved);
      const environment:SavedDownloadEnvironment={saved:()=>library.snapshot().saved,enabled:()=>settings.downloadSaved,
        jobs:()=>queue.snapshot(),article:async(page:Article,forcedSave?:boolean)=>{await transport.checkNetwork(forcedSave===true);return api.article(page);},
        enqueue:async(document:ArticleDocument,forcedSave?:boolean)=>{await queue.enqueue(document,api.origin(document.page.language),forcedSave===true);}};
      this.preparation.start(environment);await this.preparation.idle();
      if(this.stopped)return;
      this.queue.start(); await this.queue.idle();
      this.record('queue_idle');
      console.info('Wikipedia DownloadWorker queue pass finished');
      const sync=library.snapshot().readingSync;
      if(sync && readingSyncHasWork(sync) && (this.workId===1041 || hasReadingSyncDemand(sync)) && !this.stopped && Date.now()-started<60000){
        claimedOwner=sync.owner;generation=library.snapshot().readingSyncGeneration || 0;claimed=await library.claimReadingSyncRequest(claimedOwner,generation);
        const configuration=new RemoteConfigurationStore(new NativeStateStorage(this.context.filesDir,'remote-config.json'));await configuration.open();
        if(configuration.readingListSyncDisabled()){this.record('sync_remote_disabled');return;}
        if(sync.teardownPending)await library.prepareReadingTeardown(sync.owner,generation);
        await http.initialize(this.context.filesDir);const api=new MediaWiki(http,MEDIAWIKI_ORIGIN_OVERRIDE), user=await api.user(sync.language);
        if(user.anonymous || user.name!==sync.owner || /^~\d{4}-.+/.test(user.name))throw new Error('Reading-list sync account is unavailable');
        await new ReadingListSync(library,new ReadingListApi(http,sync.language,READING_LIST_ORIGIN_OVERRIDE)).run(user.name,await api.csrfToken(sync.language),false,()=>api.csrfToken(sync.language));
        console.info('Wikipedia DownloadWorker reading lists synced');
      }
    } finally {
      // A normal result, including 401, is complete. OS stop/process death is
      // unfinished and may be recovered only by the next exclusive owner.
      try{if(syncLibrary && claimed>=0 && !this.stopped)await syncLibrary.completeReadingSyncRequest(claimedOwner,claimed,generation);}
      catch(error){this.record('sync_attempt_completion_failed');}
      if (timer >= 0) clearTimeout(timer);
      if(this.http)this.http.cancel();this.http=null;
      try{if(this.preparation)await this.preparation.pause();}
      finally{
        this.preparation=null;
        try{if(this.queue)await this.queue.pause();}
        finally{this.queue=null;lease.release();this.record('lease_released');}
      }
    }
  }
}
