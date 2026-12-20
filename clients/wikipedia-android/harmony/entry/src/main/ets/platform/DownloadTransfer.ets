import backgroundTaskManager from '@ohos.resourceschedule.backgroundTaskManager';
import wantAgent from '@ohos.app.ability.wantAgent';
import { WantAgent } from '@ohos.wantAgent';
import notificationManager from '@ohos.notificationManager';
import { common } from '@kit.AbilityKit';
import { OfflineJob, activeDownloadWork } from '../core/Offline';

// User-visible transfers use the OS dataTransfer service; deferred maintenance
// remains a separate WorkScheduler task and is not a timely download guarantee.
export class DownloadTransfer {
  active:boolean=false;
  private notification:backgroundTaskManager.ContinuousTaskNotification|null=null;
  private context:common.UIAbilityContext|null=null;
  private agent:WantAgent|null=null;
  private lastProgress:number=0;
  private lastUpdate:number=0;
  private cancel:(info:backgroundTaskManager.ContinuousTaskCancelInfo)=>void=()=>{};
  async prepare(context:common.UIAbilityContext):Promise<void> {
    if(this.agent)return;
    const info:wantAgent.WantAgentInfo={wants:[{bundleName:context.applicationInfo.name,abilityName:'EntryAbility'}],actionType:wantAgent.OperationType.START_ABILITY,requestCode:1042,wantAgentFlags:[wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]};
    this.agent=await wantAgent.getWantAgent(info);
  }
  async start(context:common.UIAbilityContext, cancelled:()=>void):Promise<void> {
    if(this.active)return;
    if(!this.agent)await this.prepare(context);
    const agent=this.agent;if(!agent)throw new Error('The download notification could not be prepared');
    this.context=context;
    this.notification=await backgroundTaskManager.startBackgroundRunning(context,['dataTransfer'],agent);
    this.active=true;this.lastUpdate=0;this.lastProgress=-1;
    this.cancel=(event:backgroundTaskManager.ContinuousTaskCancelInfo)=>{
      if(this.active && event.id===this.notification?.continuousTaskId){this.active=false;this.notification=null;backgroundTaskManager.off('continuousTaskCancel',this.cancel);cancelled();}
    };
    backgroundTaskManager.on('continuousTaskCancel',this.cancel);
    console.info('Wikipedia continuous download started');
  }
  async progress(jobs:OfflineJob[],preparing:boolean=false):Promise<void> {
    if(!this.active || !this.notification)return;
    const pending=jobs.filter((job)=>activeDownloadWork([job]));
    let total=0,done=0;pending.forEach((job)=>{total+=job.resources.length;done+=job.resources.filter((item)=>item.record!==null).length;});
    const percentage=total?Math.floor(done*100/total):(preparing?0:100);
    if(percentage===this.lastProgress || Date.now()-this.lastUpdate<1000)return;
    const label=pending.length?(pending[0].status==='failed'?'Waiting to retry: ':'')+pending[0].document.page.title:(preparing?'Preparing offline articles':'Downloads complete');
    const request:notificationManager.NotificationRequest={id:this.notification.notificationId,notificationSlotType:notificationManager.SlotType.LIVE_VIEW,
      content:{notificationContentType:notificationManager.ContentType.NOTIFICATION_CONTENT_SYSTEM_LIVE_VIEW,systemLiveView:{typeCode:8,title:'Wikipedia offline articles',text:label}},
      template:{name:'downloadTemplate',data:{title:'Wikipedia offline articles',fileName:label,progressValue:percentage}}};
    await notificationManager.publish(request);this.lastProgress=percentage;this.lastUpdate=Date.now();
  }
  async stop():Promise<void> {
    if(!this.active)return;
    const context=this.context;this.active=false;this.notification=null;
    backgroundTaskManager.off('continuousTaskCancel',this.cancel);
    if(context)await backgroundTaskManager.stopBackgroundRunning(context);
    console.info('Wikipedia continuous download stopped');
  }
}
