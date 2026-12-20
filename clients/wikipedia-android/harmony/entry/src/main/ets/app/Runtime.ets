import { RemoteConfigurationStore, PersistentHybridAssignment } from '../core/RemoteConfiguration';
import { hasReadingSyncDemand, hasReadingSyncRecovery, readingSyncHasWork } from '../core/ReadingSyncDemand';
import { readArticle } from '../core/ArticleReader';
import { PlacesLocation } from '../platform/PlacesLocation';
import geoLocationManager from '@ohos.geoLocationManager';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { Article, ArticleDocument, LibraryState, SearchBatch, MediaDetails, Settings, pageKey } from '../core/WikiModel';
import { Library } from '../core/Library';
import { systemSuggestedLanguages } from '../platform/SystemLanguages';
import { MediaWiki } from '../core/MediaWiki';
import { MEDIAWIKI_ORIGIN_OVERRIDE } from '../core/MediaWikiOriginConfig';
import { NativeDocumentStorage, NativeStateStorage, NativeResourceStorage } from '../platform/NativeStorage';
import { WikiHttp } from '../platform/WikiHttp';
import { Offline, DownloadReply, activeDownloadWork } from '../core/Offline';
import { SavedDownloads, SavedDownloadEnvironment, SavedDownloadIntent, retainedDownloadKeys } from '../core/SavedDownloads';
import { DownloadLease } from '../platform/DownloadLease';
import { DownloadScheduler } from '../platform/DownloadScheduler';
import { DownloadTransport } from '../platform/DownloadTransport';
import { FeedCache, FeedResult } from '../core/FeedCache';
import { NotificationCache } from '../core/NotificationCache';
import { ReadingListApi } from '../core/ReadingListApi';
import { ReadingListSync } from '../core/ReadingListSync';
import { ReadingListPicker } from '../platform/ReadingListPicker';
import { exportReadingLists } from '../core/ReadingListFiles';
import { DownloadTransfer } from '../platform/DownloadTransfer';
import { ArticleLink, articleLink } from '../core/ArticleLink';
import { AppShortcut, appShortcut } from '../core/AppShortcuts';
import { mediaInfoUrl, parseMediaInfo } from '../core/MediaMetadata';
import util from '@ohos.util';
import pasteboard from '@ohos.pasteboard';
import { definitions, DefinitionUsage } from '../core/Definitions';
import { articleUrl, quotedArticle } from '../core/ReaderSelection';
import { ImageShare } from '../platform/ImageShare';
import { MediaSave } from '../platform/MediaSave';
import { MediaDownloads } from '../platform/MediaDownloads';
import { mediaDownload } from '../core/Media';
import { trustedResource } from '../core/Reader';
import { PronunciationPlayer } from '../platform/PronunciationPlayer';
import window from '@ohos.window';
import formProvider from '@ohos.app.form.formProvider';
import { palette, resolvedTheme } from '../core/Appearance';
import {
  HybridFeedbackPayload,
  HybridSearchController,
  HybridSearchPreferences,
  HybridSearchSettings,
  HybridSearchState,
  HttpHybridSearchLeaf,
  hybridEligible,
  hybridLanguageSupported
} from '../core/HybridSearch';
import '../core/ProductProfileConfig';
import { READING_LIST_ORIGIN_OVERRIDE } from '../core/ReadingListOriginConfig';
import {
  ProductCapabilityId,
  ProductProfileId,
  ProductProfileSnapshot,
  activeProductProfile,
  assertCapability,
  capabilityEnabled,
  donationReminderV3UiEnabled,
  evergreenAccountUiEnabled,
  homeReadAloudUiEnabled,
  yearInReview2026UiEnabled,
  notificationExperimentUiEnabled,
  entryIdReachable,
  productProfileSnapshot,
  setActiveProductProfile
} from '../core/ProductProfile';
import {
  ChallengeEffects,
  ChallengeFormBinding,
  ChallengeViewState,
  ChallengeWidgetHostRegistry,
  ChallengeWidgetHostState,
  ReadingChallengeStore,
  StorageChallengePersistence,
  StorageChallengeWidgetHostPersistence,
  SystemChallengeClock,
  challengeFormBinding,
  challengeSurfaceLabel,
  isChallengeWidgetInstalled,
  shouldShowChallengeOnboarding,
  shouldShowWidgetInstallDialog,
  widgetCombination
} from '../core/ReadingChallenge';
import {
  StorageYirPersistence,
  YearInReviewController,
  YirDeckPhase,
  YirDeckState,
  YirSlide,
  YIR_YEAR,
  YirLibrarySnapshot,
  YirOpenOptions,
  isYirAccessible,
  yirCurrentSlide,
  yirCollectiveStats,
  yirDonationLink,
  yirFeedAllowsDonation,
  yirGeoIpCountry,
  yirDonateToolbarVisible,
  yirGeoPages,
  yirIndicator,
  yirYearBounds
} from '../core/YearInReview';
import formBindingData from '@ohos.app.form.formBindingData';
import {
  FeedConfigurationItem,
  FeedConfigurationSignals,
  HomeFeedPreferences,
  HomeFeedSettingsStore,
  HomePreferenceType,
  HomeTab,
  ModuleToggleResult,
  StorageHomeFeedPersistence,
  feedConfigurationItems,
  feedPreferencesFromHiddenModules
} from '../core/HomeFeedSettings';
import {
  MediaWikiRedirectResolver,
  SaveArticleSheetController,
  SaveArticleSheetEvent,
  SaveArticleSheetUiState
} from '../core/SaveArticleSheet';
import {
  CommunityCardItem,
  ForYouModuleItem,
  HomeFeedController,
  HomeFeedPage,
  HomeFeedViewState,
  StorageHomeFeedCardPersistence,
  BuildForYouModulesInput,
  InterestTopicArticles,
  buildForYouModules,
  communityCardsFromAggregatedAges,
  communityCardsFromFeed,
  homeFeedPage
} from '../core/HomeFeed';
import {
  ARTICLE_TOPICS,
  ArticleTopic,
  HistoryReadEntry,
  PageTopic,
  PageTopicEntry,
  PageTopicStore,
  StoragePageTopicPersistence,
  TopicReadStats,
  TopicScore,
  apiTitleOf,
  articleTopicById,
  articleTopicByQueryId,
  articleTopicByTaxonId,
  extractPcsTopicsFromHtml,
  historyReadEntry,
  mapTaxonScoresToTopicIds,
  pageTopicEntry
} from '../core/ArticleTopics';
import {
  CuriosityUiState,
  ExploreFeedBuildingTick,
  HomePreferencePreviewContent,
  HomePreferenceScreenState,
  InterestPageTitle,
  InterestSelectionController,
  InterestUiState,
  PersonalizationFinishResult,
  PersonalizationFlowController,
  PersonalizationFlowUi,
  PersonalizationNextResult,
  SelectionBottomBarState,
  StorageInterestPersistence,
  selectionBottomBarState
} from '../core/FeedPersonalization';
import {
  AGGREGATED_DEFAULT_MAX_AGE,
  AggregatedAgeModulePayload,
  AggregatedFeedCoordinator,
  FeedCard,
  FeedResponse
} from '../core/Feed';
import { ConnectionStateMonitor } from '../core/Connectivity';
import { ConnectivityProbe } from '../platform/ConnectivityProbe';
import { appEventBus } from '../core/EventBus';
import { AnalyticsFunnel } from '../core/AnalyticsFunnel';
import { TestKitchenAdapter } from '../core/TestKitchen';
import { PushNotificationCoordinator } from '../core/PushNotifications';
import {
  CategoriesTableCleanupTask,
  DailyEventTask,
  InMemoryRecurringTaskStore,
  RecurringTasksExecutor,
  TalkOfflineCleanupTask
} from '../core/RecurringTasks';

interface DownloadPreparation {active:boolean;}
export class Runtime {
  static productProfile(): ProductProfileId {
    return activeProductProfile();
  }
  static setProductProfile(profile: ProductProfileId): ProductProfileId {
    return setActiveProductProfile(profile);
  }
  static productProfileSnapshot(): ProductProfileSnapshot {
    return productProfileSnapshot();
  }
  static capabilityEnabled(capability: ProductCapabilityId): boolean {
    return capabilityEnabled(capability);
  }
  static donationReminderV3Enabled(): boolean {
    return donationReminderV3UiEnabled();
  }
  static evergreenAccountEnabled(): boolean {
    return evergreenAccountUiEnabled();
  }
  static homeReadAloudEnabled(): boolean {
    return homeReadAloudUiEnabled();
  }
  static yearInReview2026Enabled(): boolean {
    return yearInReview2026UiEnabled();
  }
  static notificationExperimentEnabled(): boolean {
    return notificationExperimentUiEnabled();
  }
  static entryIdReachable(entryId: string): boolean {
    return entryIdReachable(entryId);
  }
  static manageWidgets(featured:boolean=false, challenge:boolean=false):void {
    if (challenge) assertCapability('reading_challenge');
    const abilityName = challenge ? 'ReadingChallengeWidget' : (featured ? 'FeaturedWidget' : 'SearchWidget');
    const formName = challenge ? 'WikipediaReadingChallenge' : (featured ? 'WikipediaFeatured' : 'WikipediaSearch');
    const dimension = challenge || featured ? 2 : 1;
    formProvider.openFormManager({
      bundleName: Runtime.context.abilityInfo.bundleName,
      abilityName,
      parameters: {
        'ohos.extra.param.key.form_dimension': dimension,
        'ohos.extra.param.key.form_name': formName,
        'ohos.extra.param.key.module_name': 'entry'
      }
    });
  }
  static systemDark:boolean=false;
  static configureDark(dark:boolean):void {if(Runtime.systemDark!==dark){Runtime.systemDark=dark;Runtime.changed();if(Runtime.context && Runtime.library)Runtime.applyAppearance().catch((error:Error)=>console.warn(error.message));}}
  private static async applyAppearance():Promise<void> {
    const colors=palette(resolvedTheme(Runtime.library.snapshot().settings.theme,Runtime.systemDark));
    const main=await window.getLastWindow(Runtime.context);
    main.setWindowBackgroundColor(colors.background);
    await main.setWindowSystemBarProperties({statusBarColor:colors.background,statusBarContentColor:colors.primary,navigationBarColor:colors.background,navigationBarContentColor:colors.primary});
  }
  static pronunciation:PronunciationPlayer=new PronunciationPlayer(()=>Runtime.changed());
  private static pendingLink:ArticleLink|null=null;
  private static pendingShortcut:AppShortcut|null=null;
  static receiveShortcut(value:string):void {
    const action=appShortcut(value);if(!action)return;
    Runtime.pendingShortcut=action;Runtime.pendingLink=null;Runtime.incomingError='';
    if(Runtime.foreground)Runtime.changed();
  }
  static takeShortcut():AppShortcut|null {const action=Runtime.pendingShortcut;Runtime.pendingShortcut=null;return action;}
  static incomingError:string='';
  static receiveLink(value:string):void {
    if(!value)return;
    Runtime.pendingShortcut=null;
    try{Runtime.pendingLink=articleLink(value);Runtime.incomingError=Runtime.pendingLink?'':'This link is not a supported Wikipedia article';}
    catch(error){Runtime.pendingLink=null;Runtime.incomingError=(error as Error).message;}
    if(Runtime.foreground)Runtime.changed();
  }
  static takeLink():ArticleLink|null {const link=Runtime.pendingLink;Runtime.pendingLink=null;return link;}
  private static transfer:DownloadTransfer=new DownloadTransfer();
  private static transferUpdates:Promise<void>=Promise.resolve();
  private static retainedBackground:boolean=false;
  private static preparingDownloads:number=0;
  private static beginDownloadPreparation(enabled:boolean):DownloadPreparation|null {
    if(!enabled)return null;
    const preparation:DownloadPreparation={active:true};Runtime.preparingDownloads++;
    Runtime.updateTransfer();return preparation;
  }
  private static finishDownloadPreparation(preparation:DownloadPreparation|null):void {
    if(!preparation?.active)return;
    preparation.active=false;Runtime.preparingDownloads--;Runtime.updateTransfer();
  }
  private static savedDownloads:SavedDownloads|null=null;
  private static savedDownloadEnvironment():SavedDownloadEnvironment {
    return {saved:()=>Runtime.library.snapshot().saved,enabled:()=>Runtime.library.snapshot().settings.downloadSaved,
      jobs:()=>Runtime.offline.snapshot(),article:async(page:Article,forcedSave?:boolean)=>{await Runtime.downloadTransport.checkNetwork(forcedSave===true);return Runtime.api.article(page);},
      enqueue:async(document:ArticleDocument,forcedSave?:boolean)=>{await Runtime.offline.enqueue(document,Runtime.api.origin(document.page.language),forcedSave===true);Runtime.offline.start();}};
  }
  private static immediateDownloads():boolean {
    return Runtime.offline.immediateWork() || !!Runtime.savedDownloads?.immediate(Runtime.savedDownloadEnvironment());
  }
  static backgroundDownloadError:string='';
  private static updateTransfer():void {
    Runtime.transferUpdates=Runtime.transferUpdates.catch(()=>{}).then(async()=>{
      const jobs=Runtime.offline.snapshot(), pending=Runtime.preparingDownloads>0 || Runtime.immediateDownloads();
      if(pending && Runtime.foreground && !Runtime.transfer.active){
        await Runtime.transfer.start(Runtime.context,()=>{
          Runtime.backgroundDownloadError='Background download was stopped by the system or user';
          Runtime.savedDownloads?.pause().catch((error:Error)=>console.error(error.message));
          Runtime.offline.pause().then(()=>Runtime.finishBackground()).catch((error:Error)=>console.error(error.message));Runtime.changed();
        });Runtime.backgroundDownloadError='';
      }
      if(Runtime.transfer.active){try{await Runtime.transfer.progress(jobs,Runtime.preparingDownloads>0);}finally{if(!pending)await Runtime.transfer.stop();}}
      if(!pending)Runtime.finishBackground();
    }).catch((error:Error)=>{Runtime.backgroundDownloadError=error.message;Runtime.finishBackground();Runtime.changed();});
  }
  private static finishBackground():void {
    if(!Runtime.retainedBackground || Runtime.foreground)return;
    Runtime.lifecycle=Runtime.lifecycle.catch(()=>{}).then(async()=>{
      if(!Runtime.retainedBackground || Runtime.foreground)return;
      try{await Runtime.savedDownloads?.pause();await Runtime.offline.pause();await Runtime.flagSync;await Runtime.library.flush();await Runtime.transfer.stop();Runtime.lease.release();await DownloadScheduler.schedule(Runtime.context.applicationInfo.name,Runtime.library.snapshot().settings.downloadWifiOnly || false,Runtime.pendingBackgroundWork(),Runtime.context.filesDir);}
      finally{Runtime.retainedBackground=false;Runtime.lease.release();}
    });Runtime.ready=Runtime.lifecycle;
    Runtime.ready.catch((error:Error)=>console.error('Wikipedia background completion: '+error.message));
  }
  static async exportLists(ids:number[]):Promise<boolean> {
    const state=Runtime.library.snapshot();
    for(const saved of state.saved){
      if(ids.includes(saved.listId) && saved.page.namespace===undefined)saved.page.namespace=(await Runtime.api.summary(saved.page)).namespace;
    }
    return ReadingListPicker.save(Runtime.context,exportReadingLists(state,ids));
  }
  static async importLists():Promise<boolean> {
    const text=await ReadingListPicker.read(Runtime.context);if(!text)return false;
    await Runtime.library.importReadingLists(text);await Runtime.reconcileOffline();return true;
  }
  static library: Library;
  static api: MediaWiki;
  static notificationCache:NotificationCache;
  static documents: NativeDocumentStorage;
  static resources: NativeResourceStorage;
  static offline: Offline;
  static mediaDownloads:MediaDownloads;
  static mediaDownloadError:string='';
  static funnel: AnalyticsFunnel = new AnalyticsFunnel();
  static testKitchen: TestKitchenAdapter = new TestKitchenAdapter();
  static push: PushNotificationCoordinator = new PushNotificationCoordinator('hms');
  static recurringStore: InMemoryRecurringTaskStore = new InMemoryRecurringTaskStore();
  static connectivity: ConnectionStateMonitor = new ConnectionStateMonitor({
    probe: new ConnectivityProbe(),
    onEnqueueSavedPageSync: () => {
      if (Runtime.library && Runtime.offline) {
        Runtime.resumeDownloadsOnNetwork().catch((error: Error) => console.warn(error.message));
      }
    },
    onTelemetryToggle: (online: boolean) => {
      Runtime.funnel.record('app_connectivity', '1.0.0', online ? 'online' : 'offline', 'runtime');
    }
  });
  private static async resumeDownloadsOnNetwork():Promise<void> {
    await Runtime.ready;
    // A suspended UI process has handed its writer lease to the real worker.
    // OS network constraints own that path; never mutate its queue from here.
    if(!Runtime.foreground)return;
    Runtime.beginOperation();
    try {
      await Runtime.savedDownloads?.networkAvailable();
      for(const job of Runtime.offline.snapshot()){if(job.status==='waiting')await Runtime.offline.retry(job.key);}
      await Runtime.reconcileOffline();Runtime.offline.start();
    }
    finally { Runtime.endOperation(); }
  }
  private static feedCache: FeedCache;
  private static syncingLists:boolean=false;
  private static listSyncTimer:number=-1;
  static listSyncError:string='';
  static listSyncSkipped:boolean=false;
  static changed: () => void = () => {};
  static saveEditingState: () => Promise<void> = async () => {};
  static resumeMedia:()=>Promise<void>=async()=>{};
  static readingOffline: boolean = false;
  static activeDocument: ArticleDocument | null = null;
  static readingPosition: number = 0;
  private static visitStartedAt: number = 0;
  private static positionTimer: number = -1;
  private static http: WikiHttp;
  private static downloadTransport: DownloadTransport;
  private static context: common.UIAbilityContext;
  private static flagSync: Promise<void> = Promise.resolve();
  private static lease: DownloadLease = new DownloadLease();
  private static foreground: boolean = false;
  private static lifecycle: Promise<void> = Promise.resolve();
  private static operations: number = 0;
  private static drained: (() => void)[] = [];
  static beginOperation(): void {
    if (!Runtime.foreground) throw new Error('Return to the app to continue');
    Runtime.operations++;
  }
  static endOperation(): void {
    Runtime.operations--;
    if (Runtime.operations === 0) { Runtime.drained.forEach((resolve) => resolve()); Runtime.drained = []; }
  }
  private static async drain(): Promise<void> {
    if (Runtime.operations) await new Promise<void>((resolve) => { Runtime.drained.push(resolve); });
  }
  static ready: Promise<void> = Promise.resolve();
  static initialize(context: common.UIAbilityContext): void {
    Runtime.context = context;
    Runtime.mediaDownloads=new MediaDownloads(context,()=>{if(Runtime.library && Runtime.offline)Runtime.changed();});
    Runtime.resume();
  }
  static resume(): void {
    if (Runtime.foreground) return;
    Runtime.foreground = true;
    PlacesLocation.setForeground(true);
    Runtime.ready = Runtime.lifecycle = Runtime.lifecycle.catch(() => {}).then(async () => {
      if(Runtime.retainedBackground){Runtime.retainedBackground=false;Runtime.changed();await Runtime.resumeMedia();Runtime.scheduleListSync();return;}
      await Runtime.lease.acquire(Runtime.context.filesDir);
      try { await Runtime.load(); Runtime.changed();await Runtime.resumeMedia(); }
      catch (error) { Runtime.lease.release(); throw error as Error; }
    });
  }
  static suspend(): void {
    Runtime.pronunciation.stop().catch((error:Error)=>console.warn(error.message));
    if (!Runtime.foreground) return;
    Runtime.foreground = false;
    PlacesLocation.setForeground(false);
    if(Runtime.listSyncTimer>=0){clearTimeout(Runtime.listSyncTimer);Runtime.listSyncTimer=-1;}
    Runtime.ready = Runtime.lifecycle = Runtime.lifecycle.catch(() => {}).then(async () => {
      try {
        await Runtime.drain();
        try {
          await Runtime.saveEditingState();
          await Runtime.flushVisitTimeSpent();
          await Runtime.flushReadingPosition();
          await Runtime.transferUpdates;
          if(Runtime.transfer.active && Runtime.immediateDownloads()){Runtime.retainedBackground=true;return;}
        } finally {
          // Even failed draft/position writes must stop the worker before its
          // process lease can be transferred to the background extension.
          if (Runtime.offline && !Runtime.retainedBackground) {
            try{await Runtime.savedDownloads?.pause();await Runtime.offline.pause();}finally{await Runtime.transfer.stop();}
          }
        }
        await Runtime.flagSync;
        await Runtime.library.flush();
        // All queue writes have drained. Release before registering work so an
        // immediate OS callback can acquire the writer lease on its first pass.
        Runtime.lease.release();
        await DownloadScheduler.schedule(Runtime.context.applicationInfo.name,Runtime.library.snapshot().settings.downloadWifiOnly || false,Runtime.pendingBackgroundWork(),Runtime.context.filesDir);
      } finally { if(!Runtime.retainedBackground)Runtime.lease.release(); }
    });
    Runtime.ready.catch((error: Error) => console.error('Wikipedia background download: ' + error.message));
  }
  private static pendingBackgroundWork():boolean {
    const state=Runtime.library.snapshot(),jobs=Runtime.offline.snapshot().filter((job)=>state.settings.downloadSaved!==false || job.forcedSave===true);
    return activeDownloadWork(jobs) || jobs.some((job)=>job.status==='waiting') || !!Runtime.savedDownloads?.pending(Runtime.savedDownloadEnvironment()) || hasReadingSyncRecovery(state.readingSync);
  }
  private static async load(): Promise<void> {
    const context = Runtime.context;
    const http = new WikiHttp();
    try{await Runtime.transfer.prepare(context);}catch(error){Runtime.backgroundDownloadError='The background download notification is unavailable';}
    Runtime.http = http; Runtime.context = context;
    Runtime.library = new Library(new NativeStateStorage(context.filesDir),()=>Date.now(),()=>Runtime.changed(),()=>Runtime.scheduleListSync());
    Runtime.remoteConfiguration=new RemoteConfigurationStore(new NativeStateStorage(context.filesDir,'remote-config.json'));
    Runtime.hybridAssignment=new PersistentHybridAssignment(new NativeStateStorage(context.filesDir,'hybrid-assignment.json'));
    Runtime.documents = new NativeDocumentStorage(context.filesDir);
    Runtime.resources = new NativeResourceStorage(context.filesDir);
    Runtime.downloadTransport = new DownloadTransport(http,false,context);
    await Runtime.downloadTransport.open();
    Runtime.offline = new Offline(new NativeStateStorage(context.filesDir, 'offline.json'), Runtime.resources, Runtime.downloadTransport, () => {
      Runtime.changed();
      Runtime.updateTransfer();
      Runtime.flagSync = Runtime.flagSync.then(() => Runtime.syncOfflineFlags()).catch((e: Error) => { Runtime.offline.lastError = e.message; Runtime.changed(); });
    });
    Runtime.api = new MediaWiki(http,MEDIAWIKI_ORIGIN_OVERRIDE);
    Runtime.savedDownloads=new SavedDownloads(new NativeStateStorage(context.filesDir,'saved-downloads.json'),()=>{Runtime.changed();Runtime.updateTransfer();});
    Runtime.feedCache = new FeedCache(new NativeStateStorage(context.filesDir,'explore.json'));
    Runtime.notificationCache=new NotificationCache(new NativeStateStorage(context.filesDir,'notifications.json'));
    try{await Runtime.notificationCache.open();}catch(error){await Runtime.notificationCache.clear();console.warn('Notification cache was reset');}
    // Explore is disposable cached content; a damaged cache must not prevent
    // access to the user's reading lists, drafts or downloaded articles.
    try { await Runtime.feedCache.open(); } catch (error) { console.warn('Wikipedia Explore cache: ' + (error as Error).message); }
    await Promise.all([Runtime.library.open(), http.initialize(context.filesDir), Runtime.offline.open(),Runtime.savedDownloads.open()]).then(async () => {
      await Runtime.library.recoverInterruptedReadingSync();
      await Runtime.remoteConfiguration!.open();
      Runtime.hybridPreference=await new HybridSearchPreferences(new NativeStateStorage(context.filesDir,'hybrid-search.json')).loadEnabled(false);
      if(capabilityEnabled('hybrid_search') && Runtime.remoteConfiguration!.hybridEnabled())await Runtime.hybridAssignment!.open();
      Runtime.hybrid=null;
      if(Runtime.library.snapshot().onboardingComplete===false && !Runtime.library.snapshot().settings.appLanguages)await Runtime.library.initialLanguages(await systemSuggestedLanguages());
      const settings = Runtime.library.snapshot().settings;
      Runtime.downloadTransport.wifiOnly = settings.downloadWifiOnly || false;
      Runtime.offline.setQuota((settings.offlineQuotaMb || 512) * 1024 * 1024);
      await Runtime.offline.setAutomaticEnabled(Runtime.library.snapshot().settings.downloadSaved!==false);
      await Runtime.reconcileOffline(); Runtime.offline.start();
    });
    Runtime.connectivity.enable();
    const recurring = new RecurringTasksExecutor([
      new DailyEventTask(() => {
        Runtime.funnel.record('daily_stats', '1.0.0', 'launch', 'recurring');
        Runtime.testKitchen.submitInteraction('android.daily_stats', { action: 'launch' });
      }),
      new TalkOfflineCleanupTask(() => {}),
      new CategoriesTableCleanupTask(() => {}),
    ], Runtime.recurringStore);
    recurring.run().catch((error: Error) => console.warn(error.message));
    // Same six-hour refresh boundary as RemoteConfigRefreshTask. Cached flags
    // are ready before UI; the actual HTTP refresh never blocks startup.
    const remoteConfiguration=Runtime.remoteConfiguration!,hybridAssignment=Runtime.hybridAssignment!,remoteApi=Runtime.api,remoteLanguage=Runtime.library.snapshot().settings.language;
    remoteConfiguration.refreshIfDue(()=>remoteApi.yearInReviewConfiguration(remoteLanguage),()=>Runtime.remoteConfiguration===remoteConfiguration).then(async()=>{
      if(Runtime.remoteConfiguration!==remoteConfiguration)return;
      if(capabilityEnabled('hybrid_search') && remoteConfiguration.hybridEnabled())await hybridAssignment.open();
      if(Runtime.remoteConfiguration!==remoteConfiguration)return;
      Runtime.hybrid?.updateFeature(remoteConfiguration.hybridEnabled(),hybridAssignment.name(),Runtime.hybridLanguages());Runtime.changed();
    }).catch(()=>console.warn('Remote configuration refresh unavailable; retained cached flags'));
    appEventBus.emitReadingListsSyncStatus('initialized');
    await Runtime.applyAppearance();
    try{await Runtime.mediaDownloads.open();Runtime.mediaDownloadError='';}
    catch(error){Runtime.mediaDownloadError=(error as Error).message;}
    await DownloadScheduler.schedule(Runtime.context.applicationInfo.name,Runtime.library.snapshot().settings.downloadWifiOnly || false,false,Runtime.context.filesDir);
    Runtime.scheduleListSync();
  }
  static async settings(value: Settings): Promise<void> {
    const previous=Runtime.library.snapshot().settings.downloadWifiOnly || false;
    await Runtime.library.settings(value);
    await Runtime.applyAppearance();
    Runtime.downloadTransport.wifiOnly = value.downloadWifiOnly || false;
    await Runtime.offline.setAutomaticEnabled(value.downloadSaved);
    Runtime.savedDownloads?.start(Runtime.savedDownloadEnvironment());Runtime.offline.start();
    Runtime.offline.setQuota((value.offlineQuotaMb || 512) * 1024 * 1024);
    await DownloadScheduler.schedule(Runtime.context.applicationInfo.name,value.downloadWifiOnly || false,false,Runtime.context.filesDir);
    if(previous && !value.downloadWifiOnly){for(const job of Runtime.offline.snapshot()){if(job.status==='waiting')await Runtime.offline.retry(job.key);}}
  }
  static async feed(language:string, date:string): Promise<FeedResult> {
    await Runtime.ready; Runtime.beginOperation();
    try { return await Runtime.feedCache.load(language,date,async ()=>Runtime.api.featuredFeed(language,date,new Date().toISOString().slice(0,10))); }
    finally { Runtime.endOperation(); }
  }
  static async syncLists(enable:boolean=false, force:boolean=false): Promise<void> {
    if(Runtime.syncingLists)throw new Error('Reading-list sync is already running');
    Runtime.syncingLists=true;Runtime.listSyncSkipped=false;
    let claimedOwner='',claimed=-1,generation=0;
    try{
      const config=Runtime.library.snapshot().readingSync, language=enable ? Runtime.library.snapshot().settings.language : config?.language || '';
      if(Runtime.remoteConfiguration?.readingListSyncDisabled()===true || config?.signedOut===true){
        // The original worker returns Success before any account/token/REST
        // traffic. Data pending is retained; this dispatched request is done.
        if(enable && config?.owner && config.signedOut!==true && !/^~\d{4}-.+/.test(config.owner))await Runtime.library.enableReadingSync(config.owner,language);
        const skipped=Runtime.library.snapshot();
        if(readingSyncHasWork(skipped.readingSync)){
          claimedOwner=skipped.readingSync!.owner;generation=skipped.readingSyncGeneration || 0;claimed=await Runtime.library.claimReadingSyncRequest(claimedOwner,generation);
        }
        Runtime.listSyncSkipped=true;Runtime.listSyncError='';return;
      }
      if(!enable && !readingSyncHasWork(config))throw new Error('Enable reading-list sync first');
      if(!enable && config){claimedOwner=config.owner;generation=Runtime.library.snapshot().readingSyncGeneration || 0;claimed=await Runtime.library.claimReadingSyncRequest(claimedOwner,generation);}
      if(!enable && config?.teardownPending)await Runtime.library.prepareReadingTeardown(config.owner,generation);
      const user=await Runtime.api.user(language);
      if(user.anonymous || /^~\d{4}-.+/.test(user.name))throw new Error('Sign in with a permanent Wikipedia account to sync reading lists');
      if(enable){await Runtime.library.enableReadingSync(user.name,language);claimedOwner=user.name;generation=Runtime.library.snapshot().readingSyncGeneration || 0;claimed=await Runtime.library.claimReadingSyncRequest(claimedOwner,generation);}
      else if(config?.owner!==user.name)throw new Error('Sign in as '+config?.owner+' to sync these lists');
      const remote=new ReadingListApi(Runtime.http,language,READING_LIST_ORIGIN_OVERRIDE), token=await Runtime.api.csrfToken(language);
      await new ReadingListSync(Runtime.library,remote).run(user.name,token,force,()=>Runtime.api.csrfToken(language));
      await Runtime.reconcileOffline();Runtime.listSyncError='';Runtime.changed();
    }finally{
      try{if(claimed>=0)await Runtime.library.completeReadingSyncRequest(claimedOwner,claimed,generation);}
      finally{Runtime.syncingLists=false;Runtime.changed();Runtime.scheduleListSync();}
    }
  }
  static async readingListLogin(owner:string,language:string):Promise<void> {
    await Runtime.library.loginReadingSync(owner,language);Runtime.scheduleListSync();
  }
  static async logout(language:string):Promise<void> {
    await Runtime.library.logoutReadingSync();
    try{await Runtime.api.logout(language);}
    finally{await Runtime.notificationCache.clear();Runtime.changed();}
  }
  private static scheduleListSync(): void {
    if(!Runtime.foreground || Runtime.syncingLists || Runtime.listSyncTimer>=0)return;
    const state=Runtime.library.snapshot(), config=state.readingSync;if(!readingSyncHasWork(config))return;
    if(!hasReadingSyncDemand(config))return;
    Runtime.listSyncTimer=setTimeout(async()=>{
      Runtime.listSyncTimer=-1;if(!Runtime.foreground || Runtime.syncingLists)return;let active=false;
      try{await Runtime.ready;Runtime.beginOperation();active=true;await Runtime.syncLists();}
      catch(error){Runtime.listSyncError=(error as Error).message;Runtime.changed();}
      finally{if(active)Runtime.endOperation();}
    },2000);
  }
  static async deleteRemoteLists(): Promise<void> {
    if(Runtime.syncingLists)throw new Error('Wait for reading-list sync to finish');
    await Runtime.library.requestReadingTeardown();await Runtime.syncLists();
  }
  static async downloadList(listId: number): Promise<void> {
    const errors: string[] = [];
    for (const item of Runtime.library.saved(listId)) {
      try { await Runtime.download(item.page); } catch (error) { errors.push(item.page.title + ': ' + (error as Error).message); }
    }
    if (errors.length) throw new Error(errors.join('\n'));
  }
  static async search(query: string, language: string, continuation: number | null, places:boolean=false): Promise<SearchBatch> {
    const snapshot = Runtime.library.snapshot(); const needle = query.toLowerCase();
    const local: Article[] = [];
    const tab = snapshot.tabs.map((t) => t.stack[t.position]).find((p) => p && p.language === language && p.title.toLowerCase().includes(needle));
    const recent = snapshot.history.find((p) => p.page.language === language && p.page.title.toLowerCase().includes(needle));
    const saved = snapshot.saved.find((p) => p.page.language === language && p.page.title.toLowerCase().includes(needle));
    if (tab) local.push(tab); if (recent) local.push(recent.page); if (saved) local.push(saved.page);
    return Runtime.api.search(query, language, continuation, local, snapshot.settings.appLanguages || [snapshot.settings.language], places);
  }
  // r/50574 hybrid search (version-spread). Lexical+semantic concurrent body;
  // semantic leaf is public wmcloud; not claimed as full multi-version parity.
  private static remoteConfiguration:RemoteConfigurationStore|null=null;
  private static hybridAssignment:PersistentHybridAssignment|null=null;
  private static hybridPreference:boolean=false;
  static hybridPreferenceEnabled():boolean {return Runtime.hybridPreference;}
  static closeHybridSearch():void {Runtime.hybrid?.closeHybrid();}
  private static hybridLanguages():string[] {
    const profile=activeProductProfile();return profile==='task04_base' || profile==='task04_final'?['en','pt','fr','el']:['fr','el'];
  }
  private static hybrid: HybridSearchController | null = null;
  private static hybridStandardQuery: string = '';
  static hybridFeatureAvailable(language: string): boolean {
    return capabilityEnabled('hybrid_search') && Runtime.remoteConfiguration?.hybridEnabled()===true && (Runtime.hybridAssignment?.name() || 'control')!=='control' && hybridLanguageSupported(language,Runtime.hybridLanguages());
  }
  static async hybridController(language: string, query: string): Promise<HybridSearchController> {
    assertCapability('hybrid_search');
    const settings: HybridSearchSettings = {
      language,
      experimentGroup: Runtime.hybridAssignment?.name() || 'control',
      remoteEnabled: Runtime.remoteConfiguration?.hybridEnabled()===true,
      hybridEnabled: Runtime.hybridPreference,
      supportedLanguages:Runtime.hybridLanguages(),
      query
    };
    if (!Runtime.hybrid) {
      const leaf = new HttpHybridSearchLeaf({
        getJson: async (url: string): Promise<Record<string, Object>> => {
          const wiki=/^https:\/\/([a-z0-9-]+)\.wikipedia\.org(\/w\/api\.php\?.*)$/.exec(url);
          const target=wiki?Runtime.api.origin(wiki[1])+wiki[2]:url;
          const reply = await Runtime.http.request(target, 'GET', '');
          if (reply.status < 200 || reply.status >= 300) throw new Error('HTTP ' + reply.status);
          return JSON.parse(reply.body) as Record<string, Object>;
        }
      });
      Runtime.hybrid = await HybridSearchController.create(
        new NativeStateStorage(Runtime.context.filesDir, 'hybrid-search.json'),
        settings,
        leaf,
        {
          submit: async (payload: HybridFeedbackPayload): Promise<void> => {
            // Android posts Event Platform feedback; shared client records intent until analytics unit is migrated.
            console.info('hybrid-feedback ' + JSON.stringify(payload));
          }
        },
        { request: (value: string): void => { Runtime.hybridStandardQuery = value; } }
      );
    } else {
      Runtime.hybrid.updateLanguage(language);
      Runtime.hybrid.updateQuery(query);
      Runtime.hybrid.updateFeature(Runtime.remoteConfiguration?.hybridEnabled()===true,Runtime.hybridAssignment?.name() || 'control',Runtime.hybridLanguages());
    }
    return Runtime.hybrid;
  }
  static async hybridSubmit(language: string, query: string): Promise<HybridSearchState> {
    assertCapability('hybrid_search');
    const controller = await Runtime.hybridController(language, query);
    controller.updateQuery(query);
    controller.updateLanguage(language);
    controller.openHybrid();
    return controller.submit();
  }
  static async hybridRetry(): Promise<HybridSearchState> {
    assertCapability('hybrid_search');
    if (!Runtime.hybrid) throw new Error('Hybrid search is not open');
    return Runtime.hybrid.retry();
  }
  static async hybridOptOut(language: string = 'fr', query: string = ''): Promise<string> {
    assertCapability('hybrid_search');
    const controller = Runtime.hybrid || await Runtime.hybridController(language, query);
    await controller.optOut();Runtime.hybridPreference=false;
    return Runtime.hybridStandardQuery;
  }
  static async hybridOptIn(language: string, query: string): Promise<void> {
    assertCapability('hybrid_search');
    const controller = await Runtime.hybridController(language, query);
    await controller.optIn();Runtime.hybridPreference=true;
  }
  static async hybridRate(title: string, position: number, positive: boolean): Promise<void> {
    assertCapability('hybrid_search');
    if (!Runtime.hybrid) throw new Error('Hybrid search is not open');
    await Runtime.hybrid.rate(title, position, positive);
  }
  static hybridState(): HybridSearchState | null {
    return Runtime.hybrid ? Runtime.hybrid.viewModel.state : null;
  }
  static hybridMode(): string {
    return Runtime.hybrid ? Runtime.hybrid.mode : 'standard';
  }
  static hybridSections(): string[] {
    return Runtime.hybrid ? Runtime.hybrid.sections() : [];
  }
  static hybridSettings(): HybridSearchSettings | null {
    return Runtime.hybrid ? Runtime.hybrid.currentSettings() : null;
  }
  static hybridIsEligible(language: string, enabled: boolean): boolean {
    if (!capabilityEnabled('hybrid_search')) return false;
    return hybridEligible({
      language,
      experimentGroup: Runtime.hybridAssignment?.name() || 'control',
      remoteEnabled: Runtime.remoteConfiguration?.hybridEnabled()===true,
      supportedLanguages:Runtime.hybridLanguages(),
      hybridEnabled: enabled,
      query: ''
    });
  }
  // r/50585 Reading Challenge + FormExtension widget-host (Glance stand-in).
  private static challenge: ReadingChallengeStore | null = null;
  private static challengeHost: ChallengeWidgetHostRegistry | null = null;
  private static challengeEffects: ChallengeEffects = {
    heartbeat: (state: ChallengeViewState): void => {
      console.info('reading-challenge-heartbeat ' + JSON.stringify(state));
    },
    updateWidget: (): void => {
      Runtime.pushChallengeWidgetUpdate().catch((error: Error) =>
        console.warn('reading-challenge-widget-update ' + error.message));
    }
  };
  static async challengeWidgetHost(): Promise<ChallengeWidgetHostRegistry> {
    assertCapability('reading_challenge');
    if (!Runtime.challengeHost) {
      Runtime.challengeHost = new ChallengeWidgetHostRegistry(
        new StorageChallengeWidgetHostPersistence(
          new NativeStateStorage(Runtime.context.filesDir, 'reading-challenge-widget-host.json')
        )
      );
      await Runtime.challengeHost.refresh();
    }
    return Runtime.challengeHost;
  }
  static async challengeStore(): Promise<ReadingChallengeStore> {
    assertCapability('reading_challenge');
    if (!Runtime.challenge) {
      Runtime.challenge = new ReadingChallengeStore(
        new SystemChallengeClock(),
        new StorageChallengePersistence(new NativeStateStorage(Runtime.context.filesDir, 'reading-challenge.json')),
        Runtime.challengeEffects
      );
      await Runtime.challenge.refresh();
    }
    await Runtime.challengeWidgetHost();
    return Runtime.challenge;
  }
  static async challengeRefresh(): Promise<ChallengeViewState> {
    const state = await (await Runtime.challengeStore()).refresh();
    await Runtime.challengeWidgetHost();
    return state;
  }
  static async challengeEnroll(): Promise<ChallengeViewState> {
    return (await Runtime.challengeStore()).enroll();
  }
  static async challengeOpenArticle(): Promise<ChallengeViewState> {
    return (await Runtime.challengeStore()).openArticle();
  }
  static challengeState(): ChallengeViewState | null {
    return Runtime.challenge ? Runtime.challenge.state : null;
  }
  static challengeLabel(): string {
    return Runtime.challenge ? challengeSurfaceLabel(Runtime.challenge.state) : 'Reading Challenge';
  }
  static challengeWidgetKind(): string {
    return Runtime.challenge ? widgetCombination(Runtime.challenge.state) : 'loading';
  }
  static challengeFormBinding(widthDp: number = 200, heightDp: number = 200): ChallengeFormBinding {
    const state = Runtime.challengeState() || { name: 'loading', streak: 0 };
    return challengeFormBinding(state, widthDp, heightDp);
  }
  static challengeHostSnapshot(): ChallengeWidgetHostState | null {
    return Runtime.challengeHost ? Runtime.challengeHost.snapshot() : null;
  }
  static challengeWidgetInstalled(): boolean {
    return Runtime.challengeHost ? isChallengeWidgetInstalled(Runtime.challengeHost.snapshot()) : false;
  }
  static challengeShouldShowOnboarding(today?: string): boolean {
    if (!capabilityEnabled('reading_challenge')) return false;
    if (!Runtime.challengeHost || !Runtime.challenge) return false;
    const clock = today || new SystemChallengeClock().today();
    return shouldShowChallengeOnboarding(Runtime.challengeHost.snapshot(), clock);
  }
  static challengeShouldShowInstallPrompt(loggedIn: boolean, today?: string): boolean {
    if (!capabilityEnabled('reading_challenge')) return false;
    if (!Runtime.challengeHost || !Runtime.challenge) return false;
    const clock = today || new SystemChallengeClock().today();
    return shouldShowWidgetInstallDialog(
      Runtime.challengeHost.snapshot(),
      Runtime.challenge.preferences(),
      clock,
      loggedIn
    );
  }
  static async challengeMarkOnboardingShown(): Promise<ChallengeWidgetHostState> {
    return (await Runtime.challengeWidgetHost()).markOnboardingShown();
  }
  static async challengeMarkInstallPromptShown(): Promise<ChallengeWidgetHostState> {
    return (await Runtime.challengeWidgetHost()).markInstallPromptShown();
  }
  static async challengeRegisterForm(formId: string): Promise<ChallengeWidgetHostState> {
    return (await Runtime.challengeWidgetHost()).registerForm(formId);
  }
  private static async pushChallengeWidgetUpdate(): Promise<void> {
    const host = await Runtime.challengeWidgetHost();
    const binding = Runtime.challengeFormBinding();
    const ids = host.formIds();
    console.info('reading-challenge-widget-update ' + JSON.stringify({
      forms: ids.length,
      combination: binding.combination,
      state: binding.stateName
    }));
    for (let i = 0; i < ids.length; i++) {
      try {
        await formProvider.updateForm(ids[i], formBindingData.createFormBindingData(binding));
      } catch (error) {
        console.warn('challenge form update ' + ids[i] + ': ' + (error as Error).message);
      }
    }
  }
  // Year-in-Review geo / fundraising / ScreenDeck chrome (history + TopicReadStats + cluster).
  private static yearInReview: YearInReviewController | null = null;
  static async yearInReviewStore(): Promise<YearInReviewController> {
    if (!Runtime.yearInReview) {
      Runtime.yearInReview = new YearInReviewController(
        new StorageYirPersistence(new NativeStateStorage(Runtime.context.filesDir, 'year-in-review.json'))
      );
    }
    return Runtime.yearInReview;
  }
  static yearInReviewDeck(): YirDeckState | null {
    return Runtime.yearInReview ? Runtime.yearInReview.viewState() : null;
  }
  static yearInReviewPhase(): YirDeckPhase {
    return Runtime.yearInReview ? Runtime.yearInReview.phase() : 'idle';
  }
  static yearInReviewSlide(): YirSlide | null {
    const deck = Runtime.yearInReviewDeck();
    return deck ? yirCurrentSlide(deck) : null;
  }
  static yearInReviewIndicator(): string {
    const deck = Runtime.yearInReviewDeck();
    return deck ? yirIndicator(deck) : '0/0';
  }
  static yearInReviewDonateToolbarVisible(): boolean {
    if (!capabilityEnabled('yir_fundraising')) return false;
    return yirDonateToolbarVisible(Runtime.yearInReviewSlide());
  }
  static yearInReviewAccessible(nowIso?: string, geoCountry: string = '', developer: boolean = true): boolean {
    return isYirAccessible(nowIso || new Date().toISOString(), geoCountry, null, developer);
  }
  private static yearInReviewFeedCountry(language: string): string {
    return yirGeoIpCountry(Runtime.http.geoIpCookie(Runtime.api.origin(language) + '/api/rest_v1/feed/configuration'));
  }
  static async openYearInReviewDonation(): Promise<void> {
    const slide = Runtime.yearInReviewSlide();
    if (!slide?.allowDonate || !capabilityEnabled('yir_fundraising')) return;
    const language = Runtime.library.snapshot().settings.language;
    await Runtime.external(yirDonationLink(slide, language, Runtime.yearInReviewFeedCountry(language)));
  }
  private static async yearInReviewCountry(lat: number, lon: number): Promise<string> {
    if (!geoLocationManager.isGeocoderAvailable()) return '';
    const addresses = await geoLocationManager.getAddressesFromLocation({ latitude: lat, longitude: lon, maxItems: 2 });
    return addresses[0]?.countryName || '';
  }
  static async openYearInReview(options: YirOpenOptions = {}): Promise<YirDeckState> {
    assertCapability('year_in_review_base');
    const store = await Runtime.yearInReviewStore();
    const bounds = yirYearBounds(YIR_YEAR);
    // First-version YiR keeps ScreenDeck/geo; topic stats require later-only app/topics.
    let topics: TopicReadStats[] = [];
    if (capabilityEnabled('article_topics')) {
      await Runtime.pageTopicStore();
      topics = await Runtime.topTopicsByTimeSpent(bounds.startMillis, bounds.endMillis, 5);
    }
    const snapshot = Runtime.library.snapshot();
    const language = snapshot.settings.language;
    const loggedIn = options.isLoggedIn !== false;
    const editCount = loggedIn && options.accountName
      ? Runtime.api.yearInReviewEditCount(language, options.accountName, YIR_YEAR).catch(() => 0)
      : Promise.resolve(0);
    let collective = options.collective || null;
    let fundraising = options.isFundraisingAllowed === true;
    let geoCountry = options.geoCountry || '';
    try {
      const feed = await Runtime.api.yearInReviewConfiguration(language);
      geoCountry = options.geoCountry || Runtime.yearInReviewFeedCountry(language);
      if (!loggedIn && !collective) collective = yirCollectiveStats(feed);
      if (options.isFundraisingAllowed === undefined) fundraising = yirFeedAllowsDonation(feed, geoCountry);
    } catch (_) {
      // Local review remains available when the annual feed cannot be loaded.
    }
    const savedTitles: string[] = [];
    snapshot.saved.forEach((row) => {
      if (row.page && row.page.title) savedTitles.push(row.page.title);
    });
    const library: YirLibrarySnapshot = {
      history: Runtime.historyReadEntries(snapshot),
      savedTitles,
      userEditsCount: await editCount,
      pagesWithCoordinates: yirGeoPages(snapshot.history, bounds.startMillis, bounds.endMillis)
    };
    const openOptions: YirOpenOptions = {
      isLoggedIn: loggedIn,
      isEnglishWiki: options.isEnglishWiki !== false,
      isFundraisingAllowed: capabilityEnabled('yir_fundraising') && fundraising,
      geoCountry,
      year: YIR_YEAR,
      collective,
      resolveClusterCountryName: options.resolveClusterCountryName || Runtime.yearInReviewCountry
    };
    return store.open(library, topics, openOptions);
  }
  static yearInReviewNext(): YirDeckState | null {
    return Runtime.yearInReview ? Runtime.yearInReview.next() : null;
  }
  static yearInReviewPrev(): YirDeckState | null {
    return Runtime.yearInReview ? Runtime.yearInReview.prev() : null;
  }
  // r/50590 Home Feed settings body (version-spread). Not full Compose settings parity.
  private static homeFeed: HomeFeedSettingsStore | null = null;
  static async homeFeedStore(): Promise<HomeFeedSettingsStore> {
    if (!Runtime.homeFeed) {
      Runtime.homeFeed = new HomeFeedSettingsStore(
        new StorageHomeFeedPersistence(new NativeStateStorage(Runtime.context.filesDir, 'home-feed-settings.json'))
      );
      await Runtime.homeFeed.refresh();
    }
    return Runtime.homeFeed;
  }
  static async homeFeedRefresh(): Promise<HomeFeedPreferences> {
    return (await Runtime.homeFeedStore()).refresh();
  }
  static homeFeedPreferences(): HomeFeedPreferences | null {
    return Runtime.homeFeed ? Runtime.homeFeed.preferences() : null;
  }
  static homeFeedTab(): HomeTab {
    return Runtime.homeFeed ? Runtime.homeFeed.selectedTab() : 'COMMUNITY';
  }
  static async homeFeedSetPreference(preference: HomePreferenceType): Promise<HomeFeedPreferences> {
    const preferences = await (await Runtime.homeFeedStore()).setPreference(preference);
    if (Runtime.homeFeedSurface) {
      Runtime.homeFeedSurface.applySettings(preferences.preference, preferences.hiddenModules);
    }
    return preferences;
  }
  static async homeFeedToggleModule(key: string, visible: boolean, confirmEmpty: boolean = true): Promise<ModuleToggleResult> {
    const result = await (await Runtime.homeFeedStore()).toggleModule(key, visible, confirmEmpty);
    await Runtime.library.feedPreferences(feedPreferencesFromHiddenModules(result.preferences.hiddenModules,
      (Runtime.library.snapshot().feedPreferences || []).map((item) => item.kind)));
    if (Runtime.homeFeedSurface) {
      Runtime.homeFeedSurface.applySettings(result.preferences.preference, result.preferences.hiddenModules);
    }
    return result;
  }
  static async homeFeedResetModules(): Promise<HomeFeedPreferences> {
    const preferences = await (await Runtime.homeFeedStore()).resetHiddenModules();
    await Runtime.library.feedPreferences(feedPreferencesFromHiddenModules(preferences.hiddenModules));
    if (Runtime.homeFeedSurface) {
      Runtime.homeFeedSurface.applySettings(preferences.preference, preferences.hiddenModules);
    }
    return preferences;
  }
  static homeFeedConfiguration(signals: FeedConfigurationSignals): FeedConfigurationItem[] {
    return feedConfigurationItems(signals);
  }
  // r/50590 Home dual-tab feed composition (version-spread). Not full Compose HomeScreen parity.
  private static homeFeedSurface: HomeFeedController | null = null;
  static async homeFeedSurfaceStore(): Promise<HomeFeedController> {
    if (!Runtime.homeFeedSurface) {
      Runtime.homeFeedSurface = new HomeFeedController(
        new StorageHomeFeedCardPersistence(new NativeStateStorage(Runtime.context.filesDir, 'home-feed-hidden-cards.json'))
      );
      await Runtime.homeFeedSurface.refresh();
    }
    const preferences = await Runtime.homeFeedRefresh();
    Runtime.homeFeedSurface.applySettings(preferences.preference, preferences.hiddenModules);
    return Runtime.homeFeedSurface;
  }
  static homeFeedView(): HomeFeedViewState | null {
    return Runtime.homeFeedSurface ? Runtime.homeFeedSurface.viewState() : null;
  }
  static async homeFeedSelectTab(tab: HomeTab): Promise<HomeFeedViewState> {
    return (await Runtime.homeFeedSurfaceStore()).selectTab(tab);
  }
  static async homeFeedSetCommunityFromExplore(cards: FeedCard[], age: number = 0): Promise<HomeFeedViewState> {
    const store = await Runtime.homeFeedSurfaceStore();
    return store.setCommunityCards(communityCardsFromFeed(cards, age));
  }
  // r/50590 AggregatedFeed multi-age coordinator (version-spread deepen). Not full HomeScreen parity.
  private static aggregatedFeed: AggregatedFeedCoordinator | null = null;
  static aggregatedFeedCoordinator(): AggregatedFeedCoordinator {
    if (!Runtime.aggregatedFeed) Runtime.aggregatedFeed = new AggregatedFeedCoordinator();
    return Runtime.aggregatedFeed;
  }
  static aggregatedFeedPayloads(): AggregatedAgeModulePayload[] {
    return Runtime.aggregatedFeedCoordinator().payloadsInAgeOrder();
  }
  static async homeFeedLoadAggregatedAges(
    language: string,
    maxAge: number = AGGREGATED_DEFAULT_MAX_AGE,
    today: string = ''
  ): Promise<HomeFeedViewState> {
    await Runtime.ready;
    Runtime.beginOperation();
    try {
      const day = today || new Date().toISOString().slice(0, 10);
      const coordinator = Runtime.aggregatedFeedCoordinator();
      coordinator.invalidate();
      const payloads = await coordinator.loadAges(
        language,
        day,
        maxAge,
        async (_age: number, date: string): Promise<FeedResponse> => Runtime.api.featuredFeedContent(language, date)
      );
      const store = await Runtime.homeFeedSurfaceStore();
      return store.setCommunityCards(communityCardsFromAggregatedAges(payloads));
    } finally {
      Runtime.endOperation();
    }
  }
  static async homeFeedRebuildForYou(age: number = 0, relatedByHistoryTitle?: Record<string, HomeFeedPage[]>): Promise<HomeFeedViewState> {
    const store = await Runtime.homeFeedSurfaceStore();
    const snapshot = Runtime.library.snapshot();
    const history: HomeFeedPage[] = [];
    (snapshot.history || []).forEach((entry) => {
      history.push(homeFeedPage(
        entry.page.language,
        entry.page.title,
        entry.page.description || '',
        entry.page.thumbnail || '',
        (entry.page.title || '').replace(/_/g, ' ')
      ));
    });
    const saved: HomeFeedPage[] = [];
    (snapshot.saved || []).forEach((entry) => {
      if (entry.listId === 0 || entry.listId > 0) {
        saved.push(homeFeedPage(
          entry.page.language,
          entry.page.title,
          entry.page.description || '',
          entry.page.thumbnail || '',
          (entry.page.title || '').replace(/_/g, ' ')
        ));
      }
    });
    const related: Record<string, HomeFeedPage[]> = relatedByHistoryTitle ? relatedByHistoryTitle : ({} as Record<string, HomeFeedPage[]>);
    const interestTopics: InterestTopicArticles[] = [];
    try {
      if (capabilityEnabled('interest_selection')) {
        const interests = await Runtime.interestStore();
        interests.interestTopicsForFeed().forEach((entry) => {
          const articles: HomeFeedPage[] = [];
          entry.articles.forEach((page) => {
            articles.push(homeFeedPage(
              page.lang,
              page.apiTitle,
              page.description || '',
              page.thumbUrl || '',
              page.displayTitle || page.apiTitle.replace(/_/g, ' ')
            ));
          });
          const mapped: InterestTopicArticles = { topic: entry.topic, articles };
          interestTopics.push(mapped);
        });
      }
    } catch (_) {
      // Interest store optional for For-you rebuild.
    }
    const input: BuildForYouModulesInput = {
      age,
      history,
      saved,
      relatedByHistoryTitle: related,
      interestTopics,
      hiddenCards: store.viewState().hiddenCards
    };
    const modules = buildForYouModules(input);
    return store.setForYouModules(modules);
  }
  static async homeFeedHideCommunityCard(hideKey: string): Promise<HomeFeedViewState> {
    return (await Runtime.homeFeedSurfaceStore()).hideCommunityCard(hideKey);
  }
  static async homeFeedHideForYouCard(module: ForYouModuleItem, hideKey: string): Promise<HomeFeedViewState> {
    return (await Runtime.homeFeedSurfaceStore()).hideForYouCard(module, hideKey);
  }
  static communityCardItems(cards: FeedCard[], age: number = 0): CommunityCardItem[] {
    return communityCardsFromFeed(cards, age);
  }
  // r/50590→later feed personalization: Room-parity Interest DAOs + curiosity UI +
  // PersonalizationPage / OnboardingBottomBar / SelectionBottomBar chrome (version-spread).
  private static interestSelection: InterestSelectionController | null = null;
  private static personalizationFlow: PersonalizationFlowController | null = null;
  private static forYouModulesCache: string = '';
  static async interestStore(): Promise<InterestSelectionController> {
    if (!Runtime.interestSelection) {
      Runtime.interestSelection = new InterestSelectionController(
        new StorageInterestPersistence(new NativeStateStorage(Runtime.context.filesDir, 'feed-interests.json')),
        Runtime.library.snapshot().settings.language || 'en',
        () => { Runtime.forYouModulesCache = ''; }
      );
      await Runtime.interestSelection.refresh();
    }
    return Runtime.interestSelection;
  }
  static interestUi(): InterestUiState | null {
    return Runtime.interestSelection ? Runtime.interestSelection.uiState() : null;
  }
  static interestCuriosityUi(): CuriosityUiState | null {
    return Runtime.interestSelection ? Runtime.interestSelection.curiosityState() : null;
  }
  static personalizationFlowStore(): PersonalizationFlowController {
    if (!Runtime.personalizationFlow) {
      Runtime.personalizationFlow = new PersonalizationFlowController();
    }
    return Runtime.personalizationFlow;
  }
  static async personalizationOpen(showInterestsOnly: boolean = false): Promise<PersonalizationFlowUi> {
    assertCapability('interest_selection');
    const store = await Runtime.interestStore();
    await store.refresh();
    store.resetCuriositySelecting();
    const flow = Runtime.personalizationFlowStore();
    return flow.open(showInterestsOnly, store.uiState().totalSelectedCount);
  }
  static personalizationUi(): PersonalizationFlowUi | null {
    return Runtime.personalizationFlow ? Runtime.personalizationFlow.ui() : null;
  }
  static personalizationSyncSelectedCount(): PersonalizationFlowUi | null {
    if (!Runtime.personalizationFlow || !Runtime.interestSelection) return Runtime.personalizationUi();
    Runtime.personalizationFlow.setSelectedCount(Runtime.interestSelection.uiState().totalSelectedCount);
    return Runtime.personalizationFlow.ui();
  }
  static personalizationSelectionBar(): SelectionBottomBarState {
    const count = Runtime.interestSelection ? Runtime.interestSelection.uiState().totalSelectedCount : 0;
    if (Runtime.personalizationFlow) Runtime.personalizationFlow.setSelectedCount(count);
    return selectionBottomBarState(count);
  }
  static personalizationSkip(): PersonalizationFinishResult {
    return Runtime.personalizationFlowStore().skip();
  }
  static personalizationNext(): PersonalizationNextResult {
    Runtime.personalizationSyncSelectedCount();
    return Runtime.personalizationFlowStore().next();
  }
  static personalizationComplete(): PersonalizationFinishResult {
    Runtime.personalizationSyncSelectedCount();
    return Runtime.personalizationFlowStore().complete();
  }
  static async personalizationBeginBuilding(): Promise<CuriosityUiState> {
    const flow = Runtime.personalizationFlowStore().ui();
    if (flow.finish && flow.finish.launchExploreFeedBuilding) {
      Runtime.personalizationFlowStore().tickBuilding(0);
    }
    return (await Runtime.interestStore()).beginExploreFeedBuilding();
  }
  static personalizationTickBuilding(elapsedMs: number): ExploreFeedBuildingTick {
    return Runtime.personalizationFlowStore().tickBuilding(elapsedMs);
  }
  static personalizationSetHomePreference(type: 'COMMUNITY' | 'PERSONALIZED'): HomePreferenceScreenState {
    return Runtime.personalizationFlowStore().setHomePreferenceType(type);
  }
  static personalizationSetHomePreview(
    communityItems: HomePreferencePreviewContent[],
    personalizedItems: HomePreferencePreviewContent[]
  ): HomePreferenceScreenState {
    return Runtime.personalizationFlowStore().setHomePreferencePreview(communityItems, personalizedItems);
  }
  static async interestRefresh(): Promise<InterestUiState> {
    return (await Runtime.interestStore()).refresh();
  }
  static async interestLoadInitial(): Promise<InterestUiState> {
    const store = await Runtime.interestStore();
    const snapshot = Runtime.library.snapshot();
    // HistoryEntryWithImage ⋈ PageImage fields already on Library history rows.
    return store.loadInitialArticlesFromLibrary(snapshot.history || [], snapshot.saved || []);
  }
  static async interestBeginBuilding(): Promise<CuriosityUiState> {
    return (await Runtime.interestStore()).beginExploreFeedBuilding();
  }
  static async interestAdvanceBuilding(): Promise<CuriosityUiState> {
    return (await Runtime.interestStore()).advanceExploreFeedBuilding();
  }
  static async interestResetCuriosity(): Promise<CuriosityUiState> {
    return (await Runtime.interestStore()).resetCuriositySelecting();
  }
  static async interestToggleTopic(topicId: string, topicArticles: InterestPageTitle[] = []): Promise<InterestUiState> {
    const store = await Runtime.interestStore();
    const alreadySelected = store.selectedTopicIds().indexOf(topicId) >= 0;
    let pages = topicArticles.slice();
    // Selecting a topic without caller pages → live articletopic: search (Android getArticlesByTopic).
    if (!alreadySelected && pages.length === 0) {
      const topic = articleTopicById(topicId);
      if (!topic) throw new Error('Unknown interest topic: ' + topicId);
      pages = await Runtime.api.articlesByTopic(store.language(), topic.queryTopicId);
    }
    return store.toggleTopic(topicId, pages);
  }
  static async interestArticlesByTopic(topicId: string): Promise<InterestPageTitle[]> {
    const topic = articleTopicById(topicId);
    if (!topic) throw new Error('Unknown interest topic: ' + topicId);
    const store = await Runtime.interestStore();
    return Runtime.api.articlesByTopic(store.language(), topic.queryTopicId);
  }
  static async interestToggleArticle(page: InterestPageTitle): Promise<InterestUiState> {
    return (await Runtime.interestStore()).toggleArticle(page);
  }
  static async interestDeselectAll(): Promise<InterestUiState> {
    return (await Runtime.interestStore()).deselectAllInterests();
  }
  static interestHasTopics(): boolean {
    return Runtime.interestSelection ? Runtime.interestSelection.hasAnyTopics() : false;
  }
  static interestHasArticles(): boolean {
    return Runtime.interestSelection ? Runtime.interestSelection.hasAnyArticles() : false;
  }
  static interestUpdated(): boolean {
    return Runtime.interestSelection ? Runtime.interestSelection.interestsUpdated : false;
  }
  static forYouModulesCacheValue(): string {
    return Runtime.forYouModulesCache;
  }
  // r/50603 Save Article sheet body (version-spread). Not full Compose Saved-tab parity.
  private static saveSheet: SaveArticleSheetController | null = null;
  private static saveSheetPreparation:DownloadPreparation|null=null;
  static async openSaveArticleSheet(page: Article): Promise<SaveArticleSheetUiState> {
    // Initialization outlives the immediate presenter action, but must drain
    // before the UI hands its single-writer lease to a background worker.
    Runtime.beginOperation();
    Runtime.saveSheet?.close();
    Runtime.finishDownloadPreparation(Runtime.saveSheetPreparation);
    Runtime.saveSheet = new SaveArticleSheetController(Runtime.library, page, new MediaWikiRedirectResolver(Runtime.api));
    const sheet=Runtime.saveSheet;
    const preparation=Runtime.beginDownloadPreparation(Runtime.library.snapshot().settings.downloadSaved);
    Runtime.saveSheetPreparation=preparation;
    try {
      await sheet.open();
      if(Runtime.saveSheet===sheet)await Runtime.updateSaveSheetOffline(sheet.currentArticle());
      return sheet.uiState();
    } finally {Runtime.finishDownloadPreparation(preparation);Runtime.endOperation();if(Runtime.saveSheet===sheet){Runtime.saveSheetPreparation=null;Runtime.changed();}}
  }
  private static async updateSaveSheetOffline(page:Article):Promise<void> {
    await Runtime.reconcileOffline();
    const state=Runtime.library.snapshot(),document=Runtime.activeDocument;
    if(state.settings.downloadSaved && Runtime.savedDownloads?.allows(page,state.saved)!==false && state.saved.some((entry)=>pageKey(entry.page)===pageKey(page)) && document && pageKey(document.page)===pageKey(page) && (!page.revision || page.revision===document.page.revision)){
      await Runtime.offline.enqueue(document,Runtime.api.origin(page.language));Runtime.offline.start();
    }
  }
  static saveArticleSheetState(): SaveArticleSheetUiState | null {
    return Runtime.saveSheet ? Runtime.saveSheet.uiState() : null;
  }
  static async saveArticleToggleSaved(): Promise<SaveArticleSheetEvent> {
    if (!Runtime.saveSheet) throw new Error('Save article sheet is not open');
    const sheet=Runtime.saveSheet,event=await sheet.toggleSaved();
    if(event.kind!=='show_unsave_confirmation')await Runtime.updateSaveSheetOffline(sheet.currentArticle());
    return event;
  }
  static async saveArticleConfirmUnsave(listIds: number[]): Promise<SaveArticleSheetEvent> {
    if (!Runtime.saveSheet) throw new Error('Save article sheet is not open');
    const sheet=Runtime.saveSheet,event=await sheet.confirmUnsave(listIds);
    await Runtime.updateSaveSheetOffline(sheet.currentArticle());return event;
  }
  static async saveArticleRequestNewCollection(): Promise<SaveArticleSheetEvent> {
    if (!Runtime.saveSheet) throw new Error('Save article sheet is not open');
    return Runtime.saveSheet.requestNewCollection();
  }
  static async saveArticleCreateCollection(title: string, description: string = ''): Promise<SaveArticleSheetEvent> {
    if (!Runtime.saveSheet) throw new Error('Save article sheet is not open');
    const sheet=Runtime.saveSheet,event=await sheet.createCollection(title, description);
    await Runtime.updateSaveSheetOffline(sheet.currentArticle());return event;
  }
  static async saveArticleToggleCollection(collectionId: number): Promise<SaveArticleSheetEvent | undefined> {
    if (!Runtime.saveSheet) throw new Error('Save article sheet is not open');
    const sheet=Runtime.saveSheet,event=await sheet.toggleInCollection(collectionId);
    if(event && (event.kind==='article_added_to_collection' || event.kind==='article_removed_from_collection'))await Runtime.updateSaveSheetOffline(sheet.currentArticle());
    return event;
  }
  static closeSaveArticleSheet(): void {
    Runtime.saveSheet?.close();
    Runtime.finishDownloadPreparation(Runtime.saveSheetPreparation);Runtime.saveSheetPreparation=null;
    Runtime.saveSheet = null;
  }
  // r/50585→r/50603 app/topics later-only body (version-spread). PCS pcs:topics ingest scoped.
  private static pageTopics: PageTopicStore | null = null;
  static articleTopics(): ArticleTopic[] {
    if (!capabilityEnabled('article_topics')) return [];
    return ARTICLE_TOPICS.slice();
  }
  static articleTopic(topicId: string): ArticleTopic | null {
    return articleTopicById(topicId);
  }
  static articleTopicForQuery(queryTopicId: string): ArticleTopic | null {
    return articleTopicByQueryId(queryTopicId);
  }
  static articleTopicForTaxon(taxonId: string): ArticleTopic | null {
    return articleTopicByTaxonId(taxonId);
  }
  static async pageTopicStore(): Promise<PageTopicStore> {
    if (!Runtime.pageTopics) {
      Runtime.pageTopics = new PageTopicStore(
        new StoragePageTopicPersistence(new NativeStateStorage(Runtime.context.filesDir, 'page-topics.json'))
      );
      await Runtime.pageTopics.refresh();
    }
    return Runtime.pageTopics;
  }
  static pageTopicSnapshot(): PageTopic[] {
    return Runtime.pageTopics ? Runtime.pageTopics.snapshot() : [];
  }
  static async upsertPageTopics(
    entry: PageTopicEntry,
    scores: TopicScore[]
  ): Promise<PageTopic[]> {
    return (await Runtime.pageTopicStore()).upsertFromMetadata(entry, scores);
  }
  static async findPageTopics(lang: string, namespace: string, apiTitle: string): Promise<PageTopic[]> {
    return (await Runtime.pageTopicStore()).findTopicsFor(lang, namespace, apiTitle);
  }
  static pcsTopicsFromHtml(html: string): TopicScore[] {
    return extractPcsTopicsFromHtml(html);
  }
  static mappedTopicIdsFromHtml(html: string): TopicScore[] {
    return mapTaxonScoresToTopicIds(extractPcsTopicsFromHtml(html));
  }
  static pageTopicEntryForArticle(page: Article): PageTopicEntry {
    const namespace = page.namespace === undefined || page.namespace === null ? '0' : String(page.namespace);
    return pageTopicEntry(page.language, namespace, apiTitleOf(page.title));
  }
  /** Android: persist PageMetadata.topics whenever an article is viewed. */
  static async ingestDocumentTopics(document: ArticleDocument): Promise<PageTopic[]> {
    if (!capabilityEnabled('article_topics')) return [];
    if (!document || !document.html) return [];
    const entry = Runtime.pageTopicEntryForArticle(document.page);
    return (await Runtime.pageTopicStore()).ingestFromHtml(entry, document.html);
  }
  static historyReadEntries(snapshot: LibraryState = Runtime.library.snapshot()): HistoryReadEntry[] {
    const out: HistoryReadEntry[] = [];
    (snapshot.history || []).forEach((entry) => {
      const namespace = entry.page.namespace === undefined || entry.page.namespace === null
        ? '0'
        : String(entry.page.namespace);
      out.push(historyReadEntry(
        entry.page.language,
        namespace,
        apiTitleOf(entry.page.title),
        entry.visited || 0,
        snapshot.pageReadingSeconds?.[pageKey(entry.page)] === undefined ? (entry.timeSpentSec || 0) : snapshot.pageReadingSeconds[pageKey(entry.page)]
      ));
    });
    return out;
  }
  static async topTopicsByArticleCount(startMillis: number, endMillis: number, limit: number = 10): Promise<TopicReadStats[]> {
    const store = await Runtime.pageTopicStore();
    return store.topByArticleCount(Runtime.historyReadEntries(), startMillis, endMillis, limit);
  }
  static async topTopicsByTimeSpent(startMillis: number, endMillis: number, limit: number = 10): Promise<TopicReadStats[]> {
    const store = await Runtime.pageTopicStore();
    return store.topByTimeSpent(Runtime.historyReadEntries(), startMillis, endMillis, limit);
  }
  private static async flushVisitTimeSpent(): Promise<void> {
    if (!Runtime.activeDocument || !Runtime.visitStartedAt) return;
    const elapsed = (Date.now() - Runtime.visitStartedAt) / 1000;
    Runtime.visitStartedAt = 0;
    if (elapsed >= 1) {
      await Runtime.library.addReadingTime(Runtime.activeDocument.page, elapsed);
    }
  }
  static async open(page: Article, newTab: boolean = false, refresh: boolean = false, source:number = 2): Promise<ArticleDocument> {
    await Runtime.flushVisitTimeSpent();
    await Runtime.flushReadingPosition();
    const loaded=await readArticle(page,Runtime.api,Runtime.offline),document=loaded.document;
    Runtime.readingOffline=loaded.offline;
    const settings=Runtime.library.snapshot().settings;
    const isSaved=Runtime.library.snapshot().saved.some((entry)=>pageKey(entry.page)===pageKey(document.page));
    if(!loaded.offline&&isSaved&&((settings.downloadSaved && Runtime.savedDownloads?.allows(page,Runtime.library.snapshot().saved)!==false)||Runtime.offline.available(page))){
      await Runtime.offline.enqueue(document,Runtime.api.origin(document.page.language));Runtime.offline.start();
    }
    const previousVisit=Runtime.library.history().find((entry)=>pageKey(entry.page)===pageKey(document.page));
    const sameRefresh=refresh && Runtime.activeDocument!==null && Runtime.activeDocument!==undefined && pageKey(Runtime.activeDocument.page)===pageKey(document.page);
    Runtime.activeDocument = document;
    Runtime.readingPosition = previousVisit?.scrollY || 0;
    await Runtime.library.recordVisit(document.page,source,sameRefresh && previousVisit ? previousVisit.visited : Date.now()); await Runtime.library.navigatePage(document.page, newTab);
    Runtime.visitStartedAt = Date.now();
    try {
      await Runtime.ingestDocumentTopics(document);
    } catch (error) {
      console.warn('page topic ingest: ' + (error as Error).message);
    }
    try { await Runtime.challengeOpenArticle(); } catch (error) { console.warn((error as Error).message); }
    return document;
  }
  static updateReadingPosition(position: number): void {
    if (!Runtime.foreground || !Number.isFinite(position) || position < 0) return;
    Runtime.readingPosition = position;
    if (Runtime.positionTimer >= 0) clearTimeout(Runtime.positionTimer);
    Runtime.positionTimer = setTimeout(() => {
      Runtime.positionTimer = -1;
      if (Runtime.foreground) Runtime.flushReadingPosition().catch((error: Error) => console.error(error.message));
    }, 1000);
  }
  private static async flushReadingPosition(): Promise<void> {
    if (Runtime.positionTimer >= 0) { clearTimeout(Runtime.positionTimer); Runtime.positionTimer = -1; }
    if (Runtime.activeDocument) await Runtime.library.readingPosition(Runtime.activeDocument.page, Runtime.readingPosition);
  }
  static async resource(url: string): Promise<DownloadReply> {
    const document = Runtime.activeDocument;
    const record = Runtime.offline.record(url, document?.page || null, document?.page.revision || 0);
    if (record) { const bytes = Runtime.resources.read(record); if (bytes) return { bytes, mime: record.mime, text: '' }; }
    if (Runtime.readingOffline) throw new Error('Resource is unavailable offline');
    return Runtime.http.download(url);
  }
  static async mediaDetails(title: string, video: boolean = false): Promise<MediaDetails> {
    if (!Runtime.activeDocument) throw new Error('Open an article first');
    const document=Runtime.activeDocument,url=mediaInfoUrl(document.page,title,video),record=Runtime.offline.record(url,document.page,document.page.revision);
    if(record && await Runtime.resources.verify(record)){
      const data=Runtime.resources.read(record);if(data)return parseMediaInfo(new util.TextDecoder('utf-8',{fatal:true}).decodeToString(new Uint8Array(data)),title);
    }
    const key = 'media:' + Runtime.activeDocument.page.language + ':' + title;
    if (Runtime.readingOffline) { const stored = await Runtime.documents.read(key); if (stored) return JSON.parse(stored) as MediaDetails; throw new Error('Update this article download to include image attribution.'); }
    const details = await Runtime.api.mediaDetails(Runtime.activeDocument.page, title, video);
    await Runtime.documents.write(key, JSON.stringify(details)); return details;
  }
  static async download(page: Article,allowMetered:boolean=false): Promise<void> {
    const preparation=Runtime.beginDownloadPreparation(true);
    try {
    await Runtime.library.setDownloadRequested(page,true);
    const forcedSave=allowMetered || !Runtime.library.snapshot().settings.downloadSaved;
    await Runtime.savedDownloads?.request(page,false,forcedSave);
    await Runtime.downloadTransport.checkNetwork(forcedSave);
    const document = await Runtime.api.article(page); await Runtime.offline.enqueue(document, Runtime.api.origin(page.language),forcedSave); Runtime.offline.start();
    } finally {Runtime.finishDownloadPreparation(preparation);}
  }
  static async removeDownload(page: Article): Promise<void> { await Runtime.library.setDownloadRequested(page,false);await Runtime.savedDownloads?.exclude(page);await Runtime.offline.remove(pageKey(page)); await Runtime.library.setOffline(page, false); }
  static savedDownloadTasks():SavedDownloadIntent[] {
    if(!Runtime.savedDownloads)return [];
    const saved=Runtime.library.snapshot().saved,keys=new Set<string>(),requested=new Map<string,boolean>(),jobs=new Set<string>(Runtime.offline.snapshot().map((job)=>job.key));
    saved.forEach((entry)=>{const key=pageKey(entry.page);keys.add(key);if(entry.downloadRequested!==undefined)requested.set(key,(requested.get(key) || false) || entry.downloadRequested);});
    return Runtime.savedDownloads.snapshot().filter((entry)=>(Runtime.library.snapshot().settings.downloadSaved || entry.forcedSave===true) && !entry.excluded && requested.get(entry.key)!==false && keys.has(entry.key) && !jobs.has(entry.key));
  }
  static async needsMobileDownloadConfirmation():Promise<boolean> {
    return !!Runtime.library.snapshot().settings.downloadWifiOnly && !await Runtime.downloadTransport.isOnWifi();
  }
  static async requestSelectedOffline(keys:string[],allowMetered:boolean=false):Promise<void> {
    const pages=new Map<string,Article>();
    Runtime.library.snapshot().saved.forEach((entry)=>{const key=pageKey(entry.page);if(keys.includes(key))pages.set(key,entry.page);});
    const forcedSave=allowMetered || !Runtime.library.snapshot().settings.downloadSaved;
    const pageEntries = Array.from(pages.entries());
    for(let idx = 0; idx < pageEntries.length; idx++){
      const key = pageEntries[idx][0];
      const page = pageEntries[idx][1];
      await Runtime.library.setDownloadRequested(page,true);await Runtime.savedDownloads?.request(page,false,forcedSave);
      const job=Runtime.offline.snapshot().find((entry)=>entry.key===key);
      if(job){await Runtime.offline.enqueue(job.document,Runtime.api.origin(page.language),forcedSave);if(['failed','waiting','cancelled'].includes(job.status))await Runtime.offline.retry(key);}
    }
    Runtime.savedDownloads?.start(Runtime.savedDownloadEnvironment());Runtime.offline.start();
  }
  static async removeSelectedOffline(keys:string[]):Promise<void> {
    const pages=new Map<string,Article>();Runtime.library.snapshot().saved.forEach((entry)=>{if(keys.includes(pageKey(entry.page)))pages.set(pageKey(entry.page),entry.page);});
    for(const page of pages.values())await Runtime.removeDownload(page);
  }
  static async retrySavedDownload(page:Article,allowMetered:boolean=false):Promise<void> {
    await Runtime.library.setDownloadRequested(page,true);
    const previous=Runtime.savedDownloads?.snapshot().find((entry)=>entry.key===pageKey(page));
    await Runtime.savedDownloads?.request(page,false,allowMetered || previous?.forcedSave===true || !Runtime.library.snapshot().settings.downloadSaved);Runtime.savedDownloads?.start(Runtime.savedDownloadEnvironment());
  }
  static async external(url: string): Promise<void> {
    if (!/^https?:\/\//.test(url)) throw new Error('Unsupported link');
    await Runtime.context.startAbility({ action: 'ohos.want.action.viewData', uri: url });
  }
  static async definitions(term:string,language:string):Promise<DefinitionUsage[]> {return definitions(Runtime.http,term,language);}
  static async copyText(text:string):Promise<void> {await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN,text));}
  static async shareText(title:string,text:string):Promise<void> {
    const data=new systemShare.SharedData({utd:uniformTypeDescriptor.UniformDataType.PLAIN_TEXT,content:text,title});
    await new systemShare.ShareController(data).show(Runtime.context,{previewMode:systemShare.SharePreviewMode.DETAIL});
  }
  static async shareArticle(page:Article,text:string=''):Promise<void> {
    const data=new systemShare.SharedData({utd:uniformTypeDescriptor.UniformDataType.PLAIN_TEXT,content:quotedArticle(page,text),title:page.title});
    await new systemShare.ShareController(data).show(Runtime.context,{previewMode:systemShare.SharePreviewMode.DETAIL});
  }
  static async shareImage(url:string,title:string,descriptionUrl:string):Promise<void> {
    if(!trustedResource(url))throw new Error('Unsupported image source');
    const reply=await Runtime.resource(url);
    if(!reply.mime.startsWith('image/'))throw new Error('This resource is not an image');
    await ImageShare.show(Runtime.context,reply.bytes,title,descriptionUrl);
  }
  static async saveMedia(details:MediaDetails,title:string):Promise<string> {
    const target=mediaDownload(details,title),document=Runtime.activeDocument;
    const record=Runtime.offline.record(target.url,document?.page || null,document?.page.revision || 0);
    if(record && await Runtime.resources.verify(record))return await MediaSave.saveFromPath(Runtime.context,target.filename,Runtime.resources.localPath(record))?'Media file saved':'Media save cancelled';
    const existing=Runtime.mediaDownloads.snapshot().find((job)=>job.url===target.url && job.status==='ready');
    if(existing)return await Runtime.mediaDownloads.save(existing.id)?'Media file saved':'Media save cancelled';
    if(Runtime.readingOffline)throw new Error('This original media file is not available offline');
    await Runtime.mediaDownloads.enqueue(details,title);return 'Media download started';
  }
  static async save(document: ArticleDocument, listId: number): Promise<void> {
    await Runtime.library.save(document.page, listId);
    if (Runtime.library.snapshot().settings.downloadSaved && Runtime.savedDownloads?.allows(document.page,Runtime.library.snapshot().saved)!==false) {
      await Runtime.offline.enqueue(document, Runtime.api.origin(document.page.language)); Runtime.offline.start();
    }
  }
  static async reconcileOffline(): Promise<void> {
    const saved = Runtime.library.snapshot().saved;
    await Runtime.savedDownloads?.reconcile(saved,Runtime.library.snapshot().settings.downloadSaved);
    await Runtime.offline.retain(retainedDownloadKeys(saved));
    // Old text-only caches never count as a complete offline download.
    for (const item of saved) {
      const ready = Runtime.offline.available(item.page);
      if (item.offline !== ready) await Runtime.library.setOffline(item.page, ready);
      if (!ready) await Runtime.documents.remove(pageKey(item.page));
    }
    if(Runtime.foreground || Runtime.transfer.active || Runtime.preparingDownloads>0)Runtime.savedDownloads?.start(Runtime.savedDownloadEnvironment());
  }
  private static async syncOfflineFlags(): Promise<void> {
    for (const item of Runtime.library.snapshot().saved) {
      const ready = Runtime.offline.available(item.page);
      if (item.offline !== ready) await Runtime.library.setOffline(item.page, ready);
    }
  }
}
