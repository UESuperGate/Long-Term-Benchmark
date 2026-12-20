import { ReaderPostPanel } from './ReaderPostPanel';
import { ReaderPostAddress } from '../core/ReaderPost';
import { StatsLatestPost, StatsLatestPostDay, StatsLatestPostShare, hasStatsLatestPostData, statsLatestPostChart, statsLatestPostShare } from '../core/StatsLatestPost';
import { CLOUD_STATS_VARIANT } from '../core/ProductProfile';
import { wordPressTitleText } from '../core/vendor/WordPressHtmlText';
import { nativeStatsPopularHour, nativeStatsPopularDay, nativeStatsPopularPercent } from './StatsFormatting';
import { Runtime } from '../app/Runtime';
import { NativeCloudAccount } from './CloudAccount';
import { CloudAuthSnapshot } from '../core/CloudAuthentication';
import { CloudManagedSite, decodeCloudIdentity, decodeCloudSites, statsDateForSite } from '../core/CloudIdentity';
import { StatsPeriod } from '../core/StatsVisits';
import { StatsGranularity } from '../core/WordPressStatsAndPlans';
import { StatsAllTime, StatsSummary, StatsPopular, hasStatsAllTimeData, hasStatsTodayData,
  hasStatsPopularActivity } from '../core/StatsInsights';
import { statsPeriodLabel } from '../core/StatsPeriod';

@Component
export struct CloudAccountPanel {
  @Prop preferredSiteURL:string='';
  @Prop openStats:boolean=false;
  onBackReady:(handler:()=>boolean)=>void=()=>{};
  onOpenReader:()=>void=()=>{};
  onSharePost:(request:StatsLatestPostShare)=>Promise<void>=async()=>{throw new Error('Sharing is unavailable.');};
  @State private view:string='credentials';
  @State private readerAddress:ReaderPostAddress|null=null;
  @State private username:string='';
  @State private password:string='';
  @State private code:string='';
  @State private busy:boolean=false;
  @State private error:string='';
  @State private displayName:string='';
  @State private email:string='';
  @State private sites:CloudManagedSite[]=[];
  @State private auth:CloudAuthSnapshot={phase:'credentials',username:'',errorCode:'',supportedAuthTypes:[]};
  @State private selectedSite:CloudManagedSite|null=null;
  @State private granularity:StatsGranularity='DAYS';
  @State private anchorDate:string='';
  @State private dateInput:string='';
  @State private periods:StatsPeriod[]=[];
  @State private selectedPeriod:string='';
  @State private metric:string='views';
  @State private allTime:StatsAllTime|null=null;
  @State private summary:StatsSummary|null=null;
  @State private today:StatsPeriod|null=null;
  @State private allTimeError:string='';
  @State private summaryError:string='';
  @State private todayError:string='';
  @State private insightDate:string='';
  @State private popular:StatsPopular|null=null;
  @State private popularError:string='';
  @State private latestPost:StatsLatestPost|null=null;
  @State private latestTitle:string='';
  @State private latestLoaded:boolean=false;
  @State private latestError:string='';
  @State private latestSelectedDay:string='';
  private active:boolean=false;
  private operation:number=0;

  private model():NativeCloudAccount {
    if(!Runtime.cloud)throw new Error('Cloud account is unavailable');
    return Runtime.cloud;
  }
  private current(id:number):boolean {return this.active&&id===this.operation;}
  aboutToAppear():void {
    this.active=true;this.onBackReady(()=>this.back());
    this.run(async(id:number)=>{
      await Runtime.cloudReady;
      if(!this.current(id))return;
      this.auth=this.model().authentication.snapshot();
      if(this.auth.phase==='authenticated')await this.loadAccount(id);
      else {this.username=this.auth.username;this.view=this.auth.phase==='two_factor'?'two_factor':'credentials';}
    });
  }
  aboutToDisappear():void {this.active=false;this.operation++;}
  private async run(work:(id:number)=>Promise<void>,replace:boolean=false):Promise<void> {
    if(this.busy&&!replace)return;
    const id=++this.operation;this.busy=true;this.error='';
    try{await work(id);}catch(error){
      if(this.current(id)){
        if(Runtime.cloud)this.auth=Runtime.cloud.authentication.snapshot();
        const message=(error as Error).message||'';
        if(this.auth.phase==='credentials'){
          this.view='credentials';this.sites=[];this.periods=[];this.password='';this.code='';
          this.clearInsights();
        }
        this.error=message.includes('session expired')||message.includes('account changed')?'Please sign in again.':
          this.view==='stats'||this.view==='insights'?"Couldn't load statistics. Try again.":
          this.auth.phase==='authenticated'?"Couldn't load your account. Try again.":"Couldn't sign in. Please try again.";
      }
    }finally{if(this.current(id))this.busy=false;}
  }
  private credentialError(code:string):string {
    if(code==='invalid_otp')return "That verification code wasn't accepted.";
    if(code==='invalid_request'||code==='invalid_grant')return 'Check your username and password.';
    return "Couldn't sign in. Please try again.";
  }
  private async signedIn(id:number):Promise<void> {
    if(!this.current(id))return;
    this.auth=this.model().authentication.snapshot();
    if(this.auth.phase==='authenticated'){
      this.password='';this.code='';await this.loadAccount(id);
    }else if(this.auth.phase==='two_factor'){
      this.view='two_factor';
      if(this.auth.errorCode==='invalid_otp')this.error=this.credentialError(this.auth.errorCode);
    }else {this.view='credentials';this.error=this.credentialError(this.auth.errorCode);}
  }
  private async loadAccount(id:number):Promise<void> {
    const model=this.model(),version=model.authentication.sessionVersion();
    const replies=await Promise.all([model.api.get('/rest/v1.1/me'),model.api.get('/rest/v1.1/me/sites')]);
    if(!this.current(id)||version!==model.authentication.sessionVersion())return;
    const identity=decodeCloudIdentity(replies[0]),sites=decodeCloudSites(replies[1]);
    model.bindIdentity(identity);
    this.auth=model.authentication.snapshot();this.displayName=identity.displayName;this.email=identity.email;
    this.sites=sites;this.view='sites';
    if(this.openStats&&this.preferredSiteURL){
      const preferred=this.preferredSiteURL.replace(/\/+$/,'');
      const selected=sites.find((site:CloudManagedSite)=>site.url.replace(/\/+$/,'')===preferred);
      if(selected)await this.openSiteStats(selected,id);
    }
  }
  private async openSiteStats(site:CloudManagedSite,id:number):Promise<void> {
    this.model().selectStatisticsSite(site.id);
    this.selectedSite=site;this.anchorDate=statsDateForSite(Date.now(),site.gmtOffset);this.dateInput=this.anchorDate;
    this.periods=[];this.selectedPeriod='';this.clearInsights();this.view='insights';
    await this.loadInsights(false,id);
  }
  private clearInsights():void {
    this.allTime=null;this.summary=null;this.today=null;
    this.allTimeError='';this.summaryError='';this.todayError='';
    this.insightDate='';
    this.popular=null;this.popularError='';
    this.latestPost=null;this.latestTitle='';this.latestLoaded=false;this.latestError='';this.latestSelectedDay='';
  }
  private async loadAllTime(forced:boolean,id:number):Promise<void> {
    const repository=this.model().insights;
    const cached=repository.cachedAllTime();if(cached&&this.current(id))this.allTime=cached;
    if(this.current(id))this.allTimeError='';
    try{const value=await repository.fetchAllTime(forced);if(this.current(id))this.allTime=value;}
    catch(error){if(this.model().authentication.snapshot().phase!=='authenticated')throw error as Error;if(this.current(id))this.allTimeError="Couldn't load all-time statistics.";}
  }
  private async loadSummary(forced:boolean,id:number):Promise<void> {
    const repository=this.model().insights;
    const cached=repository.cachedSummary();if(cached&&this.current(id))this.summary=cached;
    if(this.current(id))this.summaryError='';
    try{const value=await repository.fetchSummary(forced);if(this.current(id))this.summary=value;}
    catch(error){if(this.model().authentication.snapshot().phase!=='authenticated')throw error as Error;if(this.current(id))this.summaryError="Couldn't load engagement.";}
  }
  private async loadToday(forced:boolean,id:number):Promise<void> {
    const repository=this.model().insights;
    const date=statsDateForSite(Date.now(),this.selectedSite?.gmtOffset||'0');
    if(this.current(id))this.insightDate=date;
    const cached=repository.cachedToday(date);if(cached&&this.current(id))this.today=cached;
    if(this.current(id))this.todayError='';
    try{const value=await repository.fetchToday(date,forced);if(this.current(id))this.today=value;}
    catch(error){if(this.model().authentication.snapshot().phase!=='authenticated')throw error as Error;if(this.current(id))this.todayError="Couldn't load today's statistics.";}
  }
  private async loadInsights(forced:boolean,id:number):Promise<void> {
    await Promise.all([this.loadAllTime(forced,id),this.loadSummary(forced,id),this.loadToday(forced,id),this.loadPopular(forced,id),this.loadLatest(forced,id)]);
  }
  private showLatest(value:StatsLatestPost|null):void {
    this.latestTitle=value?(value.title.trim()?wordPressTitleText(value.title):'(Untitled)'):'';
    this.latestPost=value;this.latestLoaded=true;
    if(!value||!value.dayViews.some((day:StatsLatestPostDay)=>day.period===this.latestSelectedDay))this.latestSelectedDay='';
  }
  private latestChart():StatsLatestPostDay[] {return this.latestPost?statsLatestPostChart(this.latestPost):[];}
  private latestBarHeight(day:StatsLatestPostDay):number {
    let maximum=1;this.latestChart().forEach((row:StatsLatestPostDay)=>{maximum=Math.max(maximum,row.views);});
    return Math.max(0,day.views)/maximum*120;
  }
  private latestSelectedLabel():string {
    const day=this.latestPost?.dayViews.find((row:StatsLatestPostDay)=>row.period===this.latestSelectedDay);
    return day?day.views+' views on '+day.period:'';
  }
  private async loadLatest(forced:boolean,id:number):Promise<void> {
    const repository=this.model().latestPost;
    if(this.current(id))this.latestError='';
    try{
      const cached=repository.cached();if(cached&&this.current(id))this.showLatest(cached);
      const value=await repository.fetch(forced);if(this.current(id))this.showLatest(value);
    }catch(error){
      if(this.model().authentication.snapshot().phase!=='authenticated')throw error as Error;
      if(this.current(id))this.latestError="Couldn't load latest-post statistics.";
    }
  }
  private async loadPopular(forced:boolean,id:number):Promise<void> {
    const repository=this.model().insights;
    const cached=repository.cachedPopular();if(cached&&this.current(id))this.popular=cached;
    if(this.current(id))this.popularError='';
    try{const value=await repository.fetchPopular(forced);if(this.current(id))this.popular=value;}
    catch(error){if(this.model().authentication.snapshot().phase!=='authenticated')throw error as Error;if(this.current(id))this.popularError="Couldn't load popular times.";}
  }
  private showVisits(periods:StatsPeriod[]):void {
    this.periods=periods;
    if(!periods.some((period:StatsPeriod)=>period.period===this.selectedPeriod))this.selectedPeriod=periods.length?periods[periods.length-1].period:'';
  }
  private async loadStats(forced:boolean,id:number):Promise<void> {
    const repository=this.model().statistics;
    const cached=repository.cached(this.granularity,this.anchorDate);
    if(cached&&this.current(id))this.showVisits(cached.periods);
    const visits=await repository.fetch(this.granularity,this.anchorDate,forced);
    if(this.current(id))this.showVisits(visits.periods);
  }
  private async applyDate(id:number):Promise<void> {
    if(this.granularity==='DAYS'&&this.periods.some((row:StatsPeriod)=>row.period===this.dateInput)){
      this.selectedPeriod=this.dateInput;return;
    }
    this.anchorDate=this.dateInput;
    await this.loadStats(false,id);
  }
  private selected():StatsPeriod|null {return this.periods.find((row:StatsPeriod)=>row.period===this.selectedPeriod)||null;}
  private metricValue(row:StatsPeriod):number {
    if(this.metric==='visitors')return row.visitors;
    if(this.metric==='likes')return row.likes;
    if(this.metric==='comments')return row.comments;
    return row.views;
  }
  private barHeight(row:StatsPeriod):number {
    let maximum=1;
    for(const value of this.periods)maximum=Math.max(maximum,this.metricValue(value));
    return Math.max(1,Math.min(120,this.metricValue(row)*120/maximum));
  }
  private async signOut(id:number):Promise<void> {
    try{await this.model().logout();}finally{
      if(this.current(id)){
      this.auth=this.model().authentication.snapshot();this.view='credentials';this.username='';this.password='';this.code='';
      this.sites=[];this.periods=[];this.displayName='';this.email='';this.selectedSite=null;
      this.clearInsights();
      }
    }
  }
  private openLatestReader():void {
    if(!this.latestPost||!this.selectedSite)return;
    this.operation++;this.busy=false;this.error='';
    this.readerAddress={siteId:this.selectedSite.id,postId:this.latestPost.id};this.view='reader';
  }
  private back():boolean {
    if(this.view==='reader'){this.operation++;this.busy=false;this.error='';this.readerAddress=null;this.view='insights';return true;}

    if(this.view==='stats'||this.view==='insights'){
      this.operation++;this.busy=false;this.error='';this.view='sites';return true;
    }
    if(this.view==='two_factor'||this.auth.phase==='submitting'){
      this.run((id:number)=>this.signOut(id),true);return true;
    }
    return false;
  }

  build() {
    Scroll() {
      Column({space:12}) {
        if(this.busy){Progress({value:30,total:100,type:ProgressType.Linear}).id('cloud-busy').width('100%')}
        if(this.error){Text(this.error).id('cloud-error').fontColor('#b32d2e').width('100%')}
        if(this.view==='credentials'){
          Text('Sign in to WordPress.com').fontSize(22).id('cloud-login-title')
          TextInput({text:this.username,placeholder:'Email address or username'}).id('cloud-username').enabled(!this.busy).onChange((value:string)=>this.username=value)
          TextInput({text:this.password,placeholder:'Password'}).type(InputType.Password).id('cloud-password').enabled(!this.busy).onChange((value:string)=>this.password=value)
          Button('Continue').id('cloud-sign-in').enabled(!this.busy&&!!this.username.trim()&&!!this.password).onClick(()=>this.run(async(id:number)=>{
            const pending=this.model().authentication.authenticate(this.username,this.password);this.auth=this.model().authentication.snapshot();await pending;await this.signedIn(id);
          }))
        }else if(this.view==='two_factor'){
          Text('Two-step verification').fontSize(22).id('cloud-two-factor-title')
          Text('Enter the verification code for your account.')
          TextInput({text:this.code,placeholder:'Verification code'}).id('cloud-otp').enabled(!this.busy).onChange((value:string)=>this.code=value)
          Button('Verify').id('cloud-verify').enabled(!this.busy&&!!this.code.trim()).onClick(()=>this.run(async(id:number)=>{
            const pending=this.model().authentication.submitTwoFactor(this.code.trim());this.auth=this.model().authentication.snapshot();await pending;await this.signedIn(id);
          }))
          if(this.auth.supportedAuthTypes.includes('sms')){
            Button('Send a text message').id('cloud-resend-sms').enabled(!this.busy).onClick(()=>this.run(async(id:number)=>{
              const pending=this.model().authentication.submitTwoFactor('',true);this.auth=this.model().authentication.snapshot();await pending;await this.signedIn(id);
            }))
          }
          Button('Cancel').id('cloud-cancel-sign-in').onClick(()=>this.run((id:number)=>this.signOut(id),true))
        }else if(this.view==='sites'){
          Text(this.displayName).fontSize(22).id('cloud-account-name')
          if(this.email){Text(this.email).id('cloud-account-email')}
          Text('Your sites').fontSize(20).id('cloud-sites-title')
          Button('Reader').id('cloud-reader-feed-entry').enabled(!this.busy).onClick(()=>this.onOpenReader())
          if(!this.sites.length&&!this.busy){Text('No sites are available for this account.').id('cloud-sites-empty')}
          ForEach(this.sites,(site:CloudManagedSite)=>{
            Row({space:8}) {
              Column({space:4}){Text(site.name).fontWeight(FontWeight.Medium);Text(site.url).fontSize(12)}.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Button('Stats').id('cloud-site-stats-'+site.id).enabled(!this.busy).onClick(()=>this.run((id:number)=>this.openSiteStats(site,id)))
            }.width('100%')
          },(site:CloudManagedSite)=>site.id)
          Button('Refresh sites').id('cloud-sites-refresh').enabled(!this.busy).onClick(()=>this.run((id:number)=>this.loadAccount(id)))
          Button('Sign out of WordPress.com').id('cloud-sign-out').enabled(!this.busy).onClick(()=>this.run((id:number)=>this.signOut(id)))
        }else if(this.view==='reader'&&this.readerAddress){
          ReaderPostPanel({address:this.readerAddress,authorName:this.displayName,onBack:()=>{this.back();},
            onSessionExpired:()=>{this.auth=this.model().authentication.snapshot();this.clearInsights();this.readerAddress=null;this.view='credentials';this.error='Please sign in again.';}})
        }else if(this.view==='insights'){
          Text(this.selectedSite?.name||'Statistics').fontSize(22).id('cloud-insights-title')
          Row({space:4}){
            Button('Insights').fontSize(11).layoutWeight(1).enabled(false)
            ForEach(['DAYS','WEEKS','MONTHS','YEARS'],(gran:StatsGranularity)=>{
              Button(gran).fontSize(11).layoutWeight(1).id('cloud-insights-'+gran.toLowerCase()).enabled(!this.busy).onClick(()=>{
                this.granularity=gran;this.periods=[];this.selectedPeriod='';this.view='stats';this.run((id:number)=>this.loadStats(false,id));
              })
            },(gran:StatsGranularity)=>gran)
          }.width('100%')
          Text('Today').fontSize(20).id('cloud-insights-today-title')
          Text(this.insightDate).fontSize(12)
          if(this.today){
            if(hasStatsTodayData(this.today)){
            Text('Views: '+this.today.views).id('cloud-insights-today-views')
            Text('Visitors: '+this.today.visitors).id('cloud-insights-today-visitors')
            Text('Likes: '+this.today.likes+' · Comments: '+this.today.comments).id('cloud-insights-today-engagement')
            }else{Text('No statistics are available for today.').id('cloud-insights-today-empty')}
          }
          if(this.todayError){
            Text(this.todayError).id('cloud-insights-today-error').fontColor('#b32d2e')
            Button('Try again').id('cloud-insights-today-retry').enabled(!this.busy).onClick(()=>this.run((id:number)=>this.loadToday(true,id)))
          }
          Text('All time').fontSize(20).id('cloud-insights-all-time-title')
          if(this.allTime){
            if(hasStatsAllTimeData(this.allTime)){
            Text('Views: '+this.allTime.views).id('cloud-insights-all-time-views')
            Text('Visitors: '+this.allTime.visitors).id('cloud-insights-all-time-visitors')
            Text('Posts: '+this.allTime.posts).id('cloud-insights-all-time-posts')
            Text('Best day: '+this.allTime.bestDayViews+' views'+(this.allTime.bestDay?' · '+this.allTime.bestDay:'')).id('cloud-insights-best-day')
            }else{Text('No all-time statistics are available yet.').id('cloud-insights-all-time-empty')}
          }
          if(this.allTimeError){
            Text(this.allTimeError).id('cloud-insights-all-time-error').fontColor('#b32d2e')
            Button('Try again').id('cloud-insights-all-time-retry').enabled(!this.busy).onClick(()=>this.run((id:number)=>this.loadAllTime(true,id)))
          }
          Text('Engagement').fontSize(20).id('cloud-insights-summary-title')
          if(this.summary){
            Text('Likes: '+this.summary.likes).id('cloud-insights-summary-likes')
            Text('Comments: '+this.summary.comments).id('cloud-insights-summary-comments')
            Text('Followers: '+this.summary.followers).id('cloud-insights-summary-followers')
          }
          if(this.summaryError){
            Text(this.summaryError).id('cloud-insights-summary-error').fontColor('#b32d2e')
            Button('Try again').id('cloud-insights-summary-retry').enabled(!this.busy).onClick(()=>this.run((id:number)=>this.loadSummary(true,id)))
          }
          Text('Most popular day and hour').fontSize(20).id('cloud-insights-popular-title')
          if(this.popular){
            if(hasStatsPopularActivity(this.popular)){
              Text(nativeStatsPopularDay(this.popular.dayOfWeek)+' · '+nativeStatsPopularPercent(this.popular.dayPercent)+' of views').id('cloud-insights-popular-day')
              Text(nativeStatsPopularHour(this.popular.hour)+' · '+nativeStatsPopularPercent(this.popular.hourPercent)+' of views').id('cloud-insights-popular-hour')
            }else{Text('More views are needed to show popular times.').id('cloud-insights-popular-empty')}
          }
          if(this.popularError){
            Text(this.popularError).id('cloud-insights-popular-error').fontColor('#b32d2e')
            Button('Try again').id('cloud-insights-popular-retry').enabled(!this.busy).onClick(()=>this.run((id:number)=>this.loadPopular(true,id)))
          }
          Text('Latest post').fontSize(20).id('cloud-insights-latest-title')
          if(this.latestPost){
            Text(this.latestTitle).id('cloud-insights-latest-post-title').onClick(()=>this.openLatestReader())
            Text('Published '+new Date(this.latestPost.publishedAt).toISOString().slice(0,10)).id('cloud-insights-latest-date')
            if(hasStatsLatestPostData(this.latestPost)){
              Text('Views: '+this.latestPost.views).id('cloud-insights-latest-views')
              if(CLOUD_STATS_VARIANT==='wordpress'&&this.latestChart().length){
                Row({space:4}){
                  ForEach(this.latestChart(),(day:StatsLatestPostDay,index:number)=>{
                    Column({space:4}){
                      Text(String(day.views)).fontSize(11)
                      Column(){}.width('80%').height(this.latestBarHeight(day)).backgroundColor('#3858e9')
                        .id('cloud-insights-latest-bar-'+index).accessibilityText(day.views+' views for '+day.period)
                      Text(day.period).fontSize(9).maxLines(1)
                    }.layoutWeight(1).onClick(()=>{this.latestSelectedDay=day.period;})
                  },(day:StatsLatestPostDay,index:number)=>String(index)+'-'+day.period)
                }.width('100%').height(170).alignItems(VerticalAlign.Bottom).id('cloud-insights-latest-chart')
                if(this.latestSelectedDay){Text(this.latestSelectedLabel()).id('cloud-insights-latest-selected-day')}
              }
              Text('Likes: '+this.latestPost.likes+' · Comments: '+this.latestPost.comments).id('cloud-insights-latest-engagement')
            }else{
              Text('This post has no views, likes or comments yet.').id('cloud-insights-latest-no-engagement')
              Button('Share post').id('cloud-insights-latest-share').enabled(!this.busy).onClick(()=>this.run(async(id:number)=>{
                const post=this.latestPost;if(!post)return;await this.onSharePost(statsLatestPostShare(post));
              }))
            }
          }else if(this.latestLoaded&&!this.latestError){Text('No published posts yet.').id('cloud-insights-latest-empty')}
          if(this.latestError){
            Text(this.latestError).id('cloud-insights-latest-error').fontColor('#b32d2e')
            Button('Try again').id('cloud-insights-latest-retry').enabled(!this.busy).onClick(()=>this.run((id:number)=>this.loadLatest(true,id)))
          }
          Button('Refresh insights').id('cloud-insights-refresh').enabled(!this.busy).onClick(()=>this.run((id:number)=>this.loadInsights(true,id)))
          Button('My sites').id('cloud-insights-my-sites').onClick(()=>{this.back();})
        }else if(this.view==='stats'){
          Text(this.selectedSite?.name||'Statistics').fontSize(22).id('cloud-stats-title')
          Row({space:4}){
            Button('Insights').fontSize(11).layoutWeight(1).id('cloud-stats-insights').enabled(!this.busy).onClick(()=>{
              this.view='insights';this.run((id:number)=>this.loadInsights(false,id));
            })
            ForEach(['DAYS','WEEKS','MONTHS','YEARS'],(gran:StatsGranularity)=>{
              Button(gran).fontSize(11).layoutWeight(1).id('cloud-stats-'+gran.toLowerCase()).enabled(!this.busy).onClick(()=>{
                this.granularity=gran;this.periods=[];this.selectedPeriod='';this.run((id:number)=>this.loadStats(false,id));
              })
            },(gran:StatsGranularity)=>gran)
          }.width('100%')
          Row({space:4}){
            ForEach(['views','visitors','likes','comments'],(metric:string)=>{
              Button(metric).fontSize(12).layoutWeight(1).id('cloud-stats-metric-'+metric).onClick(()=>this.metric=metric)
            },(metric:string)=>metric)
          }.width('100%')
          Text('Showing '+this.metric).id('cloud-stats-metric-label').fontSize(12)
          Scroll(){
            Row({space:6}){
              ForEach(this.periods,(row:StatsPeriod)=>{
                Column({space:4}){
                  Blank().height(120-this.barHeight(row))
                  Rect().height(this.barHeight(row)).width(28).fill(row.period===this.selectedPeriod?'#3858e9':'#a6bcff').id('cloud-stats-bar-'+row.period)
                  Text(statsPeriodLabel(this.granularity,row.period)).fontSize(10).maxLines(1)
                }.width(76).id('cloud-stats-period-'+row.period).onClick(()=>this.selectedPeriod=row.period)
              },(row:StatsPeriod)=>row.period)
            }
          }.scrollable(ScrollDirection.Horizontal).height(160).width('100%').id('cloud-stats-chart')
          if(this.selected()){
            Text(statsPeriodLabel(this.granularity,this.selectedPeriod)).id('cloud-stats-selected-period')
            Text('Views: '+this.selected()!.views).id('cloud-stats-views')
            Text('Visitors: '+this.selected()!.visitors).id('cloud-stats-visitors')
            Text('Likes: '+this.selected()!.likes+' · Comments: '+this.selected()!.comments).id('cloud-stats-engagement')
          }else if(!this.busy){Text('No statistics are available for this period.').id('cloud-stats-empty')}
          Row({space:8}){
            TextInput({text:this.dateInput,placeholder:'YYYY-MM-DD'}).id('cloud-stats-date').layoutWeight(1).onChange((value:string)=>this.dateInput=value)
            Button('Apply date').id('cloud-stats-apply-date').enabled(!this.busy).onClick(()=>this.run((id:number)=>this.applyDate(id)))
          }
          Button(this.error?'Try again':'Refresh statistics').id('cloud-stats-refresh').enabled(!this.busy).onClick(()=>this.run((id:number)=>this.loadStats(true,id)))
          Button('My sites').id('cloud-stats-my-sites').onClick(()=>{this.back();})
        }
      }.width('100%').padding(8)
    }.width('100%').height('100%')
  }
}
