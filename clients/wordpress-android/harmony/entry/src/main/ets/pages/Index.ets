import { CapturedLogin } from './CapturedLogin';
import { CapturedHelp } from './CapturedHelp';
import { StatsLatestPostShare } from '../core/StatsLatestPost';
import { shareStatsPost } from '../platform/StatsSharing';
import { Runtime } from '../app/Runtime';
import common from '@ohos.app.ability.common';
import { HttpReply, Site } from '../core/WordPress';
import { Post, Comment, Media, MediaSize, postModel, commentModel, mediaModel, mediaUpdate, newPost, postContent,
  copyPageDraft, draftKey, postChangedOnSite, postRevision, PAGE_STATUS_LABELS, PAGE_STATUS_FILTERS } from '../core/Content';
import { BlockEditor } from '../platform/BlockEditor';
import { KeyboardAvoidMode } from '@ohos.arkui.UIContext';
import { JetpackConnection, jetpackConnection } from '../core/Jetpack';
import { ACCOUNT_DOMAIN_DIRECTORY_ROUTE, JETPACK_REST_CONNECTION, LEGACY_ACCOUNT_DOMAIN_DIRECTORY,
  MODERN_PAGES_ENABLED, UNIFIED_SUPPORT_ENABLED, SITE_PICKER_V2_ENABLED, NEW_STATS_ENABLED } from '../core/ProductProfile';
import { AccountDomain, decodeAccountDomains, filterAccountDomains } from '../core/DomainDirectory';
import { DomainProposal, DomainSearch, DomainSearchResult } from '../core/DomainSearch';
import { domainDetailsUrl, domainNavigation } from '../core/DomainNavigation';
import { DomainDetails } from '../platform/DomainDetails';
import { CloudAccountPanel } from '../platform/CloudAccountPanel';
import { ReaderFeedPanel } from '../platform/ReaderFeedPanel';
import { ReaderPreloadHost } from '../platform/ReaderPreloadHost';
import { checkedCheckoutOutcome, checkedDomainCart, domainCheckoutReturn, DomainCart, domainCartRequest,
  DomainPurchaseSite, domainPurchaseSites, PURCHASE_SITES_ROUTE } from '../core/DomainPurchase';
import { pageHierarchy } from '../core/PageHierarchy';
import { MAX_UPLOAD_BATCH_SIZE, UploadFile } from '../core/UploadQueue';
import { pickMediaFiles } from '../platform/MediaPicker';
import pasteboard from '@ohos.pasteboard';
import util from '@ohos.util';
import { fluxCDispatcher } from '../core/FluxCActions';
import { MainNavigationCoordinator } from '../core/WordPressMySiteAndMain';
import { MediaStorageQuotaSummary, summarizeMediaStorage } from '../core/WordPressPagesAndWebView';
import { PlanTierSummary, catalogPlans } from '../core/WordPressStatsAndPlans';
import { WordPressAppPrefs, buildSupportTicket, defaultWordPressAppPrefs, validateAppPrefs } from '../core/WordPressPrefsAndSupport';
import { NoteItem, filterNotes } from '../core/WordPressNotificationsAndPush';
import { QuickStartTracker, appAboutMetadata } from '../core/WordPressSiteCreationAndOnboarding';
import { MigrationController } from '../core/MigrationController';
import { createMigration } from '../platform/MigrationRuntime';
import { MigrationWorkspace } from './MigrationWorkspace';
import { FullController } from '../core/FullController';
import { FullScope, sameFullScope, fullScopeKey } from '../core/FullContract';
import { FullContentItem } from '../core/FullContentPort';
import { FullPostsPort, createPostsPort } from '../core/FullPosts';
import { FullMediaPort, createMediaPort } from '../core/FullMedia';
import { FullCommentsPort, createCommentsPort } from '../core/FullComments';
import { FullNotificationsPort, createNotificationsPort } from '../core/FullNotifications';
import { FullMySitePort, createFullMySitePort } from '../core/FullMySite';
import { FullAdminPort, createFullAdminPort } from '../core/FullAdmin';
import { FullReaderPort, FullJetpackPort, createFullReaderPort, createFullJetpackPort } from '../core/FullReaderJetpack';
import { FullEditorialPanel } from './FullEditorial';
import { FullEngagementPanel } from './FullEngagement';
import { FullSite } from './FullSite';
import { FullAdmin } from './FullAdmin';
import { FullReaderTools, FullJetpack } from './FullReaderJetpack';
import { createFullController } from '../platform/FullRuntime';
import { FullShell } from './FullShell';

@Entry
@Component
struct Index {
  @State @Watch('pageChanged') private page:string='welcome';
  private welcomeBack:(()=>boolean)|null=null;
  private helpOrigin:string='welcome';
  private showCapturedHelp():void {
    this.helpOrigin=this.page;
    this.page='captured-help';
  }
  private helpAction(key:string):void {
    if(key==='forum'){
      const context=getContext(this) as common.UIAbilityContext;
      context.startAbility({action:'ohos.want.action.viewData',uri:'https://wordpress.org/support/forums/'}).catch(()=>{
        this.getUIContext().getPromptAction().showToast({message:'Cannot open community forums'});
      });
      return;
    }
    void this.openMigration(key==='faq'?'faq':key==='logs'?'logs':'support');
  }
  private pageScroller:Scroller=new Scroller();
  private flushBlockEditor:()=>Promise<void>=async()=>{throw new Error('The editor is still loading');};
  private async closeBlockEditor():Promise<void>{await this.flushBlockEditor();await Runtime.flushDraft();this.page='editor';}
  private pageChanged():void {setTimeout(():void=>{this.pageScroller.scrollEdge(Edge.Top);},100);}
  @State private busy:boolean=false;
  @State private error:string='';
  @State private notice:string='';
  @State private address:string='';
  @State private username:string='';
  @State private password:string='';
  @State private siteName:string='';
  @State private jetpack:JetpackConnection|null=null;
  @State private domains:AccountDomain[]=[];
  @State private domainQuery:string='';
  @State private domainRefreshing:boolean=false;
  @State private domainState:string='loading';
  @State private selectedDomain:string='';
  @State private purchaseProposal:DomainProposal|null=null;
  @State private purchaseCart:DomainCart|null=null;
  @State private purchaseError:boolean=false;
  @State private purchaseSites:DomainPurchaseSite[]=[];
  @State private purchaseSitesFailed:boolean=false;
  @State private domainDetailsAddress:string='';
  @State private proposalQuery:string='';
  @State private proposalState:string='idle';
  @State private domainProposals:DomainProposal[]=[];
  private domainSearch:DomainSearch|null=null;
  @State private sites:Site[]=[];
  @State private posts:Post[]=[];
  @State private localPageCopies:Post[]=[];
  @State private pageFilter:number=0;
  @State private pageDepths:Record<string,number>={};
  @State private parentEditorTitle:string='';
  @State private parentChoice:string='0';
  @State private parentOptions:Post[]=[];
  @State private parentSearch:string='';
  @State private parentMore:boolean=false;
  private parentOffset:number=0;
  private parentTarget:Post=newPost('page');
  @State private comments:Comment[]=[];
  @State private commentOffset:number=0;
  @State private commentsMore:boolean=false;
  @State private commentFilter:string='';
  @State private commentTarget:Comment={id:'',postId:'',author:'',content:'',status:''};
  @State private commentText:string='';
  @State private replying:boolean=false;
  @State private media:Media[]=[];
  @State private mediaOffset:number=0;
  @State private mediaMore:boolean=false;
  @State private mediaFilter:string='';
  @State private mediaQuery:string='';
  @State private selectedMedia:Media=mediaModel({});
  @State private mediaDirty:boolean=false;
  @State private mediaAltText:string|null=null;
  private savedMediaAltText:string|null=null;
  @State private mediaForPost:boolean=false;
  @State private mediaToInsert:Media|null=null;
  @State private stagedFileNames:string[]=[];
  private stagedFiles:UploadFile[]=[];
  private stagedMediaVersion:number=-1;
  @State private type:string='post';
  @State private editing:Post=newPost('post');
  @State private siteVersion:Post=newPost('post');
  @State private conflictStatus:string='draft';
  @State private publishTime:number=0;
  @State private dirty:boolean=false;
  @State private draftMessage:string='';
  @State private uploadMessage:string='';
  @State private uploadMediaId:string='';
  @State private uploadRetryAvailable:boolean=false;
  @State private postOffset:number=0;
  @State private hasMore:boolean=false;
  private mainNav: MainNavigationCoordinator = new MainNavigationCoordinator();
  @State private cloudForStats:boolean=false;
  private cloudBack:(()=>boolean)|null=null;
  private readerBack:(()=>boolean)|null=null;
  @State private planCatalog: PlanTierSummary[] = catalogPlans('free_plan');
  @State private appPrefs: WordPressAppPrefs = defaultWordPressAppPrefs();
  @State private storageQuota: MediaStorageQuotaSummary = summarizeMediaStorage(0, 1024 * 1024 * 1024);
  @State private supportSubject: string = '';
  @State private supportMessage: string = '';
  @State private supportEmail: string = '';
  @State private notesList: NoteItem[] = [];
  private quickStart: QuickStartTracker = new QuickStartTracker();
  private fullCtrl: FullController | null = null;
  private postsPort: FullPostsPort | null = null;
  private mediaPort: FullMediaPort | null = null;
  private commentsPort: FullCommentsPort | null = null;
  private notificationsPort: FullNotificationsPort | null = null;
  private mySitePort: FullMySitePort | null = null;
  private adminPort: FullAdminPort | null = null;
  private readerPort: FullReaderPort | null = null;
  private jetpackPort: FullJetpackPort | null = null;
  @State private fullRevision: number = 0;
  @State private fullFeatureKey: string = '';
  @State private fullFeatureParams: string = '';
  @State private fullTab: string = 'mysite';
  private fullOrigin: string = 'welcome';
  private ensureFullPorts(): void {
    const controller = this.fullCtrl;
    if (controller === null || this.postsPort !== null) return;
    this.postsPort = createPostsPort(controller);
    this.mediaPort = createMediaPort(controller);
    this.commentsPort = createCommentsPort(controller);
    this.notificationsPort = createNotificationsPort(controller);
    this.mySitePort = createFullMySitePort(controller);
    this.adminPort = createFullAdminPort(controller);
    this.readerPort = createFullReaderPort(controller);
    this.jetpackPort = createFullJetpackPort(controller);
  }
  private syncFullScope(): void {
    if (this.fullCtrl === null || this.migrationCtrl === null) return;
    const scope: FullScope | null = this.migrationCtrl.state().selected;
    const unchanged = sameFullScope(this.fullCtrl.scope(), scope);
    this.fullCtrl.open(scope);
    const catalog = this.migrationCtrl.state().sites.data;
    if (scope && catalog && this.fullCtrl.isControlledLocal()) {
      for (const record of catalog) {
        if (!sameFullScope(scope, record)) continue;
        for (const key of ['posts', 'media', 'comments', 'mysite', 'admin', 'jetpack']) {
          this.fullCtrl.setWritable(scope, key, record.accessible && record.capability.pagesWrite);
        }
      }
    }
    if (unchanged) return;
    if (scope === null) {
      this.postsPort?.dispose();
      this.mediaPort?.dispose();
      this.commentsPort?.dispose();
      this.notificationsPort?.dispose();
      this.mySitePort?.dispose();
      this.adminPort?.dispose();
      this.readerPort?.dispose();
      this.jetpackPort?.dispose();
      this.postsPort = null;
      this.fullFeatureKey = '';
      this.fullFeatureParams = '';
      if (this.page === 'full-feature') this.page = 'full-shell';
    }
    this.ensureFullPorts();
    const sites = this.migrationCtrl.state().sites.data;
    if (this.mySitePort !== null) {
      this.mySitePort.setCreationDefaults('', '', '');
      if (sites !== null && scope !== null) {
        for (const site of sites) {
          if (sameFullScope(site, scope)) this.mySitePort.setCreationDefaults(site.design || '', site.purpose || '', site.host);
        }
      }
    }
    if (scope !== null) {
      this.postsPort?.open(scope); this.mediaPort?.open(scope);
      this.commentsPort?.open(scope); this.notificationsPort?.open(scope);
      this.mySitePort?.open(scope); this.adminPort?.open(scope);
      this.readerPort?.open(scope); this.jetpackPort?.open(scope);
    }
    this.fullRevision++;
  }
  private async createControlledSite(name: string, host: string, design: string, purpose: string): Promise<boolean> {
    if (this.migrationCtrl === null || this.fullCtrl === null ||
      (!this.fullCtrl.isControlledLocal() && !this.fullCtrl.isRemote()) ||
      (this.fullCtrl.scope() !== null && !this.fullCtrl.canAction('mysite', 'provisionSite'))) {
      this.error = 'Site provisioning requires a configured service.';
      this.getUIContext().getPromptAction().showToast({message:this.error});
      return false;
    }
    return this.migrationCtrl.registerLocalSite(name, host, design, purpose, this.fullCtrl.isRemote());
  }
  private async checkSiteDomain(host: string): Promise<string> {
    if (!this.migrationCtrl || !this.fullCtrl) return 'Domain availability requires a provisioning service.';
    const sites = this.migrationCtrl?.state().sites.data;
    if (!sites) return 'Refresh Site Picker and try again.';
    for (const site of sites) {
      if (site.host.toLowerCase() === host.trim().toLowerCase()) return 'This address is already in Site Picker.';
    }
    try {
      return await this.migrationCtrl.checkSiteAddress(host, this.fullCtrl.isRemote()) ? '' : 'This address is unavailable.';
    } catch (error) { return (error as Error).message || 'Address check failed. Try again.'; }
  }
  private fullScopeToken(revision: number): string {
    const scope = this.fullCtrl?.scope();
    return scope ? fullScopeKey(scope) : '';
  }
  private dashboardSummary(revision: number): string {
    return String(this.postsPort?.items().length || 0) + ' posts · ' +
      String(this.mediaPort?.items().length || 0) + ' media · ' +
      String(this.commentsPort?.items().length || 0) + ' comments';
  }
  private async likeFromNotice(articleId: string): Promise<boolean> {
    const port = this.postsPort;
    if (!port || !port.can('like') || !articleId) return false;
    const item = port.items().find((row: FullContentItem) => row.id === articleId);
    if (!item) return false;
    const next = JSON.parse(JSON.stringify(item)) as FullContentItem;
    next.liked = !item.liked;
    next.likeCount = Math.max(0, (item.likeCount || 0) + (next.liked ? 1 : -1));
    return port.put(next);
  }
  private async answerPrompt(title: string, body: string): Promise<boolean> {
    const port = this.postsPort;
    const scope = this.fullCtrl?.scope();
    if (!port || !scope || port.state().busy || port.state().load.phase === 'loading') return false;
    const draft = port.newDraft();
    draft.title = title;
    draft.body = body;
    if (!await port.save(draft, 'draft') || !sameFullScope(scope, this.fullCtrl?.scope() || null)) return false;
    this.openFeature('posts', draft.id);
    return true;
  }
  private openConnected(key: string): void {
    if (!Runtime.api || !Runtime.selected) return;
    if (key === 'posts') this.action(async () => { this.type = 'post'; await this.loadPosts(); });
    else if (key === 'media') this.action(async () => { this.mediaForPost = false; await this.loadMedia(); });
    else if (key === 'comments') this.action(() => this.loadComments());
    else this.page = 'dashboard';
  }
  private async openFullShell(): Promise<void> {
    this.error = '';
    try {
      if (this.migrationCtrl === null) {
        if (this.migrationOpening === null) {
          this.migrationOpening = (async (): Promise<void> => {
            const context = getContext(this) as common.UIAbilityContext;
            const controller = createMigration(context, (): void => {
              this.migrationRevision++;
              this.syncFullScope();
            });
            await controller.initialize();
            this.migrationCtrl = controller;
            this.migrationReady = true;
            this.migrationRevision++;
          })();
        }
        await this.migrationOpening;
      }
      if (this.fullCtrl === null) {
        this.fullCtrl = createFullController(getContext(this) as common.UIAbilityContext,
          (): void => { this.fullRevision++; });
      }
      this.ensureFullPorts();
      this.syncFullScope();
      this.page = 'full-shell';
    } catch (error) {
      this.error = (error as Error).message || 'Could not open My Site';
      this.page = 'full-shell';
    } finally { this.migrationOpening = null; }
  }
  private openFeature(key: string, params: string = ''): void {
    this.syncFullScope();
    if (!this.fullCtrl?.scope() && !(key === 'mysite' && params === 'create')) {
      this.getUIContext().getPromptAction().showToast({ message: 'Choose a site first' });
      this.openLegacy('sites');
      return;
    }
    this.fullFeatureKey = key;
    this.fullFeatureParams = params;
    if (key === 'posts' && this.postsPort !== null && !params) void this.postsPort.retry();
    this.page = 'full-feature';
  }
  private openLegacy(section: string): void { void this.openMigration(section); }
  private fullSiteName(): string {
    if (this.migrationCtrl === null) return '';
    const state = this.migrationCtrl.state();
    if (state.selected === null || state.sites.data === null) return '';
    for (const site of state.sites.data) if (site.localId === state.selected.localId) return site.name;
    return '';
  }  private fullSiteHost(): string {
    if (this.migrationCtrl === null) return '';
    const state = this.migrationCtrl.state();
    if (state.selected === null || state.sites.data === null) return '';
    for (const site of state.sites.data) if (site.localId === state.selected.localId) return site.host;
    return '';
  }  private openFullReader(): void { this.fullOrigin = 'full-shell'; this.page = 'reader'; }
  private openFullAccount(): void {
    this.fullOrigin = 'full-shell'; this.cloudForStats = false; this.page = 'cloud-account';
  }
  private fullModeLabel(): string {
    if (this.fullCtrl === null) return '';
    if (this.fullCtrl.isRemote()) return 'Connected service';
    if (this.fullCtrl.isControlledLocal()) return 'Local workspace · service actions are simulated';
    return 'Full service unavailable';
  }
  private migrationCtrl: MigrationController | null = null;
  private migrationOpening: Promise<void> | null = null;
  @State private migrationReady: boolean = false;
  private migrationOrigin: string = 'welcome';
  @State private migrationRevision: number = 0;
  @State private migrationInitialSection: string = 'sites';
  private async openMigration(section: string): Promise<void> {
    if (this.page !== 'migration') this.migrationOrigin = this.page;
    this.migrationInitialSection = section;
    this.error = '';
    this.page = 'migration';
    try {
      if (this.migrationCtrl === null) {
        if (this.migrationOpening === null) {
          this.migrationOpening = (async (): Promise<void> => {
            const context = getContext(this) as common.UIAbilityContext;
            const controller = createMigration(context, (): void => { this.migrationRevision++; this.syncFullScope(); });
            await controller.initialize();
            this.migrationCtrl = controller;
            this.migrationReady = true;
            this.migrationRevision++;
          })();
        }
        await this.migrationOpening;
      }
    } catch (error) {
      this.error = (error as Error).message || 'Could not open workspace.';
      this.migrationCtrl = null;
      this.migrationReady = false;
    } finally {
      this.migrationOpening = null;
    }
  }
  aboutToAppear():void {
    this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    Runtime.draftChanged=()=>this.draftMessage=Runtime.draftStatus;
    Runtime.uploadChanged=()=>{
      this.uploadMessage=Runtime.uploadStatus;this.uploadMediaId=Runtime.uploadMediaId;
      this.uploadRetryAvailable=Runtime.uploadRetryAvailable;
    };
    this.action(async()=>{
      await Runtime.ready;
      if(!Runtime.api){
        try{
          await Runtime.cloudReady;
          if(Runtime.cloud?.authentication.snapshot().phase==='authenticated'){
            this.siteName='WordPress.com';this.page='cloud-account';
          }
        }catch(error){this.error='Please sign in to WordPress.com again.';}
        return;
      }
      await Runtime.refreshSites();
      this.sites=Runtime.sites;
      if(!Runtime.selected)return;
      this.siteName=Runtime.selected.name;void this.openFullShell();Runtime.refreshUploadStatus();
      Runtime.processUploadQueue().catch((error:Error)=>Runtime.uploadFailed(error));
    });
  }
  private async action(work:()=>Promise<void>):Promise<void> {
    if(this.busy)return;this.busy=true;this.error='';this.notice='';
    try{await work();}catch(error){this.error=(error as Error).message || 'The request failed. Try again.';}finally{this.busy=false;}
  }
  private async login():Promise<void> {await Runtime.login({endpoint:this.address,username:this.username,password:this.password});this.password='';this.sites=Runtime.sites;this.siteName=Runtime.selected!.name;await this.openFullShell();}
  private async loadJetpack():Promise<void> {
    this.page = 'jetpack';
    this.jetpack = null;
    this.jetpack = jetpackConnection(await Runtime.siteRest('/jetpack/v4/connection/data'));
  }
  private async loadDomains():Promise<void> {
    const entering=this.page!=='domains';
    this.page='domains';
    this.domainState='loading';
    if(entering)this.domainQuery='';
    this.domains=[];
    try {
      const route=ACCOUNT_DOMAIN_DIRECTORY_ROUTE+'?no_wpcom=true&resolve_status=true';
      const domains=decodeAccountDomains(await Runtime.siteRest(route));
      if(this.page==='domains'){
        this.domains=domains;
        this.domainState=domains.length?'loaded':'empty';
      }
    }catch(error){
      if(this.page==='domains'){
        this.domainState='error';
        this.error=(error as Error).message || 'Could not load domains.';
      }
    }
  }
  private async openDomainDetails(domain:AccountDomain):Promise<void> {
    const url=domainDetailsUrl(domain);
    if(!url)return;
    if(domainNavigation(url,domain.domain,LEGACY_ACCOUNT_DOMAIN_DIRECTORY)==='external'){
      await this.openDomainBrowser(url);
      return;
    }
    this.selectedDomain=domain.domain;
    this.domainDetailsAddress=url;
    this.page='domain-details';
  }
  private async openDomainBrowser(url:string):Promise<void> {
    if(domainNavigation(url,this.selectedDomain,LEGACY_ACCOUNT_DOMAIN_DIRECTORY)==='blocked')return;
    const context=getContext(this) as common.UIAbilityContext;
    await context.startAbility({action:'ohos.want.action.viewData',uri:url});
  }
  private openDomainPurchase(proposal:DomainProposal):void {
    this.purchaseProposal=proposal;
    this.purchaseCart=null;
    this.purchaseError=false;
    this.page='domain-purchase';
  }
  private async loadDomainPurchaseSites():Promise<void> {
    this.purchaseSites=[];
    this.purchaseSitesFailed=false;
    this.page='domain-site-picker';
    try {
      const base=ACCOUNT_DOMAIN_DIRECTORY_ROUTE.slice(0,ACCOUNT_DOMAIN_DIRECTORY_ROUTE.lastIndexOf('/'));
      this.purchaseSites=domainPurchaseSites(await Runtime.siteRest(base+PURCHASE_SITES_ROUTE));
    } catch(error) {
      this.purchaseSitesFailed=true;
      this.error=(error as Error).message;
    }
  }
  private async submitDomainCart(site:DomainPurchaseSite|null):Promise<void> {
    const proposal=this.purchaseProposal;
    if(!proposal || this.purchaseCart)return;
    this.purchaseError=false;
    this.page='domain-purchase';
    try {
      const purchase=domainCartRequest(proposal,site);
      const base=ACCOUNT_DOMAIN_DIRECTORY_ROUTE.slice(0,ACCOUNT_DOMAIN_DIRECTORY_ROUTE.lastIndexOf('/'));
      this.purchaseCart=checkedDomainCart(await Runtime.siteRest(base+purchase.route,{
        method:'POST',headers:{'Content-Type':'application/json'},body:purchase.body,
      }),proposal,purchase);
      this.page='domain-checkout';
    }catch(error){
      this.purchaseError=true;
      this.error=(error as Error).message || 'Could not create the cart.';
    }
  }
  private requestCheckoutDocument(address:string):Promise<HttpReply> {
    const cart=this.purchaseCart;
    if(!cart || cart.checkoutUrl!==address)return Promise.reject(new Error('Checkout is closed'));
    const base=ACCOUNT_DOMAIN_DIRECTORY_ROUTE.slice(0,ACCOUNT_DOMAIN_DIRECTORY_ROUTE.lastIndexOf('/'));
    return Runtime.siteRest(base+'/domain-checkout?cart='+encodeURIComponent(cart.key)+'&url='+encodeURIComponent(address));
  }
  private async returnFromDomainCheckout(address:string):Promise<void> {
    const cart=this.purchaseCart;
    if(!cart || this.page!=='domain-checkout')return;
    const result=address?domainCheckoutReturn(address):null;
    if(address && !result)return;
    const outcome=result?.outcome??'canceled';
    const base=ACCOUNT_DOMAIN_DIRECTORY_ROUTE.slice(0,ACCOUNT_DOMAIN_DIRECTORY_ROUTE.lastIndexOf('/'));
    checkedCheckoutOutcome(await Runtime.siteRest(base+'/domain-checkout-result',{
      method:'POST',headers:{'Content-Type':'application/json'},
      body:JSON.stringify({cart:cart.key,domain:cart.domain,outcome:outcome,proof:result?.proof??''}),
    }),cart,outcome);
    this.purchaseCart=null;
    if(!result){
      this.purchaseError=true;
      this.error='Something went wrong while adding the domain to the cart. Make sure you are online and retry.';
      this.page='domain-purchase';
      return;
    }
    this.purchaseProposal=null;
    this.domainSearch?.cancel();
    this.domainSearch=null;
    await this.loadDomains();
    if(outcome==='completed')this.notice='Domain registration completed.';
  }
  private requestDomainDocument(address:string):Promise<HttpReply> {
    const base=ACCOUNT_DOMAIN_DIRECTORY_ROUTE.slice(0,ACCOUNT_DOMAIN_DIRECTORY_ROUTE.lastIndexOf('/'));
    return Runtime.siteRest(base+'/domain-details?url='+encodeURIComponent(address));
  }
  private openDomainSearch():void {
    this.proposalQuery='';
    this.proposalState='idle';
    this.domainProposals=[];
    const base=ACCOUNT_DOMAIN_DIRECTORY_ROUTE.slice(0,ACCOUNT_DOMAIN_DIRECTORY_ROUTE.lastIndexOf('/'));
    this.domainSearch=new DomainSearch((route:string)=>Runtime.siteRest(base+route), (result:DomainSearchResult):void=>{
      this.domainProposals=result.proposals;
      this.proposalState=result.state;
    });
    this.page='domain-search';
  }
  private async loadPosts(append:boolean=false, filter:number=this.pageFilter):Promise<void> {
    const next=append?this.postOffset+20:0;
    const status=this.type==='page'?PAGE_STATUS_FILTERS[filter]:'';
    const rows=(await Runtime.api!.posts(Runtime.selected!.id,this.type,next,status)).map(postModel);
    const merged=append?this.posts.concat(rows):rows;
    if(this.type==='page'&&filter===0){
      const hierarchy=pageHierarchy(merged);
      this.pageDepths=hierarchy.depths;
      this.posts=hierarchy.pages;
    }else{
      this.pageDepths={};
      this.posts=merged;
    }
    this.postOffset=next;
    this.localPageCopies=this.type==='page'&&filter===1?Runtime.localPageCopies():[];
    this.hasMore=rows.length===20;
    this.pageFilter=filter;
    this.page='posts';
  }
  private async changePageStatus(post:Post, restore:boolean):Promise<void> {
    const api=Runtime.api!,site=Runtime.selected!.id;
    // Confirm the selected revision before changing its page status.
    const current=postModel(await api.post(site,post.id));
    if(current.type!=='page'||current.status!==post.status||current.modified!==post.modified){
      await this.loadPosts();
      throw new Error('This page changed on the site. Review the updated list and try again.');
    }
    if(restore){
      await api.editPost(site,post.id,{post_status:'draft'});
    }else{
      const force=post.status==='trash'?'true':'false';
      const result=await Runtime.siteRest('/wp/v2/pages/'+encodeURIComponent(post.id)+'?force='+force,{method:'DELETE'});
      if(result.status<200||result.status>=300){
        throw new Error('Could not change this page (HTTP '+result.status+'). Refresh and try again.');
      }
    }
    await this.loadPosts(false,restore?1:this.pageFilter);
  }
  private confirmPageTrash(post:Post):void {
    const permanent=post.status==='trash';
    const label=permanent?'Delete permanently':'Move to Trash';
    AlertDialog.show({title:permanent?'Delete this page permanently?':'Move this page to Trash?',
      message:post.title || '(Untitled)',primaryButton:{value:'Cancel',action:()=>{}},
      secondaryButton:{value:label,action:()=>{this.action(()=>this.changePageStatus(post,false));}}});
  }
  private confirmScheduledPageDraft(post:Post):void {
    AlertDialog.show({title:'Move this scheduled page to drafts?',message:post.title || '(Untitled)',
      primaryButton:{value:'Cancel',action:()=>{}},
      secondaryButton:{value:'Move to draft',action:()=>{this.action(()=>this.changePageStatus(post,true));}}});
  }
  private async copyPage(post:Post):Promise<void> {
    const source=postModel(await Runtime.api!.post(Runtime.selected!.id,post.id));
    if(source.type!=='page'||(source.status!=='publish'&&source.status!=='draft')){
      throw new Error('This page can no longer be copied. Refresh the list and try again.');
    }
    const local=Runtime.localDraft(source);
    if(local){
      AlertDialog.show({title:'This page has unsaved changes',
        message:'Edit your local draft or copy the saved version from the site into a new draft.',
        primaryButton:{value:'Edit local draft',action:()=>{
          this.editing=local.post;this.dirty=true;this.page='editor';
        }},
        secondaryButton:{value:'Copy saved page',action:()=>{this.action(()=>this.createPageCopy(source));}}});
      return;
    }
    await this.createPageCopy(source);
  }
  private async createPageCopy(source:Post):Promise<void> {
    this.editing=copyPageDraft(source,util.generateRandomUUID(true));
    this.dirty=true;
    this.page='editor';
    Runtime.captureDraft(this.editing);
    await Runtime.flushDraft();
  }
  private async copyPageLink(post:Post):Promise<void> {
    if(!/^https?:\/\/[^\s]+$/.test(post.link))throw new Error('This page does not have a web link');
    await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN,post.link));
    this.notice='Page link copied';
  }
  private discardLocalCopy(post:Post):void {
    AlertDialog.show({title:'Delete this local page draft?',message:post.title||'(Untitled)',
      primaryButton:{value:'Cancel',action:()=>{}},
      secondaryButton:{value:'Delete draft',action:()=>{this.action(async()=>{
        await Runtime.clearDraft(draftKey(post),post.type);
        this.localPageCopies=Runtime.localPageCopies();
      });}}});
  }
  private async openPageParent(post:Post):Promise<void> {
    this.parentTarget=postModel(await Runtime.api!.post(Runtime.selected!.id,post.id));
    this.parentEditorTitle=this.parentTarget.title;
    this.parentChoice=this.parentTarget.parentId || '0';
    this.parentSearch='';
    await this.loadPageParents();
    this.page='page-parent';
  }
  private async loadPageParents(append:boolean=false):Promise<void> {
    const offset=append?this.parentOffset+20:0;
    const results=(await Runtime.api!.posts(Runtime.selected!.id,'page',offset,'publish',this.parentSearch)).map(postModel);
    const available=results.filter(post=>post.id!==this.parentTarget.id && post.parentId!==this.parentTarget.id);
    this.parentOptions=append?this.parentOptions.concat(available):available;
    this.parentOffset=offset;
    this.parentMore=results.length===20;
  }
  private async savePageParent():Promise<void> {
    const api=Runtime.api!,site=Runtime.selected!.id,target=this.parentTarget;
    const current=postModel(await api.post(site,target.id));
    if(current.status==='trash'||current.modified!==target.modified||current.parentId!==target.parentId){
      throw new Error('This page changed on the site. Reopen page settings and try again.');
    }
    const seen=new Set<string>([current.id]);
    let ancestor=this.parentChoice;
    while(ancestor&&ancestor!=='0'){
      if(seen.has(ancestor))throw new Error('This parent would create a page hierarchy cycle.');
      seen.add(ancestor);
      const node=postModel(await api.post(site,ancestor));
      if(node.type!=='page'||(ancestor===this.parentChoice&&node.status!=='publish')){
        throw new Error('Select a published page as the parent.');
      }
      ancestor=node.parentId || '0';
    }
    await api.editPost(site,current.id,{post_parent:Number(this.parentChoice)});
    await this.loadPosts();
  }
  private async loadComments(append:boolean=false):Promise<void> {
    const offset=append?this.commentOffset+20:0,items=(await Runtime.api!.comments(Runtime.selected!.id,offset,this.commentFilter)).map(commentModel);
    this.comments=append?this.comments.concat(items.filter(item=>!this.comments.some(old=>old.id===item.id))):items;this.commentOffset=offset;this.commentsMore=items.length===20;this.page='comments';
  }
  private async loadMedia(append:boolean=false):Promise<void> {
    const offset=append?this.mediaOffset+20:0,items=(await Runtime.api!.media(Runtime.selected!.id,offset,this.mediaFilter)).map(mediaModel);
    this.media=append?this.media.concat(items.filter(item=>!this.media.some(old=>old.id===item.id))):items;this.mediaOffset=offset;this.mediaMore=items.length===20;this.page='media';
  }
  private async openMedia(item:Media):Promise<void>{
    const media=mediaModel(await Runtime.api!.mediaItem(Runtime.selected!.id,item.id));
    this.selectedMedia=media;
    this.mediaAltText=await this.readImageAltText(media);
    this.savedMediaAltText=this.mediaAltText;
    this.mediaDirty=false;
    this.page='media-details';
  }
  private async readImageAltText(media:Media):Promise<string|null>{
    if(!media.mime.startsWith('image/'))return null;
    try {
      const reply=await Runtime.siteRest('/wp/v2/media/'+encodeURIComponent(media.id)+'?context=edit&_fields=alt_text');
      if(reply.status===200){
        const data=JSON.parse(reply.body) as Record<string,string>;
        if(typeof data['alt_text']==='string')return data['alt_text'];
      }
    } catch (_) {  }
    return null;
  }
  private openFileBatch():void {
    this.stagedMediaVersion=Runtime.mediaSelectionVersion();
    this.page='media-file-batch';
  }
  private closeFileBatch():void {
    this.stagedFiles=[];this.stagedFileNames=[];this.stagedMediaVersion=-1;
    this.page='media';
  }
  private async addFilesToBatch():Promise<void> {
    const context=this.getUIContext().getHostContext() as common.UIAbilityContext;
    const files=await pickMediaFiles(context);
    if(this.stagedMediaVersion!==Runtime.mediaSelectionVersion())throw new Error('The selected WordPress site changed');
    if(this.stagedFiles.length+files.length>MAX_UPLOAD_BATCH_SIZE)throw new Error('Choose up to '+MAX_UPLOAD_BATCH_SIZE+' files per upload');
    this.stagedFiles=this.stagedFiles.concat(files);
    this.stagedFileNames=this.stagedFiles.map(file=>file.name);
  }
  private removeFileFromBatch(index:number):void {
    this.stagedFiles.splice(index,1);
    this.stagedFileNames=this.stagedFiles.map(file=>file.name);
  }
  private async uploadFileBatch():Promise<void> {
    if(!await Runtime.queuePickedMedia(this.stagedFiles,this.stagedMediaVersion))return;
    this.closeFileBatch();
    await Runtime.processUploadQueue();
    await this.loadMedia();
  }
  private async insertMedia(item:Media):Promise<void>{
    const media=mediaModel(await Runtime.api!.mediaItem(Runtime.selected!.id,item.id));
    const altText=await this.readImageAltText(media);
    if(altText!==null)media.altText=altText;
    this.mediaToInsert=media;
    this.mediaForPost=false;
    this.page='block-editor';
  }
  private async saveMedia():Promise<void>{
    const media=this.selectedMedia;
    const alt=this.mediaAltText;
    if(alt!==null&&alt!==this.savedMediaAltText){
      const reply=await Runtime.siteRest('/wp/v2/media/'+encodeURIComponent(media.id),{
        method:'POST',body:JSON.stringify({title:media.title,caption:media.caption,description:media.description,alt_text:alt})
      });
      if(reply.status<200||reply.status>=300)throw new Error('Could not save media metadata (HTTP '+reply.status+')');
      const updated=JSON.parse(reply.body) as Record<string,string>;
      if(typeof updated['alt_text']!=='string')throw new Error('The site did not return the updated alternative text');
      this.savedMediaAltText=updated['alt_text'];
      this.mediaAltText=updated['alt_text'];
    } else {
      await Runtime.api!.editPost(Runtime.selected!.id,media.id,mediaUpdate(media));
    }
    this.selectedMedia=mediaModel(await Runtime.api!.mediaItem(Runtime.selected!.id,media.id));
    this.mediaDirty=false;
  }
  private leaveMedia():void {
    if(!this.mediaDirty){this.action(()=>this.loadMedia());return;}
    AlertDialog.show({title:'Discard media changes?',message:'Your changes to this media item have not been saved.',primaryButton:{value:'Keep editing',action:()=>{}},secondaryButton:{value:'Discard changes',action:()=>this.action(()=>this.loadMedia())}});
  }
  private async moderate(comment:Comment,status:string):Promise<void> {await Runtime.api!.editComment(Runtime.selected!.id,comment.id,{status});await this.loadComments();}
  private async openComment(comment:Comment,reply:boolean):Promise<void> {this.commentTarget=commentModel(await Runtime.api!.comment(Runtime.selected!.id,comment.id));this.replying=reply;this.commentText=reply?'':this.commentTarget.content;this.page='comment-editor';}
  private async saveComment():Promise<void> {
    if(!this.commentText.trim())throw new Error('Enter a comment');
    if(this.replying)await Runtime.api!.createComment(Runtime.selected!.id,this.commentTarget.postId,{content:this.commentText,comment_parent:this.commentTarget.id});
    else await Runtime.api!.editComment(Runtime.selected!.id,this.commentTarget.id,{content:this.commentText});
    this.commentText='';await this.loadComments();
  }
  private leaveComment():void {AlertDialog.show({title:'Leave this comment?',message:'Unsaved comment changes will be discarded.',primaryButton:{value:'Keep editing',action:()=>{}},secondaryButton:{value:'Discard changes',action:()=>{this.commentText='';this.page='comments';}}});}
  private async save(status:string):Promise<void> {
    await Runtime.flushDraft();const previousId=this.editing.id,previousKey=draftKey(this.editing);
    if(previousId){const remote=postModel(await Runtime.api!.post(Runtime.selected!.id,previousId));if(postChangedOnSite(this.editing,remote)){this.siteVersion=remote;this.conflictStatus=status;this.page='conflict';return;}}
    const content=postContent(this.editing,status);
    if(this.editing.id)await Runtime.api!.editPost(Runtime.selected!.id,this.editing.id,content);
    else this.editing.id=await Runtime.api!.createPost(Runtime.selected!.id,content);
    await Runtime.clearDraft(previousKey,this.editing.type);this.editing.localDraftKey=undefined;this.dirty=false;
    const filter=this.editing.type==='page'?(status==='draft'?1:status==='future'?2:0):0;
    await this.loadPosts(false,filter);
  }
  private openSchedule():void {
    this.publishTime=this.editing.scheduledAt&&this.editing.scheduledAt>Date.now()?this.editing.scheduledAt:
      Math.ceil((Date.now()+5*60_000)/60_000)*60_000;
    this.page='publish-schedule';
  }
  private setPublishDay(day:Date):void {
    const time=new Date(this.publishTime);
    this.publishTime=new Date(day.getFullYear(),day.getMonth(),day.getDate(),time.getHours(),time.getMinutes()).getTime();
  }
  private setPublishHour(hour:number,minute:number):void {
    const day=new Date(this.publishTime);
    this.publishTime=new Date(day.getFullYear(),day.getMonth(),day.getDate(),hour,minute).getTime();
  }
  private async schedulePost():Promise<void> {
    if(this.publishTime-Date.now()<60_000)throw new Error('Choose a publish time at least one minute in the future.');
    this.editing.scheduledAt=this.publishTime;
    this.dirty=true;
    Runtime.captureDraft(this.editing);
    await this.save('future');
  }
  private edit(post:Post):void {
    const saved=Runtime.localDraft(post);post.siteRevision=postRevision(post);this.editing=post;this.dirty=false;this.page='editor';
    if(saved)AlertDialog.show({title:'Restore your local draft?',message:postChangedOnSite(saved.post,post)?'The site version changed since this draft was saved. Restoring keeps your text; publishing requires resolving the newer site version.':'An unfinished local draft is available.',primaryButton:{value:'Use site version',action:()=>{this.action(()=>this.useSiteVersion());}},secondaryButton:{value:'Restore draft',action:()=>{this.editing=saved.post;this.dirty=true;Runtime.captureDraft(this.editing);}}});
  }
  private async useSiteVersion():Promise<void> {
    if(this.editing.id){
      const remote=postModel(await Runtime.api!.post(Runtime.selected!.id,this.editing.id));
      await Runtime.clearDraft(this.editing.id,this.editing.type);
      remote.siteRevision=postRevision(remote);
      this.editing=remote;
    }else{
      await Runtime.clearDraft(draftKey(this.editing),this.editing.type);
    }
    this.dirty=false;this.draftMessage='';this.page='editor';
  }
  private async keepLocalVersion():Promise<void> {
    this.editing.modified=this.siteVersion.modified;
    this.editing.siteRevision=postRevision(this.siteVersion);
    Runtime.captureDraft(this.editing);this.page='editor';await this.save(this.conflictStatus);
  }
  private leaveEditor():void {
    if(this.dirty)AlertDialog.show({title:'Leave the editor?',message:'Your changes are saved on this device. You can restore them when you return.',primaryButton:{value:'Keep editing',action:()=>{}},secondaryButton:{value:'Save and leave',action:()=>{this.action(async()=>{await Runtime.flushDraft();if(this.type==='page'&&this.pageFilter===1)this.localPageCopies=Runtime.localPageCopies();this.dirty=false;this.page='posts';});}}});
    else this.page='posts';
  }
  onBackPress():boolean {
    if(this.page==='captured-help'){this.page=this.helpOrigin;return true;}
    if(this.page==='welcome')return this.welcomeBack?this.welcomeBack():false;
    if(this.page==='migration'){this.page=this.migrationOrigin;this.syncFullScope();return true;} if(this.page==='full-feature'){this.page='full-shell';return true;} if(this.page==='full-shell'){this.page='welcome';return true;}
    if(this.page==='login'){this.page='welcome';return true;}
    if(this.page==='reader'){if(this.readerBack&&this.readerBack())return true;this.readerBack=null;this.page=this.fullOrigin==='full-shell'?'full-shell':Runtime.api?'dashboard':'login';return true;}if(this.page==='cloud-account'){if(this.cloudBack&&this.cloudBack())return true;this.cloudBack=null;this.siteName=Runtime.selected?.name||'WordPress';this.page=this.fullOrigin==='full-shell'?'full-shell':Runtime.api?'dashboard':'login';return true;}if(this.page==='domain-checkout'){this.action(()=>this.returnFromDomainCheckout(''));return true;}if(this.page==='domain-site-picker'){this.page='domain-purchase';return true;}if(this.page==='domain-purchase'){if(!this.busy){this.purchaseProposal=null;this.page='domain-search';}return true;}if(this.page==='domain-details'){this.page='domains';return true;}if(this.page==='domain-search'){this.domainSearch?.cancel();this.domainSearch=null;this.page='domains';return true;}if(this.page==='media-file-batch'){if(!this.busy)this.closeFileBatch();return true;}if(this.page==='media' && this.mediaForPost){this.mediaForPost=false;this.page='editor';return true;}if(this.page==='media-details'){this.leaveMedia();return true;}if(this.page==='block-editor'){this.action(()=>this.closeBlockEditor());return true;}if(this.page==='comment-editor'){this.leaveComment();return true;}if(this.page==='conflict'||this.page==='publish-schedule'){this.page='editor';return true;}if(this.page==='editor'){this.leaveEditor();return true;}if(this.page==='page-parent'){this.page='posts';return true;}if(this.page!=='dashboard'&&this.page!=='login'){this.page=this.siteName?'dashboard':'login';return true;}return false;}
  @Builder domainDirectory() {
    Scroll(this.pageScroller) {
      Column({space:12}) {
        Text('Domains').id('domain-directory-title').fontSize(22)
        if(this.domainState==='loading'){
          LoadingProgress().id('domain-directory-loading').width(36).height(36)
        }else if(this.domainState==='error'){
          if(LEGACY_ACCOUNT_DOMAIN_DIRECTORY){
            Text('Could not load domains').id('domain-directory-error')
          }else{
            Button('Retry').id('domain-directory-retry').enabled(!this.busy).onClick(()=>this.action(()=>this.loadDomains()))
          }
        }else{
          if(this.domainState==='empty'){
            Text('No domains found').id('domain-directory-empty')
          }else{
            TextInput({text:this.domainQuery,placeholder:'Search domains'}).id('domain-directory-filter')
              .onChange((value:string)=>this.domainQuery=value)
            if(this.domainQuery){Button('Clear search').id('domain-directory-clear').onClick(()=>this.domainQuery='')}
            if(!filterAccountDomains(this.domains,this.domainQuery,LEGACY_ACCOUNT_DOMAIN_DIRECTORY).length){Text('No matching domains').id('domain-directory-no-match')}
            ForEach(filterAccountDomains(this.domains,this.domainQuery,LEGACY_ACCOUNT_DOMAIN_DIRECTORY),(domain:AccountDomain)=>{
              Column({space:4}){
                if(domainDetailsUrl(domain)){
                  Button(domain.domain).id('domain-details-open-'+domain.domain).enabled(!this.busy)
                    .onClick(()=>this.action(()=>this.openDomainDetails(domain)))
                }else{Text(domain.domain).fontWeight(FontWeight.Medium)}
                if(domain.blogName){Text(domain.blogName)}
                if(domain.status){Text(domain.status)}
                if(domain.expiry){Text(new Date(domain.expiry).toLocaleDateString())}
              }.id('domain-entry-'+domain.domain).alignItems(HorizontalAlign.Start).width('100%')
            },(domain:AccountDomain,index:number)=>domain.domain+':'+index)
          }
          Button(this.domainState==='empty'?'Find a domain':'Add a domain').id('domain-directory-add')
            .onClick(()=>{if(!LEGACY_ACCOUNT_DOMAIN_DIRECTORY)this.openDomainSearch();})
          if(!LEGACY_ACCOUNT_DOMAIN_DIRECTORY){
            Button('Refresh').id('domain-directory-refresh').enabled(!this.busy).onClick(()=>this.action(()=>this.loadDomains()))
          }
        }
      }.width('100%').padding({bottom:24})
    }.width('100%').height('100%').align(Alignment.TopStart)
  }
  @Builder
  private baselineShell() {
    Column({space:12}) {
      Row() {
        Text(this.page==='login'?'WordPress':this.siteName).fontSize(24).fontWeight(FontWeight.Bold).layoutWeight(1)
        if(this.page==='login'){Button('? Help').id('wp-login-help').onClick(()=>this.showCapturedHelp())}
        if(this.page!=='login'&&this.page!=='dashboard'){Button('Back').id('page-back').onClick(()=>{this.onBackPress();}).enabled(!this.busy)}
      }.width('100%')
      if(this.busy){Progress({value:30,total:100,type:ProgressType.Linear}).width('100%')}
      if(this.error){Text(this.error).fontColor('#b32d2e').width('100%').id('error')}
      if(this.notice){Text(this.notice).width('100%').id('notice')}
      if(this.page==='block-editor'){
        BlockEditor({onFlushReady:(flush:()=>Promise<void>):void=>{this.flushBlockEditor=flush;},content:this.editing.content,mediaToInsert:this.mediaToInsert,onMediaInserted:()=>{this.mediaToInsert=null;},onContent:(value:string)=>{if(value!==this.editing.content){this.editing.content=value;this.dirty=true;Runtime.captureDraft(this.editing);}},onFailure:(message:string):void=>{this.error=message;}}).layoutWeight(1)
        Button('Done').id('block-editor-done').enabled(!this.busy).onClick(()=>this.action(()=>this.closeBlockEditor()))
      }else if(this.page==='domain-checkout' && this.purchaseCart){
        DomainDetails({address:this.purchaseCart.checkoutUrl,checkout:true,
          requestDocument:(url:string)=>this.requestCheckoutDocument(url),
          onCheckoutReturn:(url:string):void=>{this.action(()=>this.returnFromDomainCheckout(url));}}).layoutWeight(1)
      }else if(this.page==='domain-details'){
        DomainDetails({address:this.domainDetailsAddress,domain:this.selectedDomain,legacySameHost:LEGACY_ACCOUNT_DOMAIN_DIRECTORY,
          requestDocument:(url:string)=>this.requestDomainDocument(url),
          onExternal:(url:string):void=>{this.action(()=>this.openDomainBrowser(url));}}).layoutWeight(1)
      }else if(this.page==='cloud-account'){
        CloudAccountPanel({preferredSiteURL:Runtime.selected?.url||'',openStats:this.cloudForStats,
          onOpenReader:()=>{this.page='reader';},
          onSharePost:async(request:StatsLatestPostShare):Promise<void>=>{await shareStatsPost(getContext(this) as common.UIAbilityContext,request);},
          onBackReady:(handler:()=>boolean):void=>{this.cloudBack=handler;}}).layoutWeight(1).width('100%')
      }else if(this.page==='reader'){
        ReaderFeedPanel({onBackReady:(handler:()=>boolean):void=>{this.readerBack=handler;},onSignIn:()=>{this.cloudForStats=false;this.page='cloud-account';}}).layoutWeight(1).width('100%')
      }else if(this.page==='domains'){
        if(LEGACY_ACCOUNT_DOMAIN_DIRECTORY){
          Column(){this.domainDirectory()}.layoutWeight(1).width('100%')
        }else{
          Refresh({refreshing:this.domainRefreshing}){
            this.domainDirectory()
          }.id('domain-directory-gesture').layoutWeight(1).width('100%')
            .pullToRefresh(this.domainState==='error' && !this.busy)
            .onRefreshing(()=>{
              this.action(async()=>{
                this.domainRefreshing=true;
                try{await this.loadDomains();}finally{this.domainRefreshing=false;}
              });
            })
        }
      }else{Scroll(this.pageScroller) {
        Column({space:12}) {
          if(this.page==='login') {
            Button('Reader').id('guest-reader').onClick(()=>{this.fullOrigin='login';this.page='reader';})
            Button('Continue with WordPress.com').id('cloud-account-entry').enabled(!this.busy).onClick(()=>{
              this.fullOrigin='login';this.cloudForStats=false;this.siteName='WordPress.com';this.page='cloud-account';
            })
            Button('Open workspace').id('login-workspace-entry').onClick(()=>{void this.openMigration('sites');})
            Button('Open My Site').id('wp-open-mysite').onClick(()=>{
              this.siteName='Primary Blog';this.page='dashboard';
            })
            Text('Log in to a self-hosted site').fontSize(20)
            TextInput({text:this.address,placeholder:'Site address'}).id('site-address').onChange((v:string)=>this.address=v)
            TextInput({text:this.username,placeholder:'Username'}).id('username').onChange((v:string)=>this.username=v)
            TextInput({text:this.password,placeholder:'Password'}).type(InputType.Password).id('password').onChange((v:string)=>this.password=v)
            Button('Log in').id('login').enabled(!this.busy).onClick(()=>this.action(()=>this.login()))
          } else if(this.page==='dashboard') {
            Row({space:10}){
              Column({space:2}){
                Text(this.siteName||'Primary Blog').fontSize(17).fontWeight(FontWeight.Bold)
                Text('primary.wordpress.com').fontSize(12).fontColor('#50575E')
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Button('Switch Site').id('wp-site-picker-entry').height(32).onClick(()=>{void this.openMigration('sites');})
            }.width('100%').padding(12).backgroundColor('#F0F6FC').borderRadius(8)
            ForEach(this.sites,(site:Site)=>{Button(site.name).onClick(()=>{Runtime.select(site);this.siteName=site.name;})},(site:Site)=>site.endpoint+':'+site.id)
            Button('Workspace').id('wp-dashboard-workspace').onClick(()=>{void this.openMigration('sites');})
            Button('Posts').id('posts').onClick(()=>this.action(async()=>{this.type='post';await this.loadPosts();}))
            Button('Pages').id('wp-pages-entry').onClick(()=>{void this.openMigration('pages');})
            if(Runtime.api&&Runtime.selected){
              Button('Site page editor').id('site-page-editor').onClick(()=>this.action(async()=>{this.type='page';await this.loadPosts(false,0);}))
            }
            Button('Stats').id('wp-new-stats-entry').onClick(()=>{void this.openMigration('stats');})
            Button('Help & Support').id('wp-get-help-entry').onClick(()=>{void this.openMigration('support');})
            Button('Comments').id('comments').onClick(()=>this.action(()=>this.loadComments()))
            Button('Media').id('media').onClick(()=>this.action(async()=>{this.mediaForPost=false;await this.loadMedia();}))
            if (JETPACK_REST_CONNECTION) {
              Button('Jetpack connection').id('jetpack-connection').enabled(!this.busy).onClick(()=>this.action(()=>this.loadJetpack()))
            }
            if (ACCOUNT_DOMAIN_DIRECTORY_ROUTE) {
              Button('Domains').id('account-domains').enabled(!this.busy).onClick(()=>{void this.openMigration('domains');})
            }
            Button('WordPress.com account').id('dashboard-cloud-account-entry').onClick(()=>{
              this.fullOrigin='dashboard';this.cloudForStats=false;this.siteName='WordPress.com';this.page='cloud-account';
            })
            Button('Stats').id('mysite-stats').onClick(()=>{
              this.cloudForStats=true;this.siteName='WordPress.com';this.page='cloud-account';
            })
            Button('Plans').id('mysite-plans').onClick(()=>{
              this.planCatalog = catalogPlans('free_plan');
              this.page = 'plans';
            })
            Button('App settings').id('mysite-prefs').onClick(()=>{
              this.storageQuota = summarizeMediaStorage(this.media.length * 1024 * 256, 1024 * 1024 * 1024);
              this.page = 'prefs';
            })
            Button('Help & Support').id('mysite-support').onClick(()=>{
              this.page = 'support';
            })
            Button('Reader').id('mysite-reader').onClick(()=>{
              this.fullOrigin='dashboard';this.page = 'reader';
            })
            Button('Notifications').id('mysite-notifications').onClick(()=>{
              this.notesList = filterNotes([{ noteId: 'n1', type: 'comment', title: 'New comment', body: 'Activity notifications appear here when connected.', read: false, timestampMs: Date.now() }], 'all');
              this.page = 'notifications';
            })
            Button('Log out of site').id('logout').onClick(()=>this.action(async()=>{await Runtime.logout();this.posts=[];this.localPageCopies=[];this.comments=[];this.media=[];this.sites=[];this.editing=newPost('post');this.password='';this.page='login';}))
          } else if(this.page==='plans') {
            Text('Plans').id('plans-title').fontSize(22)
            ForEach(this.planCatalog, (plan: PlanTierSummary) => {
              Column({space:4}) {
                Text(plan.name + (plan.isCurrent ? ' (Current)' : '')).fontWeight(FontWeight.Medium)
                Text(plan.tagline).fontSize(13)
              }.width('100%').id('plan-tier-' + plan.slug)
            }, (plan: PlanTierSummary) => plan.slug)
          } else if(this.page==='prefs') {
            Text('App settings').id('prefs-title').fontSize(22)
            Button('Contact support').id('prefs-contact-support').onClick(()=>{void this.openMigration('support');})
            Button('Help center').id('prefs-help-center').onClick(()=>{void this.openMigration('faq');})
            Button('Application logs').id('prefs-application-logs').onClick(()=>{void this.openMigration('logs');})
            Text('Media storage: ' + this.storageQuota.formattedSummary).id('prefs-storage-summary')
            Row({space:8}) {
              Toggle({ type: ToggleType.Switch, isOn: this.appPrefs.gutenbergDefaultForNewPosts }).id('prefs-gutenberg-toggle')
                .onChange((val: boolean) => { this.appPrefs.gutenbergDefaultForNewPosts = val; this.appPrefs = validateAppPrefs(this.appPrefs); })
              Text('Use block editor for new posts')
            }
            Row({space:8}) {
              Toggle({ type: ToggleType.Switch, isOn: this.appPrefs.stripImageLocation }).id('prefs-strip-exif-toggle')
                .onChange((val: boolean) => { this.appPrefs.stripImageLocation = val; this.appPrefs = validateAppPrefs(this.appPrefs); })
              Text('Remove location from uploaded images')
            }
            Button('Save preferences').id('prefs-save').onClick(() => {
              this.appPrefs = validateAppPrefs(this.appPrefs);
              fluxCDispatcher.dispatch({ domain: 'SITE', type: 'SAVE_APP_PREFS', payloadJson: JSON.stringify(this.appPrefs), timestampMs: Date.now() });
              this.notice = 'Preferences saved';
            })
          } else if(this.page==='support') {
            Text('Help & Support').id('support-title').fontSize(22)
            TextInput({ text: this.supportEmail, placeholder: 'Contact email' }).id('support-email').onChange((v: string) => this.supportEmail = v)
            TextInput({ text: this.supportSubject, placeholder: 'Subject' }).id('support-subject').onChange((v: string) => this.supportSubject = v)
            TextArea({ text: this.supportMessage, placeholder: 'Describe your issue' }).height(120).id('support-message').onChange((v: string) => this.supportMessage = v)
            Button('Prepare support ticket').id('support-submit').onClick(() => this.action(async () => {
              const ticket = buildSupportTicket(this.supportSubject, this.supportMessage, this.supportEmail, Runtime.selected?.url || '', ['password=secret123']);
              this.notice = 'Support ticket prepared (' + ticket.subject + ')';
            }))
          } else if(this.page==='notifications') {
            Text('Notifications').id('notifications-title').fontSize(22)
            ForEach(this.notesList, (note: NoteItem) => {
              Column({space:2}) {
                Text(note.title).fontWeight(FontWeight.Medium)
                Text(note.body).fontSize(13)
              }.width('100%')
            }, (note: NoteItem) => note.noteId)
          } else if(this.page==='jetpack') {
            if(this.jetpack){
              Text(!this.jetpack.available ? 'Jetpack is unavailable on this site' : this.jetpack.connected ? 'Connected to WordPress.com' : 'Not connected to WordPress.com').id('jetpack-status')
              if(this.jetpack.account){Text(this.jetpack.account).id('jetpack-account')}
              if(this.jetpack.owner){Text('Connection owner').id('jetpack-owner')}
            }
            Button('Refresh connection').id('jetpack-refresh').enabled(!this.busy).onClick(()=>this.action(()=>this.loadJetpack()))
          } else if(this.page==='domain-search') {
            Text('Find a domain').id('domain-search-title').fontSize(22)
            TextInput({text:this.proposalQuery,placeholder:'Search for a domain'}).id('domain-suggestion-query')
              .onChange((value:string)=>{this.proposalQuery=value;this.domainSearch?.setQuery(value);})
            if(this.proposalState==='loading'){
              LoadingProgress().id('domain-suggestion-loading').width(36).height(36)
            }else if(this.proposalState==='error'){
              Text('Could not load domain suggestions').id('domain-suggestion-error')
              Button('Retry').id('domain-suggestion-retry').onClick(()=>this.domainSearch?.retry())
            }else if(this.proposalState==='loaded'){
              if(!this.domainProposals.length){Text('No domains found').id('domain-suggestion-empty')}
              ForEach(this.domainProposals,(proposal:DomainProposal)=>{
                Column({space:4}){
                  Text(proposal.domain).fontWeight(FontWeight.Medium)
                  if(proposal.salePrice){Text(proposal.salePrice)}
                  if(proposal.price){Text(proposal.price).decoration({type:proposal.salePrice?TextDecorationType.LineThrough:TextDecorationType.None})}
                }.id('domain-suggestion-'+proposal.domain).alignItems(HorizontalAlign.Start).width('100%')
                  .onClick(()=>this.openDomainPurchase(proposal))
              },(proposal:DomainProposal,index:number)=>proposal.domain+':'+index)
            }
          } else if(this.page==='domain-purchase' && this.purchaseProposal) {
            Text(this.purchaseProposal.domain).id('domain-purchase-title').fontSize(22)
            if(this.purchaseError){
              Button('OK').id('domain-cart-error-dismiss').enabled(!this.busy).onClick(()=>{this.error='';this.purchaseError=false;})
            }else{
              Button('Get this domain').id('domain-cart-new').enabled(!this.busy).onClick(()=>this.action(()=>this.submitDomainCart(null)))
              Button('Choose a site').id('domain-cart-existing').enabled(!this.busy).onClick(()=>this.action(()=>this.loadDomainPurchaseSites()))
            }
          } else if(this.page==='domain-site-picker') {
            Text('Choose a site').id('domain-cart-site-title').fontSize(22)
            if(this.purchaseSitesFailed){
              Button('Retry').id('domain-cart-site-retry').onClick(()=>this.action(()=>this.loadDomainPurchaseSites()))
            }else if(!this.busy && !this.purchaseSites.length){
              Text('No sites available for this domain.').id('domain-cart-site-empty')
            }
            ForEach(this.purchaseSites,(site:DomainPurchaseSite)=>{
              Button(site.name).id('domain-cart-site-'+site.id).enabled(!this.busy).onClick(()=>this.action(()=>this.submitDomainCart(site)))
            },(site:DomainPurchaseSite)=>String(site.id))
          } else if(this.page==='posts') {
            if(this.type==='page'){
              Select([{value:'Published'},{value:'Drafts'},{value:'Scheduled'},{value:'Trash'}])
                .id('page-status-filter').selected(this.pageFilter).value(PAGE_STATUS_LABELS[this.pageFilter])
                .enabled(!this.busy).onSelect((index:number)=>this.action(()=>this.loadPosts(false,index)))
            }
            Row({space:12}){Button('New '+this.type).id('new-post').onClick(()=>this.edit(newPost(this.type)));Button('Refresh').id('refresh-posts').onClick(()=>this.action(()=>this.loadPosts()))}
            if(!this.posts.length&&!this.localPageCopies.length){Text('No '+(this.type==='post'?'posts':'pages')+' found')}
            ForEach(this.localPageCopies,(post:Post)=>{
              Column({space:4}){
                Text(post.title || '(Untitled)').fontSize(19).id('local-page-title-'+draftKey(post))
                Text('On this device').fontColor('#666666')
                Button('Edit').id('edit-local-page-'+draftKey(post)).onClick(()=>{this.editing=post;this.dirty=true;this.page='editor';})
                Button('Delete draft').id('delete-local-page-'+draftKey(post)).enabled(!this.busy)
                  .onClick(()=>this.discardLocalCopy(post))
              }.padding(12).width('100%').backgroundColor('#f0f0f0')
            },(post:Post)=>draftKey(post))
            ForEach(this.posts,(post:Post)=>{
              Column({space:4}) {
                Text(post.title || '(Untitled)').fontSize(19).id('post-title-'+post.id)
                Text(post.status).fontColor('#666666').id('post-status-'+post.id)
                if(this.type==='page'&&post.status==='trash'){
                  Button('Move to draft').id('page-restore-'+post.id).enabled(!this.busy)
                    .onClick(()=>this.action(()=>this.changePageStatus(post,true)))
                }else{
                  Button('Edit').id('edit-post-'+post.id)
                    .onClick(()=>this.action(async()=>this.edit(postModel(await Runtime.api!.post(Runtime.selected!.id,post.id)))))
                }
                if(this.type==='page'){
                  if(post.status==='publish'||post.status==='draft'){
                    Button('Copy page').id('page-copy-'+post.id).enabled(!this.busy)
                      .onClick(()=>this.action(()=>this.copyPage(post)))
                  }
                  if(post.status!=='trash'&&post.link){
                    Button('Copy link').id('page-copy-link-'+post.id).enabled(!this.busy)
                      .onClick(()=>this.action(()=>this.copyPageLink(post)))
                  }
                  if(post.status==='future'){
                    Button('Move to draft').id('page-draft-'+post.id).enabled(!this.busy)
                      .onClick(()=>this.confirmScheduledPageDraft(post))
                  }
                  Button(post.status==='trash'?'Delete permanently':'Move to Trash').id('page-trash-'+post.id)
                    .enabled(!this.busy).onClick(()=>this.confirmPageTrash(post))
                  if(post.status!=='trash'){
                    Button('Set parent page').id('page-parent-'+post.id).enabled(!this.busy)
                      .onClick(()=>this.action(()=>this.openPageParent(post)))
                  }
                }
              }.padding({top:12,right:12,bottom:12,left:12+Math.min(this.pageDepths[post.id]||0,6)*16})
                .width('100%').backgroundColor('#f0f0f0')
            },(post:Post)=>post.id+post.modified+post.status+String(this.pageDepths[post.id]||0))
            if(this.hasMore){Button('Load more').onClick(()=>this.action(()=>this.loadPosts(true)))}
          } else if(this.page==='page-parent') {
            Text('Parent page for '+(this.parentEditorTitle||'(Untitled)')).fontSize(20)
            TextInput({text:this.parentSearch,placeholder:'Search published pages'}).id('page-parent-search')
              .onChange((value:string)=>this.parentSearch=value).onSubmit(()=>this.action(()=>this.loadPageParents()))
            Button('Search').id('page-parent-search-submit').enabled(!this.busy)
              .onClick(()=>this.action(()=>this.loadPageParents()))
            Button(this.parentChoice==='0'?'Top level (selected)':'Top level').id('page-parent-choice-0')
              .onClick(()=>this.parentChoice='0')
            ForEach(this.parentOptions,(post:Post)=>{
              Button((post.title||'(Untitled)')+(this.parentChoice===post.id?' (selected)':''))
                .id('page-parent-choice-'+post.id).onClick(()=>this.parentChoice=post.id)
            },(post:Post)=>post.id+String(this.parentChoice===post.id))
            if(this.parentMore){Button('Load more').id('page-parent-more').onClick(()=>this.action(()=>this.loadPageParents(true)))}
            Button('Save parent').id('page-parent-save').enabled(!this.busy&&this.parentChoice!==(this.parentTarget.parentId||'0'))
              .onClick(()=>this.action(()=>this.savePageParent()))
          } else if(this.page==='editor') {
            if(this.draftMessage){Text(this.draftMessage).id('local-draft-status')}
            TextInput({text:this.editing.title,placeholder:'Title'}).id('post-title').onChange((v:string)=>{if(v!==this.editing.title){this.editing.title=v;this.dirty=true;Runtime.captureDraft(this.editing);}})
            Row({space:8}){
              Button(this.editing.status==='future'?'Reschedule':'Schedule').id('publish-schedule-open')
                .enabled(!this.busy).onClick(()=>this.openSchedule())
              if(this.editing.scheduledAt){Text(new Date(this.editing.scheduledAt).toLocaleString()).id('post-publish-time')}
            }.width('100%')
            Button('Visual editor').id('open-block-editor').onClick(()=>this.page='block-editor')
            Button('Insert media').id('insert-media').onClick(()=>this.action(async()=>{await Runtime.flushDraft();this.mediaForPost=true;this.mediaQuery='';await this.loadMedia();}))
            Text('HTML').fontSize(16)
            TextArea({text:this.editing.content,placeholder:'Write your content'}).height(320).id('post-content').onChange((v:string)=>{if(v!==this.editing.content){this.editing.content=v;this.dirty=true;Runtime.captureDraft(this.editing);}})
            TextArea({text:this.editing.excerpt,placeholder:'Excerpt'}).height(90).onChange((v:string)=>{if(v!==this.editing.excerpt){this.editing.excerpt=v;this.dirty=true;Runtime.captureDraft(this.editing);}})
            Button('Save draft').id('save-draft').enabled(!this.busy).onClick(()=>this.action(()=>this.save('draft')))
            Button(this.editing.status==='publish'?'Update':this.editing.status==='future'?'Publish now':'Publish').id('publish').enabled(!this.busy).onClick(()=>AlertDialog.show({title:'Publish to '+this.siteName+'?',message:'This content will be available on your site.',primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:'Publish',action:()=>{this.action(()=>this.save('publish'));}}}))
          } else if(this.page==='publish-schedule') {
            Text('Publish date and time').fontSize(22)
            DatePicker({start:new Date(),selected:new Date(this.publishTime)}).id('publish-schedule-date')
              .onDateChange((day:Date)=>this.setPublishDay(day))
            TimePicker({selected:new Date(this.publishTime)}).id('publish-schedule-time').useMilitaryTime(true)
              .onChange((time:TimePickerResult)=>this.setPublishHour(time.hour,time.minute))
            Text(new Date(this.publishTime).toLocaleString()).id('publish-schedule-selection')
            Button('Schedule').id('publish-schedule-confirm').enabled(!this.busy)
              .onClick(()=>this.action(()=>this.schedulePost()))
          } else if(this.page==='conflict') {
            Text('This post changed on the site').fontSize(22).id('post-conflict')
            Text('Your draft is saved on this device. Compare both versions before continuing.')
            Text('Your draft').fontSize(19).fontWeight(FontWeight.Bold)
            Text(this.editing.title).id('conflict-local-title');Text(this.editing.content).id('conflict-local-content');Text(this.editing.excerpt)
            Text('Site version').fontSize(19).fontWeight(FontWeight.Bold)
            Text(this.siteVersion.title).id('conflict-site-title');Text(this.siteVersion.content).id('conflict-site-content');Text(this.siteVersion.excerpt)
            Button('Keep editing my draft').id('conflict-edit').onClick(()=>this.page='editor')
            Button('Use site version').id('conflict-use-site').onClick(()=>AlertDialog.show({title:'Discard your local changes?',message:'The newer site version will replace this local draft.',primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:'Use site version',action:()=>{this.action(()=>this.useSiteVersion());}}}))
            Button('Save my version instead').id('conflict-keep-local').onClick(()=>AlertDialog.show({title:'Replace the site version?',message:'Your title, content and excerpt will replace the version shown above.',primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:'Replace site version',action:()=>{this.action(()=>this.keepLocalVersion());}}}))
          } else if(this.page==='comments') {
            Select([{value:'All comments'},{value:'Approved'},{value:'Pending'},{value:'Spam'},{value:'Trash'}]).id('comment-filter').value(['All comments','Approved','Pending','Spam','Trash'][['','approve','hold','spam','trash'].indexOf(this.commentFilter)]).selected(['','approve','hold','spam','trash'].indexOf(this.commentFilter)).onSelect((index:number)=>this.action(async()=>{this.commentFilter=['','approve','hold','spam','trash'][index];await this.loadComments();}))
            Button('Refresh').id('comments-refresh').onClick(()=>this.action(()=>this.loadComments()))
            if(!this.comments.length){Text('No comments').id('comments-empty')}
            ForEach(this.comments,(comment:Comment)=>{
              Column({space:8}) {
                Text(comment.author).fontWeight(FontWeight.Bold);Text(comment.content).id('comment-content-'+comment.id);Text(comment.status).id('comment-status-'+comment.id)
                Row({space:8}){Button('Approve').id('comment-approve-'+comment.id).onClick(()=>this.action(()=>this.moderate(comment,'approve')));Button('Unapprove').id('comment-hold-'+comment.id).onClick(()=>this.action(()=>this.moderate(comment,'hold')));Button('Spam').id('comment-spam-'+comment.id).onClick(()=>this.action(()=>this.moderate(comment,'spam')))}
                Row({space:8}){Button('Reply').id('comment-reply-'+comment.id).onClick(()=>this.action(()=>this.openComment(comment,true)));Button('Edit').id('comment-edit-'+comment.id).onClick(()=>this.action(()=>this.openComment(comment,false)))}
                Button(['trash','spam'].includes(comment.status)?'Delete permanently':'Trash').id('comment-delete-'+comment.id).onClick(()=>AlertDialog.show({title:['trash','spam'].includes(comment.status)?'Delete this comment permanently?':'Move this comment to Trash?',message:comment.content,primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:['trash','spam'].includes(comment.status)?'Delete permanently':'Move to Trash',action:()=>{this.action(async()=>{await Runtime.api!.deleteComment(Runtime.selected!.id,comment.id);await this.loadComments();});}}}))
              }.padding(12).width('100%').backgroundColor('#f0f0f0')
            },(comment:Comment)=>comment.id+comment.status+comment.content)
            if(this.commentsMore){Button('Load more').id('comments-more').onClick(()=>this.action(()=>this.loadComments(true)))}
          } else if(this.page==='comment-editor') {
            Text(this.replying?'Reply to '+this.commentTarget.author:'Edit comment').fontSize(20)
            if(this.replying){Text(this.commentTarget.content)}
            TextArea({text:this.commentText,placeholder:'Comment'}).height(300).id('comment-text').onChange((value:string)=>this.commentText=value)
            Button(this.replying?'Send reply':'Save comment').id('comment-submit').onClick(()=>this.action(()=>this.saveComment()))
          } else if(this.page==='media-file-batch') {
            Button('Add files').id('media-batch-add').enabled(!this.busy&&this.stagedFileNames.length<MAX_UPLOAD_BATCH_SIZE)
              .onClick(()=>this.action(()=>this.addFilesToBatch()))
            ForEach(this.stagedFileNames,(name:string,index:number)=>{
              Row({space:8}){
                Text(name).id('media-batch-file-'+index).layoutWeight(1)
                Button('Remove').id('media-batch-remove-'+index).enabled(!this.busy).onClick(()=>this.removeFileFromBatch(index))
              }.width('100%')
            },(name:string,index:number)=>index+':'+name)
            Button('Upload selected files ('+this.stagedFileNames.length+')').id('media-batch-submit')
              .enabled(!this.busy&&this.stagedFileNames.length>0).onClick(()=>this.action(()=>this.uploadFileBatch()))
          } else if(this.page==='media') {
            Button('Upload media').id('upload-media').enabled(!this.busy).onClick(()=>this.action(async()=>{
              if(await Runtime.uploadSelectedMedia(this.getUIContext().getHostContext() as common.UIAbilityContext,true))await this.loadMedia();
            }))
            Button('Upload files').id('upload-files').enabled(!this.busy).onClick(()=>this.action(async()=>{
              if(await Runtime.uploadSelectedMedia(this.getUIContext().getHostContext() as common.UIAbilityContext,false))await this.loadMedia();
            }))
            Button('Prepare file batch').id('upload-file-batch').enabled(!this.busy).onClick(()=>this.action(async()=>this.openFileBatch()))
            Button('Queue background upload').id('queue-media-upload').enabled(!this.busy).onClick(()=>this.action(async()=>{
              await Runtime.queueSelectedMedia(this.getUIContext().getHostContext() as common.UIAbilityContext);
            }))
            if(this.uploadMessage){Text(this.uploadMessage).id('media-upload-status')}
            if(this.uploadMediaId){Text(this.uploadMediaId).id('media-upload-id')}
            if(this.uploadRetryAvailable){
              Button('Retry failed uploads').id('retry-media-uploads').onClick(()=>AlertDialog.show({
                title:'Retry failed uploads?', message:'Check the site media library first if an upload stopped before confirmation.',
                primaryButton:{value:'Cancel',action:()=>{}},
                secondaryButton:{value:'Retry uploads',action:()=>this.action(()=>Runtime.retryFailedUploads())}
              }))
            }
            Select([{value:'All media'},{value:'Images'},{value:'Videos'},{value:'Audio'},{value:'Documents'}]).id('media-filter').selected(['','image','video','audio','application'].indexOf(this.mediaFilter)).value(['All media','Images','Videos','Audio','Documents'][['','image','video','audio','application'].indexOf(this.mediaFilter)]).onSelect((index:number)=>{this.mediaFilter=['','image','video','audio','application'][index];this.action(()=>this.loadMedia());})
            TextInput({text:this.mediaQuery,placeholder:'Search loaded media'}).id('media-search').onChange((value:string)=>this.mediaQuery=value)
            Button('Refresh').id('media-refresh').onClick(()=>this.action(async()=>{Runtime.refreshUploadStatus();await this.loadMedia();}))
            ForEach(this.media.filter((item:Media)=>(item.title+' '+item.caption+' '+item.url).toLowerCase().includes(this.mediaQuery.toLowerCase())),(item:Media)=>{Column(){if(item.mime.startsWith('image/') && /^https?:\/\//.test(item.url)){Image(item.url).height(160).objectFit(ImageFit.Contain)}Text(item.title);Text(item.mime);Button('Details').id('media-details-'+item.id).onClick(()=>this.action(()=>this.openMedia(item)));if(this.mediaForPost){Button('Insert').id('media-insert-'+item.id).onClick(()=>this.action(()=>this.insertMedia(item)))}}.width('100%')},(item:Media)=>item.id+item.title+item.caption)
            if(this.mediaMore){Button('Load more').id('media-load-more').onClick(()=>this.action(()=>this.loadMedia(true)))}
          } else if(this.page==='media-details') {
            if(this.selectedMedia.mime.startsWith('image/') && /^https?:\/\//.test(this.selectedMedia.url)){Image(this.selectedMedia.url).height(180).objectFit(ImageFit.Contain)}
            Text(this.selectedMedia.mime).id('media-mime');Text(this.selectedMedia.width+' × '+this.selectedMedia.height).id('media-dimensions');Text(this.selectedMedia.created);Text(this.selectedMedia.url)
            if(this.selectedMedia.sizes.length){Text('Variants '+this.selectedMedia.sizes.length).id('media-variants-count')
              ForEach(this.selectedMedia.sizes,(size:MediaSize)=>{Text(size.name+' '+size.width+'×'+size.height).id('media-size-'+size.name)},(size:MediaSize)=>size.name+size.width+'x'+size.height)}
            TextInput({text:this.selectedMedia.title,placeholder:'Title'}).id('media-title').onChange((value:string)=>{if(value!==this.selectedMedia.title){this.selectedMedia.title=value;this.mediaDirty=true;}})
            TextArea({text:this.selectedMedia.caption,placeholder:'Caption'}).height(90).id('media-caption').onChange((value:string)=>{if(value!==this.selectedMedia.caption){this.selectedMedia.caption=value;this.mediaDirty=true;}})
            TextArea({text:this.selectedMedia.description,placeholder:'Description'}).height(120).id('media-description').onChange((value:string)=>{if(value!==this.selectedMedia.description){this.selectedMedia.description=value;this.mediaDirty=true;}})
            if(this.mediaAltText!==null){
              TextInput({text:this.mediaAltText ?? '',placeholder:'Alternative text'}).id('media-alt-text').onChange((value:string)=>{
                if(value!==this.mediaAltText){this.mediaAltText=value;this.mediaDirty=true;}
              })
            }
            Button('Save changes').id('media-save').enabled(this.mediaDirty&&!this.busy).onClick(()=>this.action(()=>this.saveMedia()))
            Button('Delete permanently').id('media-delete').onClick(()=>AlertDialog.show({title:'Delete this media permanently?',message:'This file may be used in posts. Deleting it removes the file from the site.',primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:'Delete permanently',action:()=>this.action(async()=>{await Runtime.api!.deletePost(Runtime.selected!.id,this.selectedMedia.id);this.mediaDirty=false;await this.loadMedia();})}}))
          }
        }.width('100%').padding({bottom:24})
      }.layoutWeight(1).width('100%').align(Alignment.TopStart).enabled(!this.busy)
      }
    }.width('100%').height('100%').padding({left:20,right:20,top:36,bottom:20}).backgroundColor('#ffffff')
  }
  build() {
    Stack({alignContent:Alignment.TopStart}){
    if(this.page==='welcome'||(this.page==='captured-help'&&this.helpOrigin==='welcome')){
      CapturedLogin({
        onBackReady:(handler:()=>boolean):void=>{this.welcomeBack=handler;},
        onHelp:():void=>this.showCapturedHelp(),
        onSite:(address:string):void=>{this.address=address;this.page='login';},
        onOffline:():void=>{void this.openFullShell();},
        onLogin:():void=>{this.cloudForStats=false;this.page='cloud-account';},
        onSignup:():void=>{this.cloudForStats=false;this.page='cloud-account';}
      }).visibility(this.page==='welcome'?Visibility.Visible:Visibility.None)
    }
    if(this.page==='captured-help'){
      CapturedHelp({onBack:():void=>{this.page=this.helpOrigin;},onAction:(key:string):void=>this.helpAction(key)})
    }else if(this.page==='full-shell'){
      if(this.migrationCtrl!==null && this.fullCtrl!==null){
        FullShell({controller:this.migrationCtrl,revision:this.migrationRevision,
          initialTab:this.fullTab,modeLabel:this.fullModeLabel(),
          connectedName:Runtime.api && Runtime.selected ? Runtime.selected.name : '',
          onConnected:(key:string):void=>this.openConnected(key),
          onTabChanged:(key:string):void=>{this.fullTab=key;},
          onOpenFeature:(key:string,params:string):void=>this.openFeature(key,params),
          onOpenLegacy:(section:string):void=>this.openLegacy(section),
          onOpenReader:():void=>this.openFullReader(),
          onOpenAccount:():void=>this.openFullAccount(),
          onOpenHelp:():void=>this.showCapturedHelp(),
          onAddSite:():void=>{this.address='';this.page='login';},
          onScopeChanged:():void=>this.syncFullScope()})
      }else{Column(){Text(this.error||'Loading My Site');Button('Retry').onClick(()=>{void this.openFullShell();})}}
    }else if(this.page==='full-feature'){
      Column() {
        Row({ space: 12 }) {
          Button('Back to tabs').id('full-feature-back').onClick(() => this.page = 'full-shell')
          Text(this.fullModeLabel()).fontSize(12).fontColor('#245b99').layoutWeight(1)
        }
          .width('100%').padding(8).justifyContent(FlexAlign.Start)
        if ((this.fullFeatureKey === 'posts' || this.fullFeatureKey === 'media') &&
          this.postsPort !== null && this.mediaPort !== null) {
          FullEditorialPanel({posts:this.postsPort,media:this.mediaPort,feature:this.fullFeatureKey,initialPostId:this.fullFeatureParams,
            onBack:():void=>{this.page='full-shell';}}).layoutWeight(1)
        } else if ((this.fullFeatureKey === 'comments' || this.fullFeatureKey === 'notifications') &&
          this.commentsPort !== null && this.notificationsPort !== null) {
          FullEngagementPanel({comments:this.commentsPort,notifications:this.notificationsPort,
            onCreatePostDraft:(title:string,body:string):Promise<boolean>=>this.answerPrompt(title,body),
            onLikePost:(articleId:string):Promise<boolean>=>this.likeFromNotice(articleId),
            feature:this.fullFeatureKey,onBack:():void=>{this.page='full-shell';}}).layoutWeight(1)
        } else if (this.fullFeatureKey === 'mysite' && this.mySitePort !== null) {
          FullSite({port:this.mySitePort,siteName:this.fullSiteName(),
            scopeKey:this.fullScopeToken(this.fullRevision),dashboardSummary:this.dashboardSummary(this.fullRevision),
            onCheckDomain:(host:string):Promise<string>=>this.checkSiteDomain(host),
            siteHost:this.fullSiteHost(),
            initialView:this.fullFeatureParams,
            onFeature:(key:string):void=>this.openFeature(key),
            onLegacy:(section:string):void=>this.openLegacy(section),
            onCreateSite:(name:string,host:string,design:string,purpose:string):Promise<boolean>=>
              this.createControlledSite(name,host,design,purpose)}).layoutWeight(1)
        } else if (this.fullFeatureKey === 'admin' && this.adminPort !== null) {
          FullAdmin({port:this.adminPort,scopeKey:this.fullScopeToken(this.fullRevision),initialSection:this.fullFeatureParams}).layoutWeight(1)
        } else if (this.fullFeatureKey === 'reader' && this.readerPort !== null) {
          FullReaderTools({port:this.readerPort,scopeKey:this.fullScopeToken(this.fullRevision),onOpenReader:():void=>this.openFullReader()}).layoutWeight(1)
        } else if (this.fullFeatureKey === 'jetpack' && this.jetpackPort !== null) {
          FullJetpack({port:this.jetpackPort,scopeKey:this.fullScopeToken(this.fullRevision)}).layoutWeight(1)
        } else {
          Text('Feature unavailable').id('full-feature-unavailable')
        }
      }.width('100%').height('100%')
    }else if(this.page==='migration'){
      if(this.migrationReady && this.migrationCtrl!==null){
        MigrationWorkspace({controller:this.migrationCtrl,revision:this.migrationRevision,initialSection:this.migrationInitialSection,
          onAddSite:():void=>{this.address='';this.page='login';},
          onClose:():void=>{this.page=this.migrationOrigin;}})
      }else{
        Column(){Text(this.error||'Loading workspace');if(this.error){Button('Retry').onClick(()=>{void this.openMigration(this.migrationInitialSection);})}Button('Back').onClick(()=>{this.page=this.migrationOrigin;})}
      }
    }else if(this.page!=='welcome'){
      this.baselineShell()
    }
      ReaderPreloadHost()
    }.width('100%').height('100%')
  }
}






