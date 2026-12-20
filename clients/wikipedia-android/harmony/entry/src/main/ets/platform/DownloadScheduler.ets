import workScheduler from '@ohos.resourceschedule.workScheduler';
import bundleState from '@ohos.bundleState';
import { NativeStateStorage } from './NativeStorage';
import { BusinessError } from '@ohos.base';
import { LibraryState } from '../core/WikiModel';
import { SavedDownloadIntent } from '../core/SavedDownloads';
import { BackgroundOfflineState, nextBackgroundAttempt, hasForcedBackgroundWork } from '../core/BackgroundWork';

export class DownloadScheduler {
  static info(bundleName:string,wifiOnly: boolean = false): workScheduler.WorkInfo {
    return { workId: 1041, bundleName, abilityName: 'DownloadWorker',
      networkType: wifiOnly ? workScheduler.NetworkType.NETWORK_TYPE_WIFI : workScheduler.NetworkType.NETWORK_TYPE_ANY, isPersisted: true,
      // Delay the empty periodic callback so it cannot precede the first
      // deadline-aware one-shot registration after writer handoff. Whether
      // an empty callback consumes this device's app dispatch quota remains
      // unverified; registration alone does not prove timely OS delivery.
      isRepeat: true, repeatCycleTime: 2 * 60 * 60 * 1000,earliestStartTime:2 * 60 * 60 * 1000 };
  }
  static async recover(bundleName:string,directory:string,minimumDelay:number=0,includeSync:boolean=true):Promise<void> {
    const raw=await new NativeStateStorage(directory).read();
    if(!raw)return;
    const library=JSON.parse(raw) as LibraryState;
    const offlineRaw=await new NativeStateStorage(directory,'offline.json').read();
    const intentRaw=await new NativeStateStorage(directory,'saved-downloads.json').read();
    const offline:BackgroundOfflineState=offlineRaw?JSON.parse(offlineRaw) as BackgroundOfflineState:{jobs:[]};
    const intents:SavedDownloadIntent[]=intentRaw?JSON.parse(intentRaw) as SavedDownloadIntent[]:[];
    const now=Date.now(),deadline=nextBackgroundAttempt(library,offline,intents,now,includeSync);
    await DownloadScheduler.schedule(bundleName,library.settings.downloadWifiOnly || false,deadline!==null,directory,deadline===null?0:Math.max(minimumDelay,deadline-now),hasForcedBackgroundWork(library,offline,intents));
  }
  static async schedule(bundleName:string,wifiOnly: boolean = false, pending:boolean=false, directory:string='',delay:number=-1,forcedPending:boolean=false): Promise<void> {
    if(pending && directory && delay<0){await DownloadScheduler.recover(bundleName,directory);return;}
    // Replacing this application's own work also updates its constraints.
    const works = await workScheduler.obtainAllWorks();
    const existing = works.find((work: workScheduler.WorkInfo) => work.workId === 1041);
    const info = DownloadScheduler.info(bundleName,wifiOnly);
    if (!existing || existing.networkType !== info.networkType || existing.repeatCycleTime!==info.repeatCycleTime) {
      if (existing) workScheduler.stopWork(existing, true);
      workScheduler.startWork(info);
    }
    // Android enqueues a OneTimeWorkRequest for pending saved pages. Keep the
    // periodic recovery job, but do not make new work wait for its two-hour tick.
    const immediate=works.find((work:workScheduler.WorkInfo)=>work.workId===1042);
    if(immediate)workScheduler.stopWork(immediate,true);
    if(pending){
      const request:workScheduler.WorkInfo={workId:1042,bundleName,abilityName:'DownloadWorker',networkType:forcedPending?workScheduler.NetworkType.NETWORK_TYPE_ANY:info.networkType,isPersisted:true,isRepeat:false,earliestStartTime:Math.max(0,delay)};
      workScheduler.startWork(request);
    }
    if(directory){
      let group=-1,groupError=0;
      try{group=await bundleState.queryAppUsagePriorityGroup();}catch(error){groupError=(error as BusinessError).code || -1;}
      // Observation only: never change OS app grouping or trigger a callback.
      try{await new NativeStateStorage(directory,'download-scheduler-observation.json').write(JSON.stringify({at:Date.now(),bundleName,wifiOnly,pending,appGroup:group,groupError,works:await workScheduler.obtainAllWorks()}));}
      catch(error){console.warn('Wikipedia scheduler observation unavailable');}
    }
  }
}
