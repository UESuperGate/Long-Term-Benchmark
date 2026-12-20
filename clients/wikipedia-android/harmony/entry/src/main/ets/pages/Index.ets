import { readerObservationEnabled } from '../core/ReaderObservationConfig';
import { readerObservationScript } from '../core/ReaderObservation';
import { appendReaderObservation } from '../platform/ReaderObservation';
import { RevisionContext, canThank, canUndo, canRollback, revisionUrl } from '../core/RevisionActions';
import { DescriptionDraft, descriptionEditable, commonsCaptionEditable, localDescription, validateDescription } from '../core/Descriptions';
import { PlacesView } from '../platform/PlacesView';
import { YearInReviewMap } from '../platform/YearInReviewMap';
import { ImageShare } from '../platform/ImageShare';
import { common } from '@kit.AbilityKit';
import componentSnapshot from '@ohos.arkui.componentSnapshot';
import { MediaDownloadRow, MediaJobView } from '../platform/MediaDownloadRow';
import { SavedDownloadIntent } from '../core/SavedDownloads';
import { webVideo, videoHtml, videoMessage, videoSeekScript, videoToggleFullscreenScript, videoCaptionsToggleScript } from '../core/VideoPlayer';
import { MediaEventBridge } from '../platform/MediaEventBridge';
import { resolvedTheme, darkTheme, palette, readerAppearance } from '../core/Appearance';
import { onboardingTitles, onboardingDescriptions, onboardingLinks } from '../core/Onboarding';
import { hcaptchaHtml, captchaResult } from '../core/HCaptcha';
import { NotificationItem, NotificationLink, NotificationCategory, notificationCategories, notificationKey, notificationRead, filterNotifications } from '../core/Notifications';
import {
  DONATION_REMINDER_READ_FREQUENCY_OPTIONS,
  DonationReminderConfig,
  defaultDonationReminderConfig,
  dismissDonationReminder,
  parseDonateAmount,
  resolveDonateCampaignId,
  resolveDonateFlowAction
} from '../core/Donate';
import { V3_AMOUNT_PRESETS, V3_FREQUENCY_PRESETS } from '../core/DonationReminderV3';
import { WikiNetworkError } from '../core/MediaWiki';
import webview from '@ohos.web.webview';
import { BusinessError } from '@ohos.base';
import { languageCodes, languageNames } from '../core/LanguageData';
import { LanguageCount, validLanguage } from '../core/WikiModel';
import { Runtime } from '../app/Runtime';
import { HistoryGroup, HistorySource, feedHistorySource, historyGroups, historyTitle } from '../core/History';
import { Article, ArticleDocument, BrowserTab, ReadingList, SavedPage, HistoryPage, Draft, Revision, DiffItem, DiffSegment, LanguageLink, Settings, MediaItem, MediaDetails, escapeHtml, pageKey, htmlText, articleDisplayTitle } from '../core/WikiModel';
import { diffSegments } from '../core/Diff';
import { readerHtml, resolveResource, trustedResource, scrollToAnchorScript, returnToCitationNoteScript, sectionHasReferenceList,
  expandForArticleFindScript } from '../core/Reader';
import { PageReference, ReferenceBackLinks, pageReferences, parseReferencePayload, readReferenceBackLinksScript,
  readReferencePayloadScript, referenceBackLinks, referenceBody, referenceLabel } from '../core/ReaderReferences';
import { PageIssue, pageIssuesFromHtml, parsePageIssuesPayload, pageIssueBody, readPageIssuesPayloadScript } from '../core/PageIssues';
import { readerEvent, editingSection } from '../core/ReaderActions';
import { parseSelection, selectionSection, readSelectionScript, quotedArticle, articleUrl } from '../core/ReaderSelection';
import { DefinitionUsage, Definition, DefinitionSpan } from '../core/Definitions';
import { articleLink } from '../core/ArticleLink';
import { OfflineJob } from '../core/Offline';
import { mediaImage, mediaVideo, imageTitle, gallerySelection } from '../core/Media';
import {
  ActivityTabCustomization,
  EditingInsightsSummary,
  TimelineEntrySummary,
  buildEditingInsights,
  buildTimelineSummaries,
  defaultActivityTabCustomization
} from '../core/ActivityTab';
import { EditingSuggestionsQueue, PageSummaryForEdit, preferredSuggestionThumbUrl } from '../core/SuggestedEdits';
import { formatErrorViewState } from '../core/ViewHelpers';
import { EvergreenAccountController, MemoryEvergreenPrefsPersistence } from '../core/EvergreenAccount';
import { HomeReadAloudStore } from '../core/HomeReadAloud';
import { NotificationExperimentStore } from '../core/NotificationExperiment';
import display from '@ohos.display';
import { TalkItem, PageRef, TalkDraft, TalkTemplate } from '../core/WikiModel';
import { WikiSection } from '../core/WikiModel';
import { PageSummary } from '../core/WikiModel';
import { ActivityItem, ActivityBatch, WatchFilters, ContributorStats } from '../core/WikiModel';
import { defaultWatchFilters, filterActivity, activityIsLog, activityLogLabel, activitySummary, activityIdentity, contributionNamespaces } from '../core/Activity';
import { FeedCard, FeedPreference, defaultFeedPreferences, visibleFeedCards, previousFeedDate } from '../core/Feed';
import { talkReplies, talkTopics, talkText, talkHtml, talkVersion, exampleTalkTemplates, talkPreviewSource, talkMessageSource } from '../core/Talk';
import {
  COMMUNITY_MODULES,
  FOR_YOU_MODULES,
  FeedConfigurationItem,
  isModuleVisible
} from '../core/HomeFeedSettings';
import {
  CommunityCardItem,
  ForYouCardItem,
  ForYouModuleItem,
  HomeFeedPage,
  homeFeedPage
} from '../core/HomeFeed';
import {
  CommunityModuleGroup,
  ForYouPagerState,
  HomeScreenDaySection,
  ModuleChromeView,
  communityModuleContainers,
  createForYouPager,
  forYouModuleTitle,
  forYouPagerCurrent,
  forYouPagerIndicator,
  forYouPagerNext,
  forYouPagerPageCount,
  forYouPagerPrev,
  homeScreenCommunitySections,
  homeScreenDayLabel,
  moduleChromeForGroup
} from '../core/FeedModuleUi';
import { SaveArticleSheetEvent, SaveCollectionUiModel, MAX_READING_LISTS_LIMIT } from '../core/SaveArticleSheet';
import { SavedCollectionsController } from '../core/SavedCollections';
import {
  ArticleTopic,
  TopicReadStats,
  TopicScore,
  pageTopicEntry,
  topicScore
} from '../core/ArticleTopics';
import {
  HomePreferencePreviewContent,
  InterestPageTitle,
  OnboardingTopic,
  PersonalizationNextResult
} from '../core/FeedPersonalization';
import { ChallengeFormBinding } from '../core/ReadingChallenge';
import { YIR_YEAR, YirMapData, YirOpenOptions, YirSlide } from '../core/YearInReview';

function emptyArticle(): Article { return { language: 'en', title: '', pageId: 0, description: '', thumbnail: '', revision: 0 }; }
interface CategoryNavigation {page:Article;members:Article[];continuation:string;subcategories:boolean;}

@Entry
@Component
struct Index {
  @State mediaDownloads:MediaJobView[]=[];
  @State preparingDownloads:SavedDownloadIntent[]=[];
  @State mediaDownloadError:string='';
  @State placesInitial:Article|null=null;
  private placesArticleKey:string='';
  @State placesManagePage:Article=emptyArticle();
  @State placesRemoveIds:number[]=[];
  @State placesLists:ReadingList[]=[];
  private transferReturn:string='List';
  @State introduction:boolean=false;
  @State introductionPage:number=0;
  @State languageQuery:string='';
  private introductionPager:SwiperController=new SwiperController();
  @State ready: boolean = false;
  @State busy: boolean = false;
  @State error: string = '';
  @State notice: string = '';
  @State definitionTerm:string='';
  @State definitionItems:DefinitionUsage[]=[];
  @State referenceItems:PageReference[]=[];
  @State referenceIndex:number=0;
  @State referenceListMode:boolean=false;
  @State private citationBackLinks:ReferenceBackLinks|null=null;
  @State private citationPosition:number=0;
  @State pageIssueItems:PageIssue[]=[];
  @State selectedQuote:string='';
  @State linkPreviews:boolean=true;
  @State loginKind:string='password';
  @State registration:boolean=false;
  @State registrationEmail:string='';
  @State registrationChallenge:string='';
  @State registrationUsernameNotice:string='';
  private usernameTimer:number=-1;
  private usernameVersion:number=0;
  @State notifications:NotificationItem[]=[];
  @State notificationContinuation:string='';
  @State notificationQuery:string='';
  @State notificationUnread:boolean=false;
  @State notificationMentions:boolean=false;
  @State notificationSelected:string[]=[];
  @State notificationCached:boolean=false;
  @State notificationSaved:number=0;
  @State notificationFiltersOpen:boolean=false;
  @State notificationExcludedWikis:string[]=[];
  @State notificationExcludedTypes:string[]=[];
  @State notificationUndo:NotificationItem[]=[];
  @State categoryParents:Article[]=[];
  @State categoryParentsMore:string='';
  @State categoryPage:Article=emptyArticle();
  @State categoryMembers:Article[]=[];
  @State categoryMore:string='';
  @State categorySubcategories:boolean=false;
  private categoryParentPage:Article=emptyArticle();
  private categoryParentsReturn:string='Article';
  private categoryReturn:string='Article';
  private categoryStack:CategoryNavigation[]=[];
  private linkReturn:string='Article';
  private categoryArticleReturn:string='';
  private articleReturnScreen:string='Explore';
  private captchaController:webview.WebviewController=new webview.WebviewController();
  private captchaStarted:boolean=false;
  @State retypedPassword:string='';
  @State captchaId:string='';
  @State captchaUrl:string='';
  @State captchaQuestion:string='';
  @State editCaptchaId:string='';
  @State editCaptchaQuestion:string='';
  @State editCaptchaWord:string='';
  @State editConflictVisible:boolean=false;
  @State pronunciationState:string='idle';
  @State pronunciationPosition:number=0;
  @State pronunciationError:string='';
  @State linkPage:Article=emptyArticle();
  private previewHistorySource:HistorySource=HistorySource.InternalLink;
  private discoverHistorySource:HistorySource=HistorySource.Random;
  @State linkSummary:PageSummary|null=null;
  private linkAnchor:string='';
  private linkVersion:number=0;
  private saveTarget:ArticleDocument|null=null;
  private saveReturn:string='Article';
  @State backgroundDownloadError:string='';
  @State @Watch('screenChanged') screen: string = 'Explore';
  private pageScroller:Scroller=new Scroller();
  private screenChanged():void {if(this.screen!=='Account')this.resetAuthentication();this.pageScroller.scrollTo({xOffset:0,yOffset:0});if(this.screen!=='Article')Runtime.pronunciation.stop().catch((error:Error)=>console.warn(error.message));}
  @State language: string = 'en';
  @State query: string = '';
  @State appLanguages:string[]=['en'];
  @State addedLanguage:string='';
  @State searchLanguage:string='';
  @State searchPlaces:boolean=false;
  @State hybridEnabled:boolean=false;
  @State hybridRequested:boolean=false;
  @State hybridMode:string='standard';
  @State hybridPhase:string='idle';
  @State hybridNotice:string='';
  @State hybridRetry:boolean=false;
  @State hybridLexical:string[]=[];
  @State hybridSemantic:string[]=[];
  @State hybridSections:string[]=[];
  @State challengeName:string='loading';
  @State challengeStreak:number=0;
  @State challengeLabel:string='Reading Challenge';
  @State challengeWidget:string='loading';
  @State challengeFormCombination:string='loading';
  @State challengeFormLayout:string='small';
  @State challengeFormSize:string='full';
  @State challengeFormCta:string='Open';
  @State challengeHostInstalled:boolean=false;
  @State challengeHostForms:number=0;
  @State challengeShowOnboarding:boolean=false;
  @State challengeShowInstall:boolean=false;
  @State yirIndicator:string='0/0';
  @State yirHeadline:string='';
  @State yirBody:string='';
  @State yirItems:string[]=[];
  @State yirAllowDonate:boolean=false;
  @State yirDonateToolbar:boolean=false;
  @State yirPhase:string='idle';
  @State yirError:string='';
  @State yirMap:YirMapData|null=null;
  @State yirMapRendered:boolean=false;
  @State yirSharing:boolean=false;
  @State donateConfig:DonationReminderConfig=defaultDonationReminderConfig();
  @State donateAmountInput:string='5';
  @State donateFrequency:number=5;
  @State donateCampaignId:string='appmenu';
  @State donateFlowAction:string='external_webpay';
  @State evergreenStatus:string='pending';
  @State evergreenImpressions:number=0;
  @State evergreenController:EvergreenAccountController|null=null;
  @State readAloudStatus:string='paused';
  @State readAloudSurface:string='idle';
  @State readAloudStore:HomeReadAloudStore|null=null;
  @State notifExpStatus:string='control';
  @State notifExpSchedule:string='';
  @State notifExpStore:NotificationExperimentStore|null=null;
  @State activityTabCustom: ActivityTabCustomization = defaultActivityTabCustomization();
  @State activityInsights: EditingInsightsSummary = { totalEdits: 0, articlesRead: 0, totalReadingSeconds: 0, savedCount: 0 };
  @State activityTimeline: TimelineEntrySummary[] = [];
  @State suggestedEditIndex: number = 0;
  @State suggestedEditQueue: EditingSuggestionsQueue = new EditingSuggestionsQueue([
    {
      title: 'Earth',
      lang: 'en',
      displayTitle: 'Earth',
      description: 'Third planet from the Sun in the Solar System',
      thumbnailUrl: '',
      extract: 'Earth is the third planet from the Sun and the only astronomical object known to harbor life.',
      timestamp: '',
      user: ''
    },
    {
      title: 'Mars',
      lang: 'en',
      displayTitle: 'Mars',
      description: 'Fourth planet from the Sun',
      thumbnailUrl: '',
      extract: 'Mars is the fourth planet from the Sun and the second-smallest planet in the Solar System.',
      timestamp: '',
      user: ''
    }
  ]);
  @State homeFeedPreference:string='COMMUNITY';
  @State homeFeedTab:string='COMMUNITY';
  @State homeFeedHidden:string[]=[];
  @State homeFeedConfig:FeedConfigurationItem[]=[];
  @State homeFeedEmptyDialog:string='';
  @State homeCommunityCards:CommunityCardItem[]=[];
  @State homeCommunityEmpty:string='';
  @State homeForYouModules:ForYouModuleItem[]=[];
  @State homeForYouEmpty:string='';
  @State homeInterestHidden:boolean=false;
  @State homeCommunityGroups:CommunityModuleGroup[]=[];
  @State homeCommunityChrome:ModuleChromeView[]=[];
  @State homeDaySections:HomeScreenDaySection[]=[];
  @State homeMultiAgeCount:number=0;
  @State homeForYouPagerIndex:number=-1;
  @State homeForYouPagerCount:number=0;
  @State homeForYouPagerIndicator:string='0/0';
  @State homeForYouPagerTitle:string='';
  @State homeForYouPagerCards:ForYouCardItem[]=[];
  private homeForYouPager:ForYouPagerState={modules:[],pageIndex:-1};
  @State saveSheetTitle:string='';
  @State saveSheetSaved:boolean=false;
  @State saveSheetCollections:SaveCollectionUiModel[]=[];
  @State saveSheetPendingUnsave:number[]=[];
  @State saveSheetEvent:string='';
  @State savedNoticeListId:number=-1;
  private savedNoticeTimer:number=-1;
  private savedNoticeDeadline:number=0;
  @State topicCatalog:ArticleTopic[]=[];
  @State topicTopStats:TopicReadStats[]=[];
  @State topicQueryLookup:string='';
  @State topicLookupResult:string='';
  @State interestTopics:OnboardingTopic[]=[];
  @State interestArticles:InterestPageTitle[]=[];
  @State interestSelectedArticles:InterestPageTitle[]=[];
  @State interestSelectedCount:number=0;
  @State interestArticlesKind:string='Success';
  @State interestUpdated:boolean=false;
  @State interestCuriosityPhase:string='selecting';
  @State interestBuildingLabel:string='';
  @State interestCanContinue:boolean=false;
  @State personalizationPage:string='CURIOSITY';
  @State personalizationPageIndex:number=0;
  @State personalizationPageCount:number=3;
  @State personalizationIndicator:string='1/3';
  @State personalizationShowSkip:boolean=true;
  @State personalizationShowIndicator:boolean=true;
  @State personalizationNextLabel:string='Next';
  @State personalizationInterestsOnly:boolean=false;
  @State personalizationBuilding:boolean=false;
  @State personalizationBuildingFinished:boolean=false;
  @State personalizationBuildingElapsed:number=0;
  @State personalizationSelectionLabel:string='';
  @State personalizationMinimumHint:string='Select at least one topic or article';
  @State personalizationShowDeselect:boolean=false;
  @State personalizationCuriosityTitle:string='What are you curious about?';
  @State personalizationCuriosityBody:string='';
  @State personalizationHomePref:string='COMMUNITY';
  @State personalizationHomeCommunityKind:string='Success';
  @State personalizationHomePersonalizedKind:string='Success';
  @State personalizationActionSource:string='feed_entry';
  private personalizationBuildingTimer:number=-1;
  @State languageCounts:LanguageCount[]=[];
  @State results: Article[] = [];
  @State feedItems: FeedCard[] = [];
  @State feedPreferences: FeedPreference[] = defaultFeedPreferences();
  @State feedDay: string = new Date().toISOString().slice(0,10);
  @State feedLoadedDay: string = '';
  @State feedLoading: boolean = false;
  @State feedError: string = '';
  @State feedCached: boolean = false;
  private feedLanguage: string = '';
  @State next: number | null = null;
  @State lists: ReadingList[] = [];
  @State saved: SavedPage[] = [];
  private savedCollections: SavedCollectionsController | null = null;
  private savedSearchTimer: number = -1;
  @State savedContentTab: string = 'ALL_ARTICLES';
  @State savedContentFilter: string = 'ALL_ARTICLES';
  @State savedContentQuery: string = '';
  @State savedContentPages: SavedPage[] = [];
  @State savedContentLists: ReadingList[] = [];
  @State savedContentSort: number = 0;
  @State deletedSavedMemberships: SavedPage[] = [];
  @State deletedListMemberships: SavedPage[] = [];
  private savedUndoTimer:number=-1;
  private listUndoTimer:number=-1;
  private savedUndoDeadline:number=0;
  private listUndoDeadline:number=0;
  @State savedRefreshing: boolean = false;
  @State saveSheetCreating: boolean = false;
  @State saveSheetNewTitle: string = '';
  @State saveSheetNewDescription: string = '';
  @State selectedPages:string[]=[];
  @State selectingPages:boolean=false;
  @State transferMove:boolean=false;
  @State history: HistoryPage[] = [];
  @State historyQuery: string = '';
  @State selectedHistory: string[] = [];
  @State deletedHistory: HistoryPage[] = [];
  @State drafts: Draft[] = [];
  @State listId: number = 0;
  @State listName: string = '';
  @State listDescription: string = '';
  @State listSort: number = 0;
  @State pageSort:number=0;
  @State readingQuery:string='';
  @State matchingLists:ReadingList[]=[];
  @State matchingPages:Article[]=[];
  @State listSyncEnabled:boolean=false;
  @State listSyncTeardownPending:boolean=false;
  @State listSyncSignedOut:boolean=false;
  @State listSyncOwner:string='';
  @State listSyncCursor:string='';
  @State listSyncError:string='';
  @State current: Article = emptyArticle();
  @State tabs: BrowserTab[] = [];
  @State contents: string[] = [];
  @State revisions: Revision[] = [];
  @State revisionContinue: string = '';
  @State talkItems: TalkItem[] = [];
  @State talkVisible: TalkItem[] = [];
  @State talkThread: TalkItem[] = [];
  @State talkTitle: string = '';
  @State talkLanguage:string='en';
  private discussionReturn:string='Article';
  @State talkQuery: string = '';
  @State talkSort: number = 4;
  @State talkSeen: string[] = [];
  @State talkSubject: string = '';
  @State talkMessage: string = '';
  @State talkCommentId: string = '';
  @State talkSubscription: boolean = false;
  @State talkSubscriptionKnown: boolean = false;
  @State talkArchives: Article[] = [];
  @State talkArchiveNext: number | null = null;
  @State talkExpanded: boolean = true;
  @State talkTemplates: TalkTemplate[] = [];
  @State talkTemplateId: number = 0;
  @State talkTemplateSubject: string = '';
  @State talkTemplateMessage: string = '';
  @State talkTemplateSelection: number[] = [];
  @State talkDeletedTemplates: TalkTemplate[] = [];
  @State talkExamples: TalkTemplate[] = [];
  private talkTopic: TalkItem | null = null;
  @State diffItems: DiffItem[] = [];
  @State diffRevision: number = 0;
  @State diffFrom:number=0;
  @State diffContext:RevisionContext|null=null;
  @State diffComment:string='';
  @State diffThanked:boolean=false;
  @State diffActionNotice:string='';
  private diffReturn: string = 'Revisions';
  @State activityItems: ActivityItem[] = [];
  @State activityQuery: string = '';
  @State activityContinue: string = '';
  @State contributionUser: string = '';
  @State contributionExcludedNamespaces:number[]=[];
  @State contributionStats:ContributorStats|null=null;
  @State contributionStatsError:string='';
  @State contributionFilter: string = '';
  @State contributionOldest: boolean = false;
  @State watchFilters: WatchFilters = defaultWatchFilters();
  @State watched: boolean = false;
  @State watchExpiry: string = '';
  @State watchDuration: string = 'never';
  @State languages: LanguageLink[] = [];
  @State username: string = '';
  @State password: string = '';
  @State account: string = '';
  @State code: string = '';
  @State loginToken: string = '';
  @State editText: string = '';
  @State descriptionPage:Article=emptyArticle();
  @State descriptionSummary:PageSummary|null=null;
  @State descriptionText:string='';
  @State descriptionOriginal:string='';
  @State descriptionComment:string='';
  @State descriptionCaption:boolean=false;
  @State descriptionDrafts:DescriptionDraft[]=[];
  private descriptionTimer:number=-1;
  @State editSummary: string = '';
  @State editRevision: number = 0;
  @State editSection: string = '';
  @State editSections: WikiSection[] = [];
  @State previewReturn: string = 'Edit';
  private previewPage: PageRef = { language:'en', title:'' };
  @State textScale: number = 100;
  @State downloadSaved: boolean = true;
  @State downloadWifiOnly: boolean = false;
  @State offlineQuotaMb: string = '512';
  @State theme: string = 'system';
  @State systemDark:boolean=false;
  @State fontFamily:string='sans-serif';
  @State dimImages:boolean=true;
  @State collapseTables:boolean=true;
  @State loadImages:boolean=true;
  @State readingFocus:boolean=false;
  @State hideReaderChrome:boolean=false;
  private readerTouchY:number=0;
  private effectiveTheme():string {return resolvedTheme(this.theme,this.systemDark);}
  private nativeTheme():CustomTheme {const colors=palette(this.effectiveTheme());return {colors:{fontPrimary:colors.primary,fontSecondary:colors.secondary,fontEmphasize:colors.link,backgroundPrimary:colors.paper,backgroundSecondary:colors.background,compBackgroundSecondary:colors.background}};}
  @State downloads: OfflineJob[] = [];
  @State findText: string = '';
  @State findVisible: boolean = false;
  @State readerMenu: boolean = false;
  @State findCount: string = '';
  @State findHasMatches: boolean = false;
  private findOpening: boolean = false;
  private findRequest: number = 0;
  @State offlineReader: boolean = false;
  @State imageUrl: string = '';
  @State videoUrl: string = '';
  @State galleryVideoFullscreen: boolean = false;
  @State galleryCaptionsOn: boolean = true;
  @State leadImage: string = '';
  @State readerOffset: number = 0;
  @State mediaItems: MediaItem[] = [];
  @State mediaIndex: number = 0;
  @State mediaTitle: string = '';
  @State mediaCaption: string = '';
  @State mediaDetails: MediaDetails | null = null;
  @State imageScale: number = 1;
  @State imageOffsetX: number = 0;
  @State imageOffsetY: number = 0;
  private galleryVersion: number = 0;
  private gestureScale: number = 1;
  private gestureX: number = 0;
  private gestureY: number = 0;
  private document: ArticleDocument | null = null;
  private controller: webview.WebviewController = new webview.WebviewController();
  private galleryVideoController:VideoController=new VideoController();
  private galleryWebController:webview.WebviewController=new webview.WebviewController();
  private galleryWebLoaded:boolean=false;
  private galleryMediaBridge:MediaEventBridge=new MediaEventBridge();
  private galleryVideoLoggedPosition:number=0;
  private previewController: webview.WebviewController = new webview.WebviewController();
  private talkController: webview.WebviewController = new webview.WebviewController();
  private talkLoaded: boolean = false;
  private talkAllowLoad: boolean = false;
  private previewHtml: string = '';
  private previewLoaded: boolean = false;
  private previewAllowLoad: boolean = false;
  private searchVersion: number = 0;
  private openVersion: number = 0;
  private anchor: string = '';
  private allowDocumentLoad: boolean = false;
  private readerStarted: boolean = false;
  private restoredPosition: boolean = false;
  private searchTimer: number = -1;
  private newTab: boolean = false;
  private tabsFromPlaces:boolean=false;

  aboutToAppear(): void { this.start(); }
  aboutToDisappear(): void {
    if(this.searchTimer>=0)clearTimeout(this.searchTimer);
    if(this.savedSearchTimer>=0)clearTimeout(this.savedSearchTimer);
    this.takeSavedRemovalUndo();this.takeSavedRemovalUndo(true);
    this.clearSavedCollectionNotice();
    Runtime.changed=()=>{};
  }
  private offerSavedRemovalUndo(entries:SavedPage[], scoped:boolean=false):void {
    this.takeSavedRemovalUndo();this.takeSavedRemovalUndo(true);
    // Frozen FeedbackUtil.LENGTH_DEFAULT: an Undo offer lasts five seconds.
    if(scoped){
      this.deletedListMemberships=entries;
      this.listUndoDeadline=entries.length?Date.now()+5000:0;
      if(entries.length)this.listUndoTimer=setTimeout(()=>{this.deletedListMemberships=[];this.listUndoTimer=-1;},5000);
    }else{
      this.deletedSavedMemberships=entries;
      this.savedUndoDeadline=entries.length?Date.now()+5000:0;
      if(entries.length)this.savedUndoTimer=setTimeout(()=>{this.deletedSavedMemberships=[];this.savedUndoTimer=-1;},5000);
    }
  }
  private takeSavedRemovalUndo(scoped:boolean=false):SavedPage[] {
    const deadline=scoped?this.listUndoDeadline:this.savedUndoDeadline;
    const entries=Date.now()<=deadline?(scoped?this.deletedListMemberships:this.deletedSavedMemberships).slice():[];
    if(scoped){
      if(this.listUndoTimer>=0)clearTimeout(this.listUndoTimer);
      this.listUndoTimer=-1;this.listUndoDeadline=0;this.deletedListMemberships=[];
    }else{
      if(this.savedUndoTimer>=0)clearTimeout(this.savedUndoTimer);
      this.savedUndoTimer=-1;this.savedUndoDeadline=0;this.deletedSavedMemberships=[];
    }
    return entries;
  }
  onBackPress(): boolean {
    if(this.introduction){
      if(this.screen==='Onboarding languages'){this.action(async()=>{await this.settings();this.screen='Onboarding';});return true;}
      if(this.screen==='Account'){this.screen='Onboarding';return true;}
      if(this.introductionPage>0){this.introductionPager.showPrevious();return true;}
      return false;
    }
    if (this.screen === 'Explore') return false;
    if(this.screen==='Tabs'&&this.tabsFromPlaces){this.tabsFromPlaces=false;this.screen='Places';return true;}
    if (this.screen === 'Preview') { this.screen = this.previewReturn; return true; }
    if (this.screen === 'Link preview') {this.linkVersion++;this.screen=this.linkReturn;return true;}
    if(this.screen==='Categories'){this.screen=this.categoryParentsReturn;return true;}
    if(this.screen==='Category'){
      const previous=this.categoryStack.pop();if(previous){this.categoryPage=previous.page;this.categoryMembers=previous.members;this.categoryMore=previous.continuation;this.categorySubcategories=previous.subcategories;}else this.screen=this.categoryReturn;return true;
    }
    if(this.screen==='Places remove lists'){this.screen='Places';return true;}
    if(this.screen==='Transfer articles'&&this.transferReturn==='Places'){this.screen='Places';return true;}
    if(this.screen==='Add selected to collection'){this.selectedPages=[];this.screen='Saved';return true;}
    if (this.screen === 'Save to list') {this.screen=this.saveReturn;this.saveTarget=null;return true;}
    if (this.screen === 'Save article sheet') {Runtime.closeSaveArticleSheet();this.screen=this.saveReturn;this.saveTarget=null;return true;}
    if (this.screen === 'Home feed community' || this.screen === 'Home feed for you' || this.screen === 'Home feed configuration') {this.screen='Home feed settings';return true;}
    if (this.screen === 'Home') {this.screen='More';return true;}
    if (this.screen === 'Home feed settings') {this.screen='More';return true;}
    if (this.screen === 'Reading challenge') {this.screen='More';return true;}
    if (this.screen === 'Year in review') {this.screen='More';return true;}
    if (this.screen === 'Donate') { this.screen = 'More'; return true; }
    if (this.screen === 'Article topics') {this.screen='More';return true;}
    if (this.screen === 'Feed interests') {this.screen='More';return true;}
    if (this.screen === 'Edit sections') { this.screen = 'Article'; return true; }
    if (this.screen === 'Diff') { this.screen = this.diffReturn; return true; }
    if (this.screen === 'Watch page') { this.screen = 'Article'; return true; }
    if (this.screen === 'Discussion') {this.screen=this.discussionReturn;return true;}
    if (this.screen === 'Talk thread') { this.screen = 'Discussion'; return true; }
    if (this.screen === 'Talk compose') { this.action(async () => { await this.keepTalkDraft(); this.screen = this.talkCommentId ? 'Talk thread' : 'Discussion'; this.talkLoaded = false; }); return true; }
    if (this.screen === 'Talk archives') { this.screen = 'Discussion'; return true; }
    if (this.screen === 'Talk templates') { this.screen = 'Talk compose'; return true; }
    if (this.screen === 'Talk examples') { this.screen = 'Talk templates'; return true; }
    if (this.screen === 'Talk template edit') { this.screen = 'Talk templates'; return true; }
    if (this.screen === 'Description') { this.action(async () => { await this.keepDescriptionDraft(); this.screen = this.document ? 'Article' : 'Drafts'; }); return true; }
    if (this.screen === 'Edit') { this.action(async () => { await this.keepDraft(); this.screen = this.document ? 'Article' : 'Drafts'; }); return true; }
    if (this.screen === 'Article') {
      this.articleBack(); return true;
    }
    if (this.screen === 'References' || this.screen === 'Page issues') { this.screen = 'Article'; return true; }
    this.navigate(['Contents', 'Languages', 'Revisions', 'Save to list', 'Image', 'Discussion', 'Share article', 'Definition', 'References', 'Page issues'].includes(this.screen) && this.document ? 'Article' : 'Explore'); return true;
  }
  private showReferences(items:PageReference[], index:number=0, listMode:boolean=false):void {
    if(!items.length){this.notice='No references on this page';return;}
    this.referenceItems=items;
    this.referenceIndex=Math.max(0,Math.min(index,items.length-1));
    this.referenceListMode=listMode;
    this.screen='References';
  }
  private async openCitationSheet():Promise<void> {
    const raw=await this.controller.runJavaScript(readReferencePayloadScript());
    const payload=parseReferencePayload(raw);
    if(!payload){this.notice='Reference unavailable';return;}
    this.showReferences(payload.referencesGroup,payload.selectedIndex,false);
  }
  private async openCitationBackLinks():Promise<void> {
    if(this.screen!=='Article'||!this.document)return;
    const document=this.document;
    const raw=await this.controller.runJavaScript(readReferenceBackLinksScript());
    if(this.screen!=='Article'||this.document!==document)return;
    const payload=referenceBackLinks(raw);
    if(!payload)return;
    this.closeArticleFind();
    this.hideReaderChrome=false;
    this.citationBackLinks=payload;
    this.citationPosition=0;
    await this.controller.runJavaScript(scrollToAnchorScript(payload.anchors[0]));
  }
  private closeArticleFind(): void {
    const wasSearching = this.findVisible;
    this.findRequest++;
    this.findOpening = false;
    this.findVisible = false;
    this.findText = '';
    this.findCount = '';
    this.findHasMatches = false;
    if (wasSearching) this.controller.clearMatches();
  }
  private async toggleArticleFind(): Promise<void> {
    if (this.findVisible || this.findOpening) { this.closeArticleFind(); return; }
    if (!this.document || !this.restoredPosition) return;
    const request = ++this.findRequest;
    this.findOpening = true;
    try { await this.controller.runJavaScript(expandForArticleFindScript()); }
    catch (_) { /* ArkWeb can still find in the visible article if PCS evaluation fails. */ }
    if (request !== this.findRequest) return;
    this.findOpening = false;
    if (this.screen !== 'Article' || !this.restoredPosition) return;
    this.citationBackLinks = null;
    this.findVisible = true;
  }
  private updateArticleFind(text: string): void {
    this.findText = text;
    this.findCount = '';
    this.findHasMatches = false;
    if (text) this.controller.searchAllAsync(text);
    else this.controller.clearMatches();
  }
  private cycleCitation(delta:number):void {
    const payload=this.citationBackLinks;
    if(!payload)return;
    const count=payload.anchors.length;
    this.citationPosition=(this.citationPosition+delta+count)%count;
    this.controller.runJavaScript(scrollToAnchorScript(payload.anchors[this.citationPosition]));
  }
  private returnToReference():void {
    const payload=this.citationBackLinks;
    if(!payload)return;
    this.citationBackLinks=null;
    this.controller.runJavaScript(returnToCitationNoteScript(payload.referenceId));
  }
  private showPageIssues(items:PageIssue[]):void {
    if(!items.length){this.notice='No page issues on this article';return;}
    this.pageIssueItems=items;
    this.screen='Page issues';
  }
  private async openPageIssuesSheet():Promise<void> {
    const raw=await this.controller.runJavaScript(readPageIssuesPayloadScript());
    let items=parsePageIssuesPayload(raw);
    if(!items.length)items=pageIssuesFromHtml(this.document?.html || '');
    this.showPageIssues(items);
  }
  private async articleBack(): Promise<void> {
    if(this.citationBackLinks){this.citationBackLinks=null;return;}
    if (this.findVisible || this.findOpening) { this.closeArticleFind(); return; }
    if(this.categoryArticleReturn===pageKey(this.current)){this.categoryArticleReturn='';this.screen='Category';return;}
    if(this.placesArticleKey && pageKey(this.current)===this.placesArticleKey){this.placesArticleKey='';this.placesInitial=null;this.screen='Places';return;}
    const snapshot = Runtime.library.snapshot(); const tab = snapshot.tabs.find((t: BrowserTab) => t.id === snapshot.activeTab);
    if (tab && tab.position > 0) await this.backPage(-1); else this.navigate(this.articleReturnScreen || 'Explore');
  }
  private async backPage(delta: number): Promise<void> {
    try { await Runtime.library.moveTab(delta); const page = Runtime.library.currentPage(); if (page) await this.open(page); }
    catch (e) { this.error = (e as Error).message; }
  }
  private async start(): Promise<void> {
    try {
      await Runtime.ready; this.introduction=Runtime.library.snapshot().onboardingComplete===false;this.ready = true;
      Runtime.changed = () => { this.refresh(); this.consumeLink(); };
      this.galleryMediaBridge.receive=(value:string)=>{
        try{
          const message=videoMessage(value);
          if(this.screen!=='Image' || message.generation!==this.galleryVersion)return;
          if(message.type==='position'){if(message.time>0)console.info('Wikipedia gallery video position='+message.time);}
          else if(message.type==='captions')console.info('Wikipedia gallery video captions='+(message.code===1?'on':'off'));
          else if(message.type==='error'){console.error('Wikipedia gallery video web error='+message.code);this.error='This video could not be played. Try again or open its file description.';}
          else console.info('Wikipedia gallery video state='+message.type);
        }catch(error){console.warn('Gallery media event was rejected');}
      };
      Runtime.resumeMedia=async()=>{
        // GalleryItemFragment's VideoView is prepared and starts again when
        // its surface returns. Keep the same foreground playback behavior.
        if(this.screen==='Image' && this.videoUrl){
          if(webVideo(this.videoUrl)){
            try{await this.galleryWebController.runJavaScript("document.getElementById('video').play().catch(function(){})");}catch(error){console.warn('Gallery resume: '+(error as Error).message);}
          }else this.galleryVideoController.start();
        }
      };
      Runtime.saveEditingState = async () => {
        if(this.screen==='Image' && this.videoUrl){
          if(webVideo(this.videoUrl)){
            try{await this.galleryWebController.runJavaScript("document.getElementById('video').pause()");}catch(error){console.warn('Gallery pause: '+(error as Error).message);}
          }else this.galleryVideoController.pause();
        }
        if(this.screen==='Article'){
          try{await this.controller.runJavaScript("(function(){document.querySelectorAll('audio,video').forEach(function(item){item.pause();});})();");}
          catch(error){console.warn('Reader media pause: '+(error as Error).message);}
        }
        if(this.screen==='Account'){this.password='';this.retypedPassword='';this.code='';}
        if (this.screen === 'Talk compose') await this.keepTalkDraft();
        else if (this.screen === 'Edit') await this.keepDraft();
        else if (this.screen === 'Description') await this.keepDescriptionDraft();
      };
      const settings = Runtime.library.snapshot().settings;
      this.watchFilters = Runtime.library.snapshot().watchFilters || defaultWatchFilters();
      this.contributionExcludedNamespaces=Runtime.library.snapshot().contributionExcludedNamespaces||[];
      this.fontFamily=settings.fontFamily || 'sans-serif';this.dimImages=settings.dimImages!==false;this.collapseTables=settings.collapseTables!==false;this.loadImages=settings.loadImages!==false;this.readingFocus=settings.readingFocus===true;
      this.language = settings.language; this.appLanguages=settings.appLanguages || [settings.language]; this.textScale = settings.textScale;
      this.notificationExcludedWikis=settings.notificationExcludedWikis || [];this.notificationExcludedTypes=settings.notificationExcludedTypes || [];
      this.downloadSaved = settings.downloadSaved; this.theme = settings.theme; this.linkPreviews=settings.linkPreviews!==false; this.refresh();
      this.downloadWifiOnly = settings.downloadWifiOnly || false; this.offlineQuotaMb = String(settings.offlineQuotaMb || 512);
      this.feedPreferences = Runtime.library.snapshot().feedPreferences || defaultFeedPreferences(); this.loadFeed();
      this.introduction=Runtime.library.snapshot().onboardingComplete===false;
      if(this.introduction)this.screen='Onboarding';
      this.consumeLink();
    } catch (e) { this.error = (e as Error).message; }
  }
  private consumeLink():void {
    if(!this.ready || this.introduction || this.busy)return;
    if(Runtime.incomingError){this.error=Runtime.incomingError;Runtime.incomingError='';}
    const shortcut=Runtime.takeShortcut();
    if(shortcut){
      this.action(async()=>{
        await Runtime.saveEditingState();
        if(shortcut==='search'){this.query='';this.results=[];this.navigate('Search');}
        else if(shortcut==='random'){this.results=await Runtime.api.random(this.language);this.discoverHistorySource=HistorySource.AppShortcutRandom;this.screen='Discover';}
        else if(shortcut==='places'){this.placesInitial=null;this.screen='Places';}
        else{const page=Runtime.library.currentPage();if(page)await this.open(page,'',false,HistorySource.AppShortcutContinueReading);else this.navigate('Explore');}
      });return;
    }
    const link=Runtime.takeLink();if(!link)return;
    this.action(async()=>{
      await Runtime.ready;await Runtime.saveEditingState();
      const page=emptyArticle();page.title=link.page.title;page.language=link.page.language;this.newTab=true;
      await this.open(page,link.anchor,false,HistorySource.ExternalLink);
    });
  }
  private refresh(): void {
    const themeChanged=this.systemDark!==Runtime.systemDark;this.systemDark=Runtime.systemDark;
    if(themeChanged && this.theme==='system' && this.screen==='Article' && this.document){this.anchor='';this.renderArticle();}
    this.pronunciationState=Runtime.pronunciation.state;this.pronunciationPosition=Runtime.pronunciation.position;this.pronunciationError=Runtime.pronunciation.error;
    this.backgroundDownloadError=Runtime.backgroundDownloadError;
    this.listSort=Runtime.library.snapshot().readingListSort || 0;this.pageSort=Runtime.library.snapshot().readingPageSort || 0;
    this.lists = Runtime.library.lists(this.listSort); this.saved = Runtime.library.sortedSaved(this.listId,this.pageSort);
    if (!this.savedCollections) this.savedCollections = new SavedCollectionsController(Runtime.library);
    const savedContent = this.savedCollections.state();
    this.savedContentTab = savedContent.tab; this.savedContentFilter = savedContent.filter;
    this.savedContentPages = savedContent.pages; this.savedContentLists = savedContent.collections;
    this.savedContentSort = savedContent.sort;
    if(this.screen==='Save article sheet')this.applySaveSheetState();
    if(this.screen==='Saved' && Runtime.capabilityEnabled('save_article_sheet') && savedContent.tab==='ALL_ARTICLES') {
      const visibleKeys=savedContent.pages.map((entry:SavedPage)=>pageKey(entry.page));
      this.selectedPages=this.selectedPages.filter((key:string)=>visibleKeys.includes(key));
    }
    const matches=Runtime.library.searchReadingLists(this.readingQuery);this.matchingLists=matches.lists;this.matchingPages=matches.pages;
    this.history = Runtime.library.history(); this.drafts = Runtime.library.snapshot().drafts;
    this.descriptionDrafts=Runtime.library.snapshot().descriptionDrafts||[];
    this.tabs = Runtime.library.snapshot().tabs;
    this.downloads = Runtime.offline.snapshot();
    this.preparingDownloads=Runtime.savedDownloadTasks();
    this.mediaDownloads=Runtime.mediaDownloads.snapshot().map((job):MediaJobView=>{const existing=this.mediaDownloads.find((item)=>item.id===job.id);if(existing){existing.update(job);return existing;}return new MediaJobView(job);});
    this.mediaDownloadError=Runtime.mediaDownloadError;
    this.talkSeen = Runtime.library.snapshot().talkSeen || [];
    this.talkTemplates = Runtime.library.talkTemplates();
    this.hybridEnabled=Runtime.hybridPreferenceEnabled();
    const sync=Runtime.library.snapshot().readingSync;this.listSyncEnabled=sync?.enabled || false;this.listSyncTeardownPending=sync?.teardownPending || false;this.listSyncSignedOut=sync?.signedOut || false;this.listSyncOwner=sync?.owner || '';this.listSyncCursor=sync?.cursor || '';
    this.listSyncError=Runtime.listSyncError;
  }
  private deleteTalkTemplates(ids: number[]): void {
    if (!ids.length) return;
    AlertDialog.show({ title:'Delete saved messages?', message:ids.length + ' messages',
      primaryButton:{ value:'Cancel', action:() => {} }, secondaryButton:{ value:'Delete', action:() => this.action(async () => {
        const deleted = Runtime.library.talkTemplates().filter((item:TalkTemplate) => ids.includes(item.id));
        await Runtime.library.removeTalkTemplates(ids); this.talkDeletedTemplates = deleted; this.talkTemplateSelection = [];
      }) } });
  }
  private async action(work: () => Promise<void>): Promise<void> {
    if (this.busy) return;
    this.busy = true; this.error = ''; this.notice = '';
    let active = false;
    try { await Runtime.ready; Runtime.beginOperation(); active = true; await work(); this.refresh(); } catch (e) { this.error = (e as Error).message; }
    finally { if (active) Runtime.endOperation(); this.busy = false; this.consumeLink(); }
  }
  private navigate(screen: string): void {
    if(this.screen==='Description'){this.action(async()=>{await this.keepDescriptionDraft();this.screen=screen;});return;}
    if (this.screen === 'Talk compose') { this.action(async () => { await this.keepTalkDraft(); this.screen = screen; }); return; }
    if (this.screen === 'Article' && screen !== 'Article') this.closeArticleFind();
    this.screen = screen; this.error = ''; this.notice = ''; this.refresh();
    if (screen === 'Explore' && this.feedLanguage !== this.language) this.loadFeed();
  }
  private async loadFeed(): Promise<void> {
    if (this.feedLoading) return;
    const language = this.language, day = this.feedDay;
    this.feedLoading = true; this.feedError = '';
    try { const result = await Runtime.feed(language, day); this.feedItems = result.cards; this.feedCached = result.cached; this.feedError = result.warning; this.feedLoadedDay = day; this.feedLanguage = language; }
    catch (error) { this.feedError = (error as Error).message; }
    finally { this.feedLoading = false; }
  }
  private feedSetting(kind: string, enabled: boolean, delta: number = 0): void {
    this.action(async () => {
      const items:FeedPreference[] = this.feedPreferences.map((item:FeedPreference):FeedPreference => ({ kind:item.kind, enabled:item.kind === kind ? enabled : item.enabled }));
      const index = items.findIndex((item:FeedPreference) => item.kind === kind), target = index + delta;
      if (target >= 0 && target < items.length && delta) { const item = items.splice(index,1)[0]; items.splice(target,0,item); }
      await Runtime.library.feedPreferences(items); this.feedPreferences = items;
    });
  }
  private changedSearch(value: string): void {
    this.query = value; this.searchVersion++;
    if (this.searchTimer >= 0) clearTimeout(this.searchTimer);
    if (!value.trim()) { this.results = []; this.next = null; this.languageCounts=[]; return; }
    this.searchTimer = setTimeout(() => this.search(false), 200);
  }
  private clearHybrid(): void {
    Runtime.closeHybridSearch();
    this.hybridRequested=false;this.hybridMode='standard'; this.hybridPhase='idle'; this.hybridNotice=''; this.hybridRetry=false;
    this.hybridLexical=[]; this.hybridSemantic=[]; this.hybridSections=[];
  }
  private applyChallengeState(): void {
    const state=Runtime.challengeState();
    this.challengeName=state?state.name:'loading';
    this.challengeStreak=state?state.streak:0;
    this.challengeLabel=Runtime.challengeLabel();
    this.challengeWidget=Runtime.challengeWidgetKind();
    const binding: ChallengeFormBinding = Runtime.challengeFormBinding();
    this.challengeFormCombination=binding.combination;
    this.challengeFormLayout=binding.layout;
    this.challengeFormSize=binding.sizeName;
    this.challengeFormCta=binding.cta;
    const host=Runtime.challengeHostSnapshot();
    this.challengeHostForms=host?host.formIds.length:0;
    this.challengeHostInstalled=Runtime.challengeWidgetInstalled();
    this.challengeShowOnboarding=Runtime.challengeShouldShowOnboarding();
    this.challengeShowInstall=Runtime.challengeShouldShowInstallPrompt(!!this.account);
  }
  private async refreshChallenge(): Promise<void> {
    await Runtime.challengeRefresh();
    this.applyChallengeState();
  }
  private applyYirState(): void {
    const slide: YirSlide | null = Runtime.yearInReviewSlide();
    const deck = Runtime.yearInReviewDeck();
    if (this.yirIndicator !== Runtime.yearInReviewIndicator() || this.yirPhase !== 'success') this.yirMapRendered=false;
    this.yirIndicator=Runtime.yearInReviewIndicator();
    this.yirPhase=Runtime.yearInReviewPhase();
    this.yirDonateToolbar=Runtime.yearInReviewDonateToolbarVisible();
    this.yirError=deck && deck.phase === 'error' ? deck.errorMessage : '';
    this.yirMap=slide?.map || null;
    if (!slide) {
      this.yirHeadline='';
      this.yirBody='';
      this.yirItems=[];
      this.yirAllowDonate=false;
      return;
    }
    this.yirHeadline=slide.headline;
    this.yirBody=slide.body;
    this.yirItems=slide.items.slice();
    this.yirAllowDonate=slide.showDonateButton === true;
  }
  private async shareYearInReview(): Promise<void> {
    if (this.yirSharing || this.yirPhase !== 'success' || (this.yirMap && !this.yirMapRendered)) return;
    const indicator = this.yirIndicator;
    this.yirSharing = true;
    try {
      const bitmap = await componentSnapshot.get('yir-share-slide', { waitUntilRenderFinished: true });
      try {
        if (this.screen !== 'Year in review' || indicator !== this.yirIndicator || this.yirPhase !== 'success') return;
        const url = 'https://play.google.com/store/apps/details?id=org.wikipedia&pli=1&referrer=utm_source%3Dwmfapp%26utm_medium%3Dlink%26utm_campaign%3Dyir_' + YIR_YEAR;
        const caption = 'Here’s my Wikipedia Year in Review. Created with the Wikipedia app ' + url + ' #WikipediaYearInReview';
        await ImageShare.showSnapshot(getContext(this) as common.UIAbilityContext, bitmap, 'My Wikipedia Year in Review', caption);
      } finally {
        await bitmap.release();
      }
    } finally {
      this.yirSharing = false;
    }
  }
  private async refreshYearInReview(): Promise<void> {
    const options: YirOpenOptions = {
      isLoggedIn: !!this.account,
      accountName: this.account,
      isEnglishWiki: this.language === 'en',
      geoCountry: ''
    };
    await Runtime.openYearInReview(options);
    this.applyYirState();
  }
  private openDonateDialog(): void {
    const config = Runtime.library.donationReminderConfig();
    this.donateConfig = config;
    this.donateAmountInput = String(config.donateAmount > 0 ? config.donateAmount : 5);
    this.donateFrequency = config.articleFrequency > 0 ? config.articleFrequency : 5;
    this.donateCampaignId = resolveDonateCampaignId('appmenu', 'US', false);
    this.donateFlowAction = resolveDonateFlowAction(false);
    this.notice = '';
    this.error = '';
    this.screen = 'Donate';
  }
  private applyForYouPager(pager: ForYouPagerState): void {
    this.homeForYouPager=pager;
    this.homeForYouPagerIndex=pager.pageIndex;
    this.homeForYouPagerCount=forYouPagerPageCount(pager);
    this.homeForYouPagerIndicator=forYouPagerIndicator(pager);
    const current=forYouPagerCurrent(pager);
    this.homeForYouPagerTitle=current?forYouModuleTitle(current.kind):'';
    this.homeForYouPagerCards=current?current.cards.slice():[];
  }
  private applyHomeFeedState(): void {
    const preferences=Runtime.homeFeedPreferences();
    this.homeFeedPreference=preferences?preferences.preference:'COMMUNITY';
    this.homeFeedTab=Runtime.homeFeedTab();
    this.homeFeedHidden=preferences?preferences.hiddenModules.slice():[];
    this.homeFeedConfig=Runtime.homeFeedConfiguration({
      hasInterests:Runtime.interestHasTopics() || Runtime.interestHasArticles(),
      hasReadingHistory:(Runtime.library.snapshot().history || []).length>0
    });
    this.feedPreferences=Runtime.library.snapshot().feedPreferences || defaultFeedPreferences();
    const view=Runtime.homeFeedView();
    if(view){
      this.homeFeedTab=view.selectedTab;
      this.homeCommunityCards=view.community.cards.slice();
      this.homeCommunityEmpty=view.community.emptyState || '';
      this.homeForYouModules=view.forYou.modules.slice();
      this.homeForYouEmpty=view.forYou.emptyState || '';
      this.homeInterestHidden=view.forYou.isInterestModuleHidden;
      const groups=communityModuleContainers(view.community.cards);
      this.homeCommunityGroups=groups;
      this.homeCommunityChrome=groups.map((group: CommunityModuleGroup) => moduleChromeForGroup(group));
      this.homeDaySections=homeScreenCommunitySections(view.community.cards);
      this.homeMultiAgeCount=this.homeDaySections.length;
      this.applyForYouPager(createForYouPager(view.forYou.modules));
    } else {
      this.homeCommunityGroups=[];
      this.homeCommunityChrome=[];
      this.homeDaySections=[];
      this.homeMultiAgeCount=0;
      this.applyForYouPager(createForYouPager([]));
    }
  }
  private async refreshHomeFeed(): Promise<void> {
    await Runtime.homeFeedRefresh();
    await Runtime.homeFeedSurfaceStore();
    this.applyHomeFeedState();
  }
  private applyInterestState(): void {
    const ui = Runtime.interestUi();
    const curiosity = Runtime.interestCuriosityUi();
    if (!ui) {
      this.interestTopics = [];
      this.interestArticles = [];
      this.interestSelectedArticles = [];
      this.interestSelectedCount = 0;
      this.interestArticlesKind = 'Success';
      this.interestUpdated = false;
      this.interestCuriosityPhase = 'selecting';
      this.interestBuildingLabel = '';
      this.interestCanContinue = false;
      this.applyPersonalizationChrome();
      return;
    }
    this.interestTopics = ui.topicsList.slice();
    this.interestArticles = ui.articlesState.articles.slice();
    this.interestSelectedArticles = ui.articlesState.selectedArticles.slice();
    this.interestSelectedCount = ui.totalSelectedCount;
    this.interestArticlesKind = ui.articlesState.kind;
    this.interestUpdated = Runtime.interestUpdated();
    if (curiosity) {
      this.interestCuriosityPhase = curiosity.phase;
      this.interestBuildingLabel = curiosity.buildingLabel;
      this.interestCanContinue = curiosity.canContinue;
    }
    this.applyPersonalizationChrome();
  }
  private applyPersonalizationChrome(): void {
    Runtime.personalizationSyncSelectedCount();
    const flow = Runtime.personalizationUi();
    if (!flow) {
      this.personalizationPage = 'CURIOSITY';
      this.personalizationPageIndex = 0;
      this.personalizationPageCount = 3;
      this.personalizationIndicator = '1/3';
      this.personalizationShowSkip = true;
      this.personalizationShowIndicator = true;
      this.personalizationNextLabel = 'Next';
      this.personalizationInterestsOnly = false;
      this.personalizationBuilding = false;
      this.personalizationBuildingFinished = false;
      this.personalizationBuildingElapsed = 0;
      this.personalizationSelectionLabel = '';
      this.personalizationMinimumHint = 'Select at least one topic or article';
      this.personalizationShowDeselect = false;
      this.personalizationCuriosityTitle = 'What are you curious about?';
      this.personalizationCuriosityBody = '';
      this.personalizationHomePref = 'COMMUNITY';
      this.personalizationHomeCommunityKind = 'Success';
      this.personalizationHomePersonalizedKind = 'Success';
      this.personalizationActionSource = 'feed_entry';
      return;
    }
    this.personalizationPage = flow.currentPage;
    this.personalizationPageIndex = flow.pageIndex;
    this.personalizationPageCount = flow.pageCount;
    this.personalizationIndicator = flow.pageIndicatorLabel;
    this.personalizationShowSkip = flow.showSkip;
    this.personalizationShowIndicator = flow.showPageIndicator;
    this.personalizationNextLabel = flow.nextLabel;
    this.personalizationInterestsOnly = flow.showInterestsOnly;
    this.personalizationBuilding = flow.building;
    this.personalizationBuildingFinished = flow.buildingFinished;
    this.personalizationBuildingElapsed = flow.buildingElapsedMs;
    this.personalizationSelectionLabel = flow.selectionBar.selectedLabel;
    this.personalizationMinimumHint = flow.selectionBar.minimumHint;
    this.personalizationShowDeselect = flow.selectionBar.showDeselectAll;
    this.personalizationCuriosityTitle = flow.curiosityCopy.title;
    this.personalizationCuriosityBody = flow.curiosityCopy.description;
    this.personalizationHomePref = flow.homePreference.selectedType;
    this.personalizationHomeCommunityKind = flow.homePreference.communityKind;
    this.personalizationHomePersonalizedKind = flow.homePreference.personalizedKind;
    this.personalizationActionSource = flow.actionSource;
  }
  private clearPersonalizationBuildingTimer(): void {
    if (this.personalizationBuildingTimer >= 0) {
      clearTimeout(this.personalizationBuildingTimer);
      this.personalizationBuildingTimer = -1;
    }
  }
  private schedulePersonalizationBuildingAutoFinish(): void {
    this.clearPersonalizationBuildingTimer();
    this.personalizationBuildingTimer = setTimeout(() => {
      this.personalizationBuildingTimer = -1;
      this.action(async () => {
        Runtime.personalizationTickBuilding(2000);
        let phase = this.interestCuriosityPhase;
        for (let step = 0; step < 5 && phase !== 'ready'; step += 1) {
          phase = (await Runtime.interestAdvanceBuilding()).phase;
        }
        this.applyInterestState();
        await this.refreshHomeSurface();
        this.screen = 'Home';
      });
    }, 2000) as number;
  }
  private async handlePersonalizationFinished(launchBuilding: boolean): Promise<void> {
    if (launchBuilding) {
      await Runtime.personalizationBeginBuilding();
      this.applyInterestState();
      this.schedulePersonalizationBuildingAutoFinish();
      return;
    }
    await this.refreshHomeSurface();
    this.screen = 'Home';
  }
  private async personalizationNextStep(): Promise<void> {
    const result: PersonalizationNextResult = Runtime.personalizationNext();
    this.applyPersonalizationChrome();
    if (result.kind === 'advanced') {
      if (result.page === 'INTERESTS') {
        await Runtime.interestLoadInitial();
        this.applyInterestState();
      } else if (result.page === 'HOME_PREFERENCE') {
        const community: HomePreferencePreviewContent[] = [];
        this.interestArticles.slice(0, 3).forEach((page: InterestPageTitle) => {
          const item: HomePreferencePreviewContent = {
            title: page.displayTitle,
            description: page.description || '',
            imageUrl: page.thumbUrl || '',
            tag: 'Community'
          };
          community.push(item);
        });
        const personalized: HomePreferencePreviewContent[] = [];
        this.interestSelectedArticles.slice(0, 3).forEach((page: InterestPageTitle) => {
          const item: HomePreferencePreviewContent = {
            title: page.displayTitle,
            description: page.description || '',
            imageUrl: page.thumbUrl || '',
            tag: 'For you'
          };
          personalized.push(item);
        });
        Runtime.personalizationSetHomePreview(community, personalized.length ? personalized : community);
        this.applyPersonalizationChrome();
      }
      return;
    }
    await this.handlePersonalizationFinished(result.finish.launchExploreFeedBuilding);
  }
  private interestArticleSelected(page: InterestPageTitle): boolean {
    return this.interestSelectedArticles.some((row: InterestPageTitle) => row.apiTitle === page.apiTitle && row.lang === page.lang);
  }
  private async refreshInterests(): Promise<void> {
    await Runtime.interestRefresh();
    await Runtime.interestLoadInitial();
    this.applyInterestState();
    this.applyHomeFeedState();
  }
  private async refreshHomeSurface(): Promise<void> {
    await this.refreshHomeFeed();
    try { await Runtime.interestRefresh(); } catch (_) {}
    if(!this.feedItems.length && !this.feedLoading) await this.loadFeed();
    await Runtime.homeFeedSetCommunityFromExplore(this.feedItems, 0);
    const related: Record<string, HomeFeedPage[]> = {};
    const history = Runtime.library.history();
    if (history.length) {
      const source = history[0].page;
      const relatedPages: HomeFeedPage[] = [];
      history.slice(1, 5).forEach((entry) => {
        relatedPages.push(homeFeedPage(
          entry.page.language,
          entry.page.title,
          entry.page.description || '',
          entry.page.thumbnail || '',
          (entry.page.title || '').replace(/_/g, ' ')
        ));
      });
      related[source.title] = relatedPages;
    }
    await Runtime.homeFeedRebuildForYou(0, related);
    this.applyHomeFeedState();
  }
  private async loadHomeMultiAge(): Promise<void> {
    await this.refreshHomeFeed();
    await Runtime.homeFeedLoadAggregatedAges(this.language, 2);
    const related: Record<string, HomeFeedPage[]> = {};
    const history = Runtime.library.history();
    if (history.length) {
      const source = history[0].page;
      const relatedPages: HomeFeedPage[] = [];
      history.slice(1, 5).forEach((entry) => {
        relatedPages.push(homeFeedPage(
          entry.page.language,
          entry.page.title,
          entry.page.description || '',
          entry.page.thumbnail || '',
          (entry.page.title || '').replace(/_/g, ' ')
        ));
      });
      related[source.title] = relatedPages;
    }
    await Runtime.homeFeedRebuildForYou(0, related);
    this.applyHomeFeedState();
  }
  private async toggleHomeModule(key: string, visible: boolean): Promise<void> {
    // Android hides first, then offers Cancel to restore when the group would be empty.
    const result=await Runtime.homeFeedToggleModule(key, visible, true);
    this.applyHomeFeedState();
    if(result.wouldEmptyGroup && !visible) this.homeFeedEmptyDialog=key;
    else if(visible || this.homeFeedEmptyDialog===key) this.homeFeedEmptyDialog='';
  }
  private applySaveSheetState(event?: SaveArticleSheetEvent): void {
    const state=Runtime.saveArticleSheetState();
    this.saveSheetTitle=state?state.article.title:'';
    this.saveSheetSaved=state?state.article.isSaved:false;
    this.saveSheetCollections=state?state.collections.slice():[];
    if(event){
      this.clearSavedCollectionNotice();
      this.saveSheetEvent=event.kind;
      if(event.kind==='list_limit_reached')this.notice='Reading list limit reached';
      if(event.kind==='collection_article_limit_reached')this.notice='This collection has reached its article limit';
      if(event.kind==='article_added_to_collection'){
        this.notice='Added to collection';this.savedNoticeListId=event.listId;
      }
      if(event.kind==='article_removed_from_collection')this.notice='Removed from collection';
      if(event.kind==='article_removed_from_all')this.notice='Removed from all collections';
      if(event.kind==='list_limit_reached' || event.kind==='collection_article_limit_reached' || event.kind==='article_added_to_collection' || event.kind==='article_removed_from_collection' || event.kind==='article_removed_from_all'){
        this.savedNoticeDeadline=Date.now()+5000;
        this.savedNoticeTimer=setTimeout(()=>this.clearSavedCollectionNotice(),5000);
      }
      if(event.kind==='show_unsave_confirmation')this.saveSheetPendingUnsave=event.listIds.slice();
      if(event.kind==='dismiss' || event.kind==='list_limit_reached' || event.kind==='article_removed_from_all' || event.kind==='article_added_to_collection' || event.kind==='article_removed_from_collection'){
        Runtime.closeSaveArticleSheet();
        this.screen=this.saveReturn;
        this.saveTarget=null;
        this.lists=Runtime.library.lists();
        if(event.kind==='dismiss')this.notice='';
      }
    }
  }
  private clearSavedCollectionNotice():void {
    if(this.savedNoticeTimer>=0)clearTimeout(this.savedNoticeTimer);
    if(this.savedNoticeDeadline>0 && ['Added to collection','Already in collection','Removed from collection','Removed from all collections','Reading list limit reached','This collection has reached its article limit'].includes(this.notice))this.notice='';
    this.savedNoticeTimer=-1;this.savedNoticeDeadline=0;this.savedNoticeListId=-1;
  }
  private async confirmMobileDownload(work:(allowMetered:boolean)=>Promise<void>):Promise<void> {
    if(await Runtime.needsMobileDownloadConfirmation()){
      AlertDialog.show({title:'Download using mobile data?',message:'Wi-Fi-only downloads are enabled. Download the selected articles using this connection?',primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:'Download',action:()=>this.action(()=>work(true))}});
      return;
    }
    await work(false);
  }
  private async saveSelectedOffline():Promise<void> {
    const keys=this.selectedPages.slice();
    await this.confirmMobileDownload(async(allowMetered:boolean)=>{await Runtime.requestSelectedOffline(keys,allowMetered);this.selectedPages=[];this.notice='Download queued';});
  }
  private async addSavedSelection(listId:number):Promise<void> {
    let added=0;
    try {added=await Runtime.library.addSavedArticlesToList(this.selectedPages,listId);}
    catch(error){
      if((error as Error).message==='This collection has reached its article limit'){
        this.selectedPages=[];this.screen='Saved';this.notice=(error as Error).message;return;
      }
      throw error as Error;
    }
    await Runtime.reconcileOffline();
    this.selectedPages=[];this.screen='Saved';this.clearSavedCollectionNotice();
    this.notice=added?'Added to collection':'Already in collection';this.savedNoticeListId=listId;
    this.savedNoticeDeadline=Date.now()+5000;
    this.savedNoticeTimer=setTimeout(()=>this.clearSavedCollectionNotice(),5000);
  }
  private async openSaveArticleSheet(page?: Article): Promise<void> {
    const document=this.saveTarget || this.document;
    if(!page && !document)throw new Error('No article to save');
    this.saveSheetPendingUnsave=[];
    this.saveSheetEvent='';this.saveSheetCreating=false;
    const initialization=Runtime.openSaveArticleSheet(page || document!.page);
    this.applySaveSheetState();
    this.screen='Save article sheet';
    // Frozen Compose presents initial state while ViewModel initialization runs;
    // non-IO initialization failures are logged without dismissing that UI.
    initialization.catch(()=>console.error('Wikipedia save sheet initialization failed'));
  }
  private applyHybridState(): void {
    const state=Runtime.hybridState();
    this.hybridMode=Runtime.hybridMode();
    this.hybridSections=Runtime.hybridSections();
    const settings=Runtime.hybridSettings();
    if(settings)this.hybridEnabled=settings.hybridEnabled;
    if(!state){this.hybridPhase='idle';this.hybridNotice='';this.hybridRetry=false;this.hybridLexical=[];this.hybridSemantic=[];return;}
    this.hybridPhase=state.phase; this.hybridNotice=state.notice||''; this.hybridRetry=state.retryAvailable;
    this.hybridLexical=state.lexicalTitles.slice(); this.hybridSemantic=state.semanticTitles.slice();
  }
  private async search(more: boolean): Promise<void> {
    const version = ++this.searchVersion; const query = this.query; const language = this.searchLanguage || this.language;
    this.error = ''; this.languageCounts=[];
    try {
      if(!more && this.hybridRequested && !this.searchPlaces && Runtime.hybridIsEligible(language, this.hybridEnabled) && query.trim()){
        const state=await Runtime.hybridSubmit(language, query);
        if (version !== this.searchVersion) return;
        this.applyHybridState();
        if(state.phase==='error'){this.results=[];this.next=null;return;}
        if(this.hybridMode==='hybrid'){
          const titles=this.hybridLexical.concat(this.hybridSemantic.map((value:string)=>value.split('#')[0]));
          const seen=new Set<string>();
          this.results=titles.filter((title:string)=>{if(seen.has(title))return false;seen.add(title);return true;})
            .map((title:string)=>({title:title.replace(/_/g,' '),language,description:'',thumbnail:'',pageId:0,revision:0,namespace:0} as Article));
          this.next=null; return;
        }
      } else {
        this.clearHybrid();
      }
      const batch = await Runtime.search(query, language, more ? this.next : null,this.searchPlaces);
      if (version !== this.searchVersion) return;
      const values = more ? this.results.concat(batch.pages) : batch.pages;
      const seen = new Set<string>();
      this.results = values.filter((page: Article) => {
        const key = pageKey(page); if (seen.has(key)) return false; seen.add(key); return true;
      }); this.next = batch.continuation; this.languageCounts=batch.languageCounts || [];
    } catch (e) { if (version === this.searchVersion) this.error = (e as Error).message; }
  }
  private async open(page: Article, anchor: string = '', refresh: boolean = false, source:number = HistorySource.InternalLink): Promise<void> {
    if(page.namespace===undefined&&page.title.includes(':'))page=(await Runtime.offline.document(page))?.page || await Runtime.api.pageInfo(page);
    if(page.namespace===14){await this.openCategory(page);return;}
    const returnToCategory=this.screen==='Category'||(this.screen==='Link preview'&&this.linkReturn==='Category');
    const originScreen=this.screen==='Link preview'?this.linkReturn:this.screen;
    if(originScreen==='Explore'||originScreen==='Search'||originScreen==='Saved'||originScreen==='History'||originScreen==='More'){
      this.articleReturnScreen=originScreen;
    }
    await Runtime.pronunciation.stop();
    const version = ++this.openVersion; this.busy = true; this.error = ''; this.notice = '';
    let active = false;
    try {
      await Runtime.ready;
      Runtime.beginOperation(); active = true;
      const document = await Runtime.open(page, this.newTab, refresh,source); this.newTab = false; if (version !== this.openVersion) return;
      const alreadyReading = this.screen === 'Article';
      this.document = document; this.current = document.page; this.anchor = anchor;
      if(returnToCategory)this.categoryArticleReturn=pageKey(document.page);
      this.offlineReader = Runtime.readingOffline; this.hideReaderChrome=false; this.closeArticleFind();
      this.citationBackLinks=null;
      this.leadImage = document.summary?.thumbnail?.source || ''; this.readerOffset = Runtime.readingPosition;
      this.mediaItems = (document.media || []).filter((item) => item.showInGallery && ['image', 'video'].includes(item.type));
      this.contents = document.sections.map((section) => htmlText(section.line));
      this.applyChallengeState();
      this.screen = 'Article'; this.refresh(); if (alreadyReading) this.renderArticle();
    } catch (e) { if (version === this.openVersion) this.error = (e as Error).message; }
    finally { if (active) Runtime.endOperation(); if (version === this.openVersion) {this.busy = false;this.consumeLink();} }
  }
  private readerObservationGeneration: number = 0;
  private observeReader(): void {
    if (!readerObservationEnabled) return;
    const generation = this.readerObservationGeneration;
    for (const delay of [0, 250, 1000, 3000, 10000]) {
      setTimeout(async () => {
        if (generation !== this.readerObservationGeneration || this.screen !== 'Article') return;
        try {
          const payload = await this.controller.runJavaScript(readerObservationScript());
          if (generation !== this.readerObservationGeneration || this.screen !== 'Article') return;
          appendReaderObservation((getContext(this) as common.UIAbilityContext).filesDir, 'dom', generation, payload);
        } catch (error) {
          if (generation === this.readerObservationGeneration && this.screen === 'Article')
            appendReaderObservation((getContext(this) as common.UIAbilityContext).filesDir, 'dom-error', generation, 'JavaScript observation unavailable');
        }
      }, delay);
    }
  }
  private renderArticle(): void {
    if (!this.document) return;
    this.readerObservationGeneration++;
    if (this.findVisible || this.findOpening) this.closeArticleFind();
    this.restoredPosition = false;
    const origin = Runtime.api.origin(this.current.language);
    const location = origin + '/api/rest_v1/page/mobile-html/' + encodeURIComponent(this.current.title) + (this.anchor ? '#' + encodeURIComponent(this.anchor) : '');
    this.allowDocumentLoad = true;
    this.controller.loadData(readerHtml(this.document, origin, this.effectiveTheme(), this.textScale,readerAppearance(Runtime.library.snapshot().settings)), 'text/html', 'UTF-8', location, location);
  }
  private resourceResponse(url: string): WebResourceResponse {
    const response = new WebResourceResponse(); response.setResponseIsReady(false);
    if (!trustedResource(url)) { response.setResponseData(''); response.setResponseCode(403); response.setReasonMessage('Blocked'); response.setResponseIsReady(true); return response; }
    const observationGeneration = this.readerObservationGeneration;
    Runtime.resource(url).then((reply) => {
      if (readerObservationEnabled && observationGeneration === this.readerObservationGeneration && this.screen === 'Article')
        appendReaderObservation((getContext(this) as common.UIAbilityContext).filesDir, 'resource', observationGeneration,
          JSON.stringify({ arrayBuffer: reply.bytes instanceof ArrayBuffer, byteLength: reply.bytes.byteLength, mime: reply.mime }));
      response.setResponseData(reply.bytes); response.setResponseMimeType(reply.mime); response.setResponseEncoding('UTF-8');
      response.setResponseCode(200); response.setReasonMessage('OK'); response.setResponseIsReady(true);
    }).catch(() => { response.setResponseData(''); response.setResponseCode(503); response.setReasonMessage('Unavailable'); response.setResponseIsReady(true); });
    return response;
  }
  private imageSource(): string {
    const record = Runtime.offline.record(this.imageUrl); return record ? Runtime.resources.imageSource(record) : this.imageUrl;
  }
  private leadSource(): string {
    const record = Runtime.offline.record(this.leadImage, this.current, this.current.revision); return record ? Runtime.resources.imageSource(record) : this.leadImage;
  }
  private async showImage(url: string, index: number = -1): Promise<void> {
    const version = ++this.galleryVersion; this.imageUrl = url; this.videoUrl = ''; this.galleryVideoFullscreen = false; this.galleryCaptionsOn = true; this.imageScale = 1; this.imageOffsetX = 0; this.imageOffsetY = 0;
    this.galleryVideoLoggedPosition=0;
    this.galleryWebLoaded=false;
    const title = imageTitle(url);
    if(index<0){const selection=gallerySelection(this.mediaItems,url);this.mediaItems=selection.items;this.mediaIndex=selection.index;}
    else this.mediaIndex=index;
    this.mediaTitle = this.mediaIndex >= 0 ? this.mediaItems[this.mediaIndex].title : title;
    this.mediaCaption = this.mediaIndex >= 0 ? this.mediaItems[this.mediaIndex].caption : '';
    this.mediaDetails = null; this.screen = 'Image'; this.error = '';
    try { const details = await Runtime.mediaDetails(this.mediaTitle, this.mediaIndex >= 0 && this.mediaItems[this.mediaIndex].type === 'video'); if (version === this.galleryVersion) {this.mediaDetails = details;if(trustedResource(details.thumbnail) && (details.mime.startsWith('image/') || details.thumbnail!==details.url))this.imageUrl=details.thumbnail;} }
    catch (e) { if (version === this.galleryVersion) this.notice = (e as Error).message; }
  }
  private nextImage(delta: number): void {
    if (!this.mediaItems.length) return;
    const next = (this.mediaIndex + delta + this.mediaItems.length) % this.mediaItems.length;
    this.showImage(mediaImage(this.mediaItems[next], display.getDefaultDisplaySync().densityPixels), next);
  }
  private intercept(url: string): boolean {
    if(url.startsWith('wikipedia-reader://event/')) {
      this.action(async()=>{
        const event=readerEvent(url);if(!event)return;
        if(event.action==='pronunciation'){await Runtime.pronunciation.toggle(event.url || '');}
        else if(event.action==='reference')await this.openCitationSheet();
        else if(event.action==='back_link')await this.openCitationBackLinks();
        else if(event.action==='add_title_description')await this.editDescription();
        else if(event.action==='edit_section' && this.document){
          const document=this.document,sections=await Runtime.api.editSections(document.page);
          if(document!==this.document)return;
          await this.edit(editingSection(document,event.sectionId as number,sections));
        }else if(event.action==='footer_item'){
          if(event.itemType==='talkPage')await this.loadTalk();
          else if(event.itemType==='lastEdited')await this.loadRevisions();
          else if(event.itemType==='languages'){this.languages=await Runtime.api.languageLinks(this.current);this.screen='Languages';}
          else if(event.itemType==='coordinate'){
            if(!(this.current.coordinates?.length || this.document?.summary?.coordinates)){this.notice='This article has no map coordinates';return;}
            this.placesInitial=this.current;this.screen='Places';
          }
          else if(event.itemType==='pageIssues')await this.openPageIssuesSheet();
          else if(event.itemType==='referenceList'){
            // Android-parity: PCS footer References opens a native sheet (PCS may hide
            // reference-only sections in the article body). Prefer parsed mobile-html notes.
            const items=pageReferences(this.document?.html || '');
            this.showReferences(items,0,true);
          }
        }else if(event.action==='view_license')await Runtime.external('https://creativecommons.org/licenses/by-sa/4.0/');
        else if(event.action==='view_in_browser')await Runtime.external(Runtime.api.origin(this.current.language)+'/wiki/'+encodeURIComponent(this.current.title));
        else if(event.action==='media'){
          const title=(event.title || '').replace(/_/g,' '),index=this.mediaItems.findIndex((item)=>item.title.replace(/_/g,' ')===title);
          if(index>=0)await this.showImage(mediaImage(this.mediaItems[index],display.getDefaultDisplaySync().densityPixels),index);
          else if(title.startsWith('File:')){const details=await Runtime.mediaDetails(title);await this.showImage(details.thumbnail || details.url);}
          else if(event.href){const media=resolveResource(event.href,Runtime.api.origin(this.current.language)+'/wiki/');if(trustedResource(media))this.intercept(media);}
        }
      });return true;
    }
    // The native engine wraps loadData content in a data URL. Permit exactly
    // the pending app-initiated document load; keep arbitrary data links blocked.
    if (this.allowDocumentLoad && url.startsWith('data:text/html;')) { this.allowDocumentLoad = false; return false; }
    if (url.startsWith('wikipedia-reader://image/')) {
      const image = resolveResource(decodeURIComponent(url.substring('wikipedia-reader://image/'.length)), Runtime.api.origin(this.current.language) + '/wiki/');
      if (trustedResource(image)) this.showImage(image); return true;
    }
    try {
      const link=articleLink(url);
      if(link){
        if(pageKey(link.page)===pageKey(this.current)){
          if(link.anchor){this.controller.runJavaScript(scrollToAnchorScript(link.anchor));return true;}
          return false;
        }
        const page=emptyArticle();page.title=link.page.title;page.language=link.page.language;
        if(this.linkPreviews)this.action(async()=>this.showLinkPreview(page,link.anchor));else this.open(page,link.anchor);return true;
      }
    }catch(error){this.error=(error as Error).message;return true;}
    // Never allow remote article HTML to navigate to local files or execute a script URL.
    if (/^https?:\/\//.test(url)) { this.action(async () => Runtime.external(url)); return true; }
    return !url.startsWith('about:') && !url.startsWith('#');
  }
  private async showLinkPreview(page:Article,anchor:string='',source:HistorySource=HistorySource.InternalLink):Promise<void> {
    if(page.namespace===undefined&&page.title.includes(':'))page=(await Runtime.offline.document(page))?.page || await Runtime.api.pageInfo(page);
    if(page.namespace===14){await this.openCategory(page);return;}
    if(this.screen!=='Link preview')this.linkReturn=this.screen;
    const version=++this.linkVersion,document=this.document;
    this.previewHistorySource=source;
    this.linkPage=page;this.linkAnchor=anchor;this.linkSummary=null;this.error='';this.screen='Link preview';
    const cached=await Runtime.offline.document(page),summary=cached?.summary || await Runtime.api.summary(page);
    if(version!==this.linkVersion || this.screen!=='Link preview' || document!==this.document)return;
    const resolved:Article={title:summary.title,language:page.language,pageId:cached?.page.pageId || 0,revision:cached?.page.revision || 0,description:summary.description,thumbnail:summary.thumbnail?.source || '',namespace:summary.namespace};
    if(summary.namespace!==0){await this.open(resolved,anchor,false,source);return;}
    this.linkPage=resolved;this.linkSummary=summary;
  }
  private async showCategories(page:Article,more:boolean=false):Promise<void> {
    if(!more){this.categoryParentPage=page;this.categoryParentsReturn=this.screen;this.categoryParents=[];this.categoryParentsMore='';this.screen='Categories';}
    const batch=await Runtime.api.categories(page,more?this.categoryParentsMore:'');this.categoryParents=more?this.categoryParents.concat(batch.pages):batch.pages;this.categoryParentsMore=batch.continuation;
  }
  private async openCategory(page:Article):Promise<void> {
    if(this.screen==='Category'||(this.screen==='Categories'&&this.categoryParentsReturn==='Category')||(this.screen==='Link preview'&&this.linkReturn==='Category'))this.categoryStack.push({page:this.categoryPage,members:this.categoryMembers,continuation:this.categoryMore,subcategories:this.categorySubcategories});
    else {this.categoryReturn=this.screen==='Link preview'?this.linkReturn:this.screen==='Categories'?this.categoryParentsReturn:this.screen;this.categoryStack=[];}
    this.categoryPage=page;this.categoryMembers=[];this.categoryMore='';this.categorySubcategories=false;this.screen='Category';await this.loadCategory();
  }
  private async loadCategory(more:boolean=false):Promise<void> {
    const batch=await Runtime.api.categoryMembers(this.categoryPage,this.categorySubcategories,more?this.categoryMore:'',more?10:30);
    this.categoryMembers=more?this.categoryMembers.concat(batch.pages.filter(page=>!this.categoryMembers.some(old=>pageKey(old)===pageKey(page)))):batch.pages;this.categoryMore=batch.continuation;
  }
  @Builder
  categoryView(){
    if(this.screen==='Categories'){
      Text('Categories · '+this.categoryParentPage.title).fontSize(22)
      Button('Back').id('categories-back').onClick(()=>this.screen=this.categoryParentsReturn)
      Button('Refresh').onClick(()=>this.action(async()=>{const batch=await Runtime.api.categories(this.categoryParentPage);this.categoryParents=batch.pages;this.categoryParentsMore=batch.continuation;}))
      ForEach(this.categoryParents,(page:Article)=>{Button(htmlText(page.displayTitle || page.title).replace(/^[^:]+:/,'')).id('category-'+page.title).type(ButtonType.Normal).backgroundColor(palette(this.effectiveTheme()).paper).fontColor(palette(this.effectiveTheme()).primary).width('100%').onClick(()=>this.action(()=>this.openCategory(page)))},(page:Article)=>pageKey(page))
      if(!this.categoryParents.length&&!this.busy){Text('No categories').id('categories-empty')}
      if(this.categoryParentsMore){Button('Load more').onClick(()=>this.action(()=>this.showCategories(this.categoryParentPage,true)))}
    }else{
      Text(htmlText(this.categoryPage.displayTitle || this.categoryPage.title)).fontSize(22).id('category-title')
      Row({space:6}){Button('Back').id('category-back').onClick(()=>this.onBackPress());Button('Parent categories').id('category-parents').onClick(()=>this.action(()=>this.showCategories(this.categoryPage)))}
      Row({space:6}){Button('Pages').id('category-pages').onClick(()=>this.action(async()=>{this.categorySubcategories=false;await this.loadCategory();}));Button('Subcategories').id('category-subcategories').onClick(()=>this.action(async()=>{this.categorySubcategories=true;await this.loadCategory();}))}
      Button('Refresh').id('category-refresh').onClick(()=>this.action(()=>this.loadCategory()))
      ForEach(this.categoryMembers,(page:Article)=>{Button(){Row({space:10}){Column({space:5}){Text(htmlText(page.displayTitle || page.title)).fontSize(18).fontColor(palette(this.effectiveTheme()).primary);if(page.description){Text(page.description).fontSize(14).fontColor(palette(this.effectiveTheme()).secondary)}}.alignItems(HorizontalAlign.Start).layoutWeight(1);if(page.thumbnail){Image(page.thumbnail).width(64).height(64).objectFit(ImageFit.Cover)}}.width('100%').padding(10)}.id('category-member-'+page.title).type(ButtonType.Normal).backgroundColor(palette(this.effectiveTheme()).paper).width('100%').onClick(()=>this.action(async()=>{if(this.categorySubcategories)await this.openCategory(page);else await this.showLinkPreview(page,'',HistorySource.Category);}));},(page:Article)=>pageKey(page))
      if(!this.categoryMembers.length&&!this.busy){Text(this.categorySubcategories?'No subcategories':'No pages').id('category-empty')}
      if(this.categoryMore){Button('Load more').id('category-more').onClick(()=>this.action(()=>this.loadCategory(true)))}
    }
  }
  private async placesAction(action:string,page:Article):Promise<void>{
    if(action==='tab'){await Runtime.library.backgroundTab(page);this.notice='Article opened in a background tab';return;}
    if(action==='share'){await Runtime.shareArticle(page);return;}
    if(action==='copy'){await Runtime.copyText(articleUrl(page));this.notice='Article link copied';return;}
    if(action==='move'){
      const entries=Runtime.library.snapshot().saved.filter((entry)=>pageKey(entry.page)===pageKey(page));
      if(entries.length!==1)throw new Error('Choose an article saved in exactly one list to move it.');
      this.listId=entries[0].listId;this.selectedPages=[pageKey(page)];this.transferMove=true;this.transferReturn='Places';this.screen='Transfer articles';return;
    }
    if(action==='remove'){
      const entries=Runtime.library.snapshot().saved.filter((entry)=>pageKey(entry.page)===pageKey(page));
      if(entries.length>1){const ids=entries.map((entry)=>entry.listId);this.placesManagePage=page;this.placesRemoveIds=[];this.placesLists=Runtime.library.lists().filter((list)=>ids.includes(list.id));this.screen='Places remove lists';return;}
      for(const entry of entries)await Runtime.library.unsave(page,entry.listId);
      await Runtime.reconcileOffline();this.notice='Article removed from saved lists';return;
    }
    const document=await Runtime.offline.document(page)||await Runtime.api.article(page);
    if(action==='save'){await Runtime.save(document,0);this.notice='Article saved';}
    else if(action==='list'){this.saveTarget=document;this.saveReturn='Places';this.screen='Save to list';}
  }
  private async savePreview():Promise<void> {
    const page=this.linkPage,version=this.linkVersion;
    const document=await Runtime.offline.document(page) || await Runtime.api.article(page);
    if(version!==this.linkVersion || this.screen!=='Link preview')return;
    this.saveTarget=document;this.saveReturn='Link preview';this.screen='Save to list';
  }
  private linkPreviewImage():string {
    const url=this.linkSummary?.thumbnail?.source || '',record=Runtime.offline.record(url,this.linkPage,this.linkPage.revision);
    return record?Runtime.resources.imageSource(record):url;
  }
  private async edit(section: string = ''): Promise<void> {
    const draft = Runtime.library.snapshot().drafts.find((d: Draft) => pageKey(d.page) === pageKey(this.current) && (d.section || '') === section);
    if (draft) { this.editText = draft.text; this.editRevision = draft.baseRevision; this.editSummary = draft.summary; }
    else { const source = await Runtime.api.editSource(this.current, section); this.editText = source.text; this.editRevision = source.revision; this.editSummary = ''; }
    this.editSection = section; this.screen = 'Edit';
  }
  private async editDescription(page:Article=this.current):Promise<void> {
    const summary=await Runtime.api.summary(page);
    if(!descriptionEditable(page.language,summary))throw new Error('This page does not support description editing');
    await Runtime.api.descriptionContext(page);
    const draft=(Runtime.library.snapshot().descriptionDrafts||[]).find((item)=>pageKey(item)===pageKey(page));
    this.descriptionCaption=false;this.descriptionPage=page;this.descriptionSummary=summary;
    this.descriptionText=draft?draft.text:summary.description;this.descriptionOriginal=draft?draft.original:summary.description;this.descriptionComment=draft?.comment||'';
    this.screen='Description';
  }
  private async editCaption():Promise<void> {
    const title=(this.mediaTitle||'').trim();
    const url=this.mediaDetails?.descriptionUrl||'';
    if(!commonsCaptionEditable(title,url))throw new Error('This file does not support Commons caption editing');
    const page=emptyArticle();page.title=title;page.language=this.current.language||'en';
    const draft=(Runtime.library.snapshot().descriptionDrafts||[]).find((item)=>pageKey(item)===pageKey(page));
    const existing=this.mediaCaption||'';
    this.descriptionCaption=true;this.descriptionPage=page;this.descriptionSummary=null;
    this.descriptionText=draft?draft.text:existing;this.descriptionOriginal=draft?draft.original:existing;this.descriptionComment=draft?.comment||'';
    this.screen='Description';
  }
  private scheduleDescriptionDraft():void {
    if(this.descriptionTimer>=0)clearTimeout(this.descriptionTimer);
    this.descriptionTimer=setTimeout(()=>{this.descriptionTimer=-1;this.keepDescriptionDraft().catch((error:Error)=>{this.error='Could not save description draft: '+error.message;});},300);
  }
  private async keepDescriptionDraft():Promise<void> {
    if(this.descriptionTimer>=0){clearTimeout(this.descriptionTimer);this.descriptionTimer=-1;}
    if(this.descriptionText===this.descriptionOriginal&&!this.descriptionComment){await Runtime.library.removeDescriptionDraft(this.descriptionPage);return;}
    await Runtime.library.saveDescriptionDraft({language:this.descriptionPage.language,title:this.descriptionPage.title,text:this.descriptionText,original:this.descriptionOriginal,comment:this.descriptionComment,modified:Date.now()});
  }
  private async publishDescription():Promise<void> {
    await this.keepDescriptionDraft();
    if(this.descriptionCaption){
      await Runtime.api.submitCaption(this.descriptionPage,this.descriptionText,this.descriptionComment,this.descriptionPage.language);
      await Runtime.library.removeDescriptionDraft(this.descriptionPage);
      this.descriptionOriginal=this.descriptionText;this.descriptionComment='';
      this.mediaCaption=this.descriptionText;
      this.screen='Gallery';this.notice='Caption published';
      return;
    }
    if(!this.descriptionSummary)throw new Error('Reload the description before publishing');
    await Runtime.api.submitDescription(this.descriptionPage,this.descriptionText,this.descriptionComment,this.descriptionSummary);
    await Runtime.library.removeDescriptionDraft(this.descriptionPage);
    this.descriptionOriginal=this.descriptionText;this.descriptionComment='';
    this.descriptionSummary.description=this.descriptionText;
    if(this.document&&pageKey(this.document.page)===pageKey(this.descriptionPage)){
      this.document.page.description=this.descriptionText;
      if(this.document.summary)this.document.summary.description=this.descriptionText;
      this.current.description=this.descriptionText;
    }
    this.screen=this.document?'Article':'Drafts';this.notice='Description published';
  }
  private selectionAction(kind:string):void {
    const document=this.document;
    this.action(async()=>{
      const raw=await this.controller.runJavaScript(readSelectionScript());
      if(document!==this.document || !document)return;
      const selected=parseSelection(raw);
      if(kind==='search'){this.query=selected.text.trim();this.screen='Search';await this.search(false);}
      else if(kind==='define'){this.definitionTerm=selected.text.trim();this.definitionItems=await Runtime.definitions(this.definitionTerm,this.current.language);if(document===this.document)this.screen='Definition';}
      else if(kind==='quote'){this.selectedQuote=selected.text;this.screen='Share article';}
      else if(kind==='edit'){
        const section=selectionSection(selected),sections=await Runtime.api.editSections(document.page);
        if(document===this.document)await this.edit(editingSection(document,section,sections));
      }
    });
  }
  private defineTerm(term:string):void {
    const document=this.document;
    this.action(async()=>{
      const items=await Runtime.definitions(term,this.current.language);
      if(document===this.document && this.screen==='Definition'){this.definitionTerm=term;this.definitionItems=items;this.pageScroller.scrollTo({xOffset:0,yOffset:0});}
    });
  }
  private async keepDraft(): Promise<void> {
    await Runtime.library.saveDraft({ page: this.current, text: this.editText, summary: this.editSummary, baseRevision: this.editRevision, modified: Date.now(), section:this.editSection });
    this.notice = 'Draft saved on this device';
  }
  private async preview(discussion: boolean = false): Promise<void> {
    if (discussion) await this.keepTalkDraft(); else await this.keepDraft();
    this.previewReturn = discussion ? 'Talk compose' : 'Edit'; this.previewPage = discussion ? this.discussionPage() : this.current;
    const html = await Runtime.api.previewEdit(this.previewPage, discussion ? talkPreviewSource(this.talkCommentId ? '' : this.talkSubject, await this.discussionSource()) : this.editText);
    const page = emptyArticle(); page.title = this.previewPage.title; page.language = this.previewPage.language;
    const document: ArticleDocument = { page, html, sections: [], format: /<html\b/i.test(html) ? 'mobile-html' : 'parsed' };
    this.previewHtml = readerHtml(document, Runtime.api.origin(this.previewPage.language), this.effectiveTheme(), this.textScale,readerAppearance(Runtime.library.snapshot().settings,true));
    this.previewLoaded = false; this.previewAllowLoad = false; this.notice = ''; this.screen = 'Preview';
  }
  private async loadRevisions(more: boolean = false): Promise<void> {
    const batch = await Runtime.api.revisionPage(this.current, more ? this.revisionContinue : '');
    const items = more ? this.revisions.concat(batch.items) : batch.items;
    const seen = new Set<number>(); this.revisions = items.filter((item) => { if (seen.has(item.revid)) return false; seen.add(item.revid); return true; });
    this.revisionContinue = batch.continuation; this.screen = 'Revisions';
  }
  private async showDiff(revision: Revision): Promise<void> {
    this.diffReturn='Revisions';await this.openDiff(this.current.language,revision.revid);
  }
  private async loadActivity(more: boolean = false): Promise<void> {
    const namespace=contributionNamespaces(this.contributionExcludedNamespaces);
    if(this.screen==='Contributions'&&!more){
      this.contributionStats=null;this.contributionStatsError='';
      try{this.contributionStats=await Runtime.api.contributorStats(this.language,this.contributionUser);}catch(error){this.contributionStatsError=(error as Error).message;}
      await Runtime.library.contributionNamespaces(this.contributionExcludedNamespaces);
    }
    const batch:ActivityBatch = this.screen === 'Watchlist' ? await Runtime.api.watchlist(this.language, this.watchFilters, more ? this.activityContinue : '') :
      namespace===null?{items:[],continuation:''}:await Runtime.api.contributions(this.language, this.contributionUser, more ? this.activityContinue : '', namespace, this.contributionFilter, this.contributionOldest);
    const items = more ? this.activityItems.concat(batch.items) : batch.items, seen = new Set<string>();
    this.activityItems = items.filter((item) => { const key = activityIdentity(item); if (seen.has(key)) return false; seen.add(key); return true; });
    this.activityContinue = batch.continuation;
  }
  private async activityDiff(item: ActivityItem): Promise<void> {
    this.diffReturn=this.screen;await this.openDiff(this.language,item.revid,item.old_revid || item.parentid || 0);
  }
  private async openDiff(language:string,id:number,from:number=-1):Promise<void> {
    const context=await Runtime.api.revisionContext(language,id);
    const items=await Runtime.api.revisionDiff(context.page,from<0?(context.revision.parentid||0):from,id);
    this.diffContext=context;this.diffRevision=id;this.diffFrom=from<0?(context.revision.parentid||0):from;this.diffItems=items;this.diffThanked=false;this.diffComment='';this.diffActionNotice='';this.screen='Diff';
  }
  private diffMayThank():boolean{return this.diffContext!==null&&canThank(this.diffContext);}
  private diffMayUndo():boolean{return this.diffContext!==null&&canUndo(this.diffContext);}
  private diffMayRollback():boolean{return this.diffContext!==null&&canRollback(this.diffContext);}
  private confirmDiffAction(kind:string):void {
    const context=this.diffContext;if(!context)return;
    const allowed=kind==='thank'?canThank(context):kind==='undo'?canUndo(context):canRollback(context);if(!allowed)return;
    const label=kind==='thank'?'Send thanks':kind==='undo'?'Undo this edit':'Roll back edits';
    const message=kind==='thank'?'Publicly thank '+context.revision.user+' for this edit?':kind==='undo'?'Undo revision '+context.revision.revid+'? Your summary will be saved in the article history.':'Revert the latest consecutive edits by '+context.revision.user+'?';
    AlertDialog.show({title:label+'?',message,primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:label,action:()=>this.action(async()=>{
      if(kind==='thank'){await Runtime.api.thankRevision(context.page.language,context.revision.revid);this.diffThanked=true;this.diffActionNotice='Thanks sent to '+context.revision.user;}
      else {const result=kind==='undo'?await Runtime.api.undoRevision(context.page,context.revision.revid,context.revision.user,this.diffComment):await Runtime.api.rollbackRevision(context.page,context.revision.user);await this.openDiff(context.page.language,result.revision);this.diffActionNotice=kind==='undo'?'Edit undone':'Edits rolled back';}
    })}});
  }
  private changeWatchFilter(field: string, value: string): void {
    const next = JSON.parse(JSON.stringify(this.watchFilters)) as WatchFilters;
    if (field === 'seen') next.seen = value; else if (field === 'bots') next.bots = value;
    else if (field === 'minor') next.minor = value; else if (field === 'users') next.users = value;
    else if (field === 'revisions') next.allRevisions = value === 'all';
    else if (field === 'type') next.types = next.types.includes(value) ? next.types.filter((type:string) => type !== value) : next.types.concat([value]);
    this.watchFilters = next;
  }
  private async loadTalk(page: PageRef = this.current,returnScreen:string='Article'): Promise<void> {
    const talk = await Runtime.api.talk(page);
    this.talkLanguage=talk.page.language;this.discussionReturn=returnScreen;this.talkTitle = talk.page.title; this.talkItems = talk.items; this.talkQuery = '';
    this.talkSort = Runtime.library.snapshot().talkSort ?? 4;
    this.talkVisible = talkTopics(this.talkItems, this.talkQuery, this.talkSort); this.screen = 'Discussion';
  }
  private isTalkRead(item: TalkItem): boolean {
    return this.talkSeen.includes(pageKey({ language: this.talkLanguage, title: this.talkTitle }) + ':' + talkVersion(item));
  }
  private async markTalk(item: TalkItem, read: boolean): Promise<void> {
    await Runtime.library.markTalk({ language: this.talkLanguage, title: this.talkTitle }, talkVersion(item), read);
  }
  private discussionPage(): PageRef { return { language:this.talkLanguage, title:this.talkTitle }; }
  private renderTalk(): void {
    this.talkAllowLoad = true; const origin = Runtime.api.origin(this.talkLanguage);
    this.talkController.loadData(talkHtml(this.talkTopic ? [this.talkTopic] : [], origin, this.talkTitle, this.talkExpanded), 'text/html', 'UTF-8', origin + '/wiki/' + encodeURIComponent(this.talkTitle), origin);
  }
  private composeTalk(commentId: string): void {
    const key = pageKey(this.discussionPage());
    const draft = (Runtime.library.snapshot().talkDrafts || []).find((item: TalkDraft) => pageKey(item.page) === key && item.commentId === commentId);
    this.talkCommentId = commentId; this.talkSubject = draft?.subject || ''; this.talkMessage = draft?.text || '';
    this.editCaptchaId = ''; this.editCaptchaQuestion = ''; this.editCaptchaWord = '';
    this.screen = 'Talk compose';
  }
  private async keepTalkDraft(): Promise<void> { await Runtime.library.saveTalkDraft(this.discussionPage(), this.talkCommentId, this.talkSubject, this.talkMessage); }
  private async discussionSource(): Promise<string> {
    const page = this.discussionPage(); let sender = this.account;
    if (this.talkMessage.includes('{{{senderUserName}}}')) { const user = await Runtime.api.user(page.language); sender = user.anonymous ? '' : user.name; }
    return talkMessageSource(this.talkMessage, page, sender);
  }
  private async openTalkArchives(more: boolean = false): Promise<void> {
    const result = await Runtime.api.talkArchives(this.discussionPage(), more ? this.talkArchiveNext || 0 : 0);
    this.talkArchives = more ? this.talkArchives.concat(result.pages) : result.pages; this.talkArchiveNext = result.continuation; this.screen = 'Talk archives';
  }
  private publishTalk(): void {
    AlertDialog.show({ title:'Publish this discussion message?', message:'Your message will be public on Wikipedia. A temporary account may be created if you are not logged in.', primaryButton:{ value:'Cancel', action:() => {} }, secondaryButton:{ value:'Publish', action:() => this.action(async () => {
      await this.keepTalkDraft(); const page = this.discussionPage();
      try {
        await Runtime.api.submitTalk(page, this.talkCommentId, this.talkSubject, await this.discussionSource(), this.editCaptchaId, this.editCaptchaWord);
        this.editCaptchaId = ''; this.editCaptchaQuestion = ''; this.editCaptchaWord = '';
        await Runtime.library.removeTalkDraft(page, this.talkCommentId); await this.loadTalk(page,this.discussionReturn); this.notice = 'Discussion message published';
      } catch (error) {
        const message = (error as Error).message || '';
        if (message.startsWith('CAPTCHA_REQUIRED:')) {
          const payload = JSON.parse(message.slice('CAPTCHA_REQUIRED:'.length)) as Record<string, string>;
          this.editCaptchaId = payload.id || '';
          this.editCaptchaQuestion = payload.question || '';
          this.editCaptchaWord = '';
          this.notice = 'Solve the CAPTCHA to publish';
          return;
        }
        throw new Error(message || 'Discussion publish failed');
      }
    }) } });
  }
  private async settings(): Promise<void> {
    const value: Settings = { language: this.language, theme: this.theme, textScale: this.textScale, downloadSaved: this.downloadSaved, downloadWifiOnly: this.downloadWifiOnly, offlineQuotaMb: Number(this.offlineQuotaMb),linkPreviews:this.linkPreviews,appLanguages:this.appLanguages,fontFamily:this.fontFamily,dimImages:this.dimImages,collapseTables:this.collapseTables,loadImages:this.loadImages,readingFocus:this.readingFocus };
    value.notificationExcludedTypes=this.notificationExcludedTypes;value.notificationExcludedWikis=this.notificationExcludedWikis;
    await Runtime.settings(value); const saved=Runtime.library.snapshot().settings;this.language=saved.language;this.appLanguages=saved.appLanguages || [saved.language];if(!this.appLanguages.includes(this.searchLanguage))this.searchLanguage='';this.notice = 'Settings saved';
  }
  private resetAuthentication():void {this.usernameVersion++;if(this.usernameTimer>=0)clearTimeout(this.usernameTimer);this.usernameTimer=-1;this.registrationUsernameNotice='';this.captchaStarted=false;this.registration=false;this.registrationEmail='';this.registrationChallenge='';this.loginKind='password';this.loginToken='';this.password='';this.retypedPassword='';this.code='';this.captchaId='';this.captchaUrl='';this.captchaQuestion='';}
  private checkUsername(value:string):void {
    this.username=value;this.registrationUsernameNotice='';const version=++this.usernameVersion;
    if(this.usernameTimer>=0)clearTimeout(this.usernameTimer);this.usernameTimer=-1;if(!value.trim())return;
    this.usernameTimer=setTimeout(async()=>{this.usernameTimer=-1;try{const result=await Runtime.api.usernameAvailability(this.language,value);if(this.registration && this.usernameVersion===version)this.registrationUsernameNotice=result.message;}catch(error){if(this.registration && this.usernameVersion===version)this.registrationUsernameNotice='Could not check username availability';}},1000);
  }
  private async createAccount():Promise<void> {
    if(!this.username.trim() || !this.password)throw new Error('Enter your username and password');
    if(this.password!==this.retypedPassword)throw new Error('Passwords do not match');
    if(!this.loginToken){
      const info=await Runtime.api.registrationInfo(this.language);this.loginToken=info.token;this.registrationChallenge=info.challenge.kind;
      this.captchaId=info.challenge.captchaId;this.captchaUrl=info.challenge.imageUrl;this.captchaQuestion=info.challenge.question;
      if(info.challenge.kind!=='none'){this.notice='Complete the account verification';return;}
    }
    if(this.registrationChallenge==='hcaptcha'){
      const token=this.loginToken,result=captchaResult(await this.captchaController.runJavaScript('JSON.stringify(window.wikiCaptchaResult)'));
      if(!this.registration || this.loginToken!==token)throw new Error('Registration was cancelled');this.code=result.token;
    }
    let username:string;
    try{username=await Runtime.api.register(this.language,{username:this.username,password:this.password,retype:this.retypedPassword,email:this.registrationEmail,token:this.loginToken,captchaId:this.captchaId,captchaWord:this.code});}
    catch(error){this.loginToken='';this.code='';this.registrationChallenge='';this.captchaId='';this.captchaUrl='';throw new Error((error as Error).message);}
    const password=this.password;this.resetAuthentication();this.username=username;this.password=password;
    this.notice='Account created';await this.login();
  }
  private async login(): Promise<void> {
    const result=await Runtime.api.authenticate(this.language,{username:this.username,password:this.password,token:this.loginToken,kind:this.loginKind,code:this.code,retype:this.retypedPassword,captchaId:this.captchaId,captchaWord:this.code});
    this.code='';
    if(result.status==='PASS') {this.resetAuthentication();this.account=result.username;await Runtime.notificationCache.bind(this.account);await Runtime.readingListLogin(this.account,this.language);this.notice='Logged in';if(this.introduction){this.introductionPage=3;this.screen='Onboarding';}return;}
    const challenge=result.challenge;
    if(challenge && (result.status==='UI' || challenge.kind==='captcha') && ['totp','email','password-reset','captcha'].includes(challenge.kind)){
      this.loginToken=result.token;this.loginKind=challenge.kind;this.captchaId=challenge.captchaId;this.captchaUrl=challenge.imageUrl;this.captchaQuestion=challenge.question;
      if(challenge.kind==='password-reset'){this.password='';this.retypedPassword='';}
      this.notice=result.message || (challenge.kind==='email'?'Enter the code sent to your email':challenge.kind==='totp'?'Enter your authentication code':challenge.kind==='password-reset'?'Choose a new password':'Complete the CAPTCHA');return;
    }
    this.resetAuthentication();throw new Error(result.message || 'This authentication method is not supported');
  }
  private async loadNotifications(more:boolean=false):Promise<void> {
    try {
      const user=await Runtime.api.user(this.language);if(user.anonymous){this.notifications=[];await Runtime.notificationCache.clear();throw new Error('Log in to view notifications');}
      await Runtime.notificationCache.bind(user.name);
      const batch=await Runtime.api.notifications(this.language,more?this.notificationContinuation:'');
      const result=await Runtime.notificationCache.put(user.name,this.language,batch,more);
      this.notifications=result.items;this.notificationContinuation=result.continuation;this.notificationSaved=result.saved;this.notificationCached=false;this.notificationSelected=[];
    } catch(error) {
      const cached=error instanceof WikiNetworkError?Runtime.notificationCache.cached(this.language):null;
      if(!cached)throw error as Error;
      this.notifications=cached.items;this.notificationContinuation='';this.notificationSaved=cached.saved;this.notificationCached=true;this.notificationSelected=[];
      this.notice='Showing saved notifications. Reconnect to refresh.';
    }
  }
  private async markNotificationItems(items:NotificationItem[],read:boolean,remember:boolean=true):Promise<void> {
    if(remember)this.notificationUndo=[];
    const wikis:string[]=[];items.forEach(item=>{if(!wikis.includes(item.wiki))wikis.push(item.wiki);});
    for(const wiki of wikis){const selected=items.filter(item=>item.wiki===wiki);for(let index=0;index<selected.length;index+=50){const batch=selected.slice(index,index+50);await Runtime.api.markNotifications(this.language,batch.map(item=>item.id),read,wiki);const keys=batch.map(notificationKey);this.notifications=this.notifications.map(item=>keys.includes(notificationKey(item))?notificationRead(item,read):item);this.notificationUndo=remember?this.notificationUndo.concat(batch):this.notificationUndo.filter(item=>!keys.includes(notificationKey(item)));await Runtime.notificationCache.mark(Runtime.notificationCache.owner(),keys,read);}}
    this.notificationSelected=[];this.notice=read?'Marked as read':'Marked as unread';
  }
  private async openNotification(item:NotificationItem,link:NotificationLink):Promise<void> {
    if(this.busy)return;await this.action(async()=>this.markNotificationItems([item],true));
    if(!this.error && this.screen==='Notifications')this.intercept(link.url);
  }
  private shownNotifications():NotificationItem[] {return filterNotifications(this.notifications,this.notificationQuery,this.notificationUnread,this.notificationMentions,{wikis:this.appLanguages.concat(['commons','wikidata']),excludedWikis:this.notificationExcludedWikis,excludedTypes:this.notificationExcludedTypes});}
  private async saveNotificationFilters():Promise<void> {
    const settings=Runtime.library.snapshot().settings;settings.notificationExcludedWikis=this.notificationExcludedWikis;settings.notificationExcludedTypes=this.notificationExcludedTypes;await Runtime.library.settings(settings);
  }
  private async undoNotifications():Promise<void> {
    const previous=this.notificationUndo.slice();
    for(const read of [true,false]){const items=previous.filter(item=>item.read===read);if(items.length)await this.markNotificationItems(items,read,false);}
    this.notificationUndo=[];this.notice='Notification change undone';
  }
  @Builder
  notificationPage(){
    Text('Notifications').fontSize(22)
    if(this.notificationCached){Text('Saved notifications · '+new Date(this.notificationSaved).toLocaleString()).id('notification-cached')}
    TextInput({placeholder:'Search notifications',text:this.notificationQuery}).id('notification-query').onChange((value:string)=>this.notificationQuery=value)
    Row(){Text('Unread only');Toggle({type:ToggleType.Switch,isOn:this.notificationUnread}).id('notification-unread').onChange((value:boolean)=>this.notificationUnread=value)}
    Row(){Text('Mentions');Toggle({type:ToggleType.Switch,isOn:this.notificationMentions}).id('notification-mentions').onChange((value:boolean)=>this.notificationMentions=value)}
    Button('Refresh').id('notification-refresh').onClick(()=>this.action(async()=>this.loadNotifications()))
    Button('Filters').id('notification-filters').onClick(()=>this.notificationFiltersOpen=!this.notificationFiltersOpen)
    if(this.notificationFiltersOpen){
      Text('Sites').fontWeight(FontWeight.Bold)
      ForEach(this.appLanguages.concat(['commons','wikidata']),(wiki:string)=>{Row(){Checkbox().id('notification-wiki-'+wiki).select(!this.notificationExcludedWikis.includes(wiki)).onChange((checked:boolean)=>this.action(async()=>{this.notificationExcludedWikis=checked?this.notificationExcludedWikis.filter(value=>value!==wiki):this.notificationExcludedWikis.concat([wiki]);await this.saveNotificationFilters();}));Text(wiki)}})
      Text('Notification types').fontWeight(FontWeight.Bold)
      ForEach(notificationCategories,(category:NotificationCategory)=>{Row(){Checkbox().id('notification-type-'+category.id).select(!this.notificationExcludedTypes.includes(category.id)).onChange((checked:boolean)=>this.action(async()=>{this.notificationExcludedTypes=checked?this.notificationExcludedTypes.filter(value=>value!==category.id):this.notificationExcludedTypes.concat([category.id]);await this.saveNotificationFilters();}));Text(category.label)}})
      Button('Reset filters').onClick(()=>this.action(async()=>{this.notificationExcludedWikis=[];this.notificationExcludedTypes=[];await this.saveNotificationFilters();}))
    }
    if(this.notificationUndo.length){Button('Undo').id('notification-undo').onClick(()=>this.action(()=>this.undoNotifications()))}
    if(this.notificationSelected.length){
      Button('Mark selected read').id('notification-selected-read').onClick(()=>this.action(async()=>this.markNotificationItems(this.notifications.filter(item=>this.notificationSelected.includes(notificationKey(item))),true)))
      Button('Mark selected unread').id('notification-selected-unread').onClick(()=>this.action(async()=>this.markNotificationItems(this.notifications.filter(item=>this.notificationSelected.includes(notificationKey(item))),false)))
    }
    ForEach(this.shownNotifications(),(item:NotificationItem)=>{
      Column({space:6}){
        Row(){Checkbox().select(this.notificationSelected.includes(notificationKey(item))).onChange((checked:boolean)=>{const key=notificationKey(item);this.notificationSelected=checked?this.notificationSelected.concat([key]):this.notificationSelected.filter(value=>value!==key);});Text(item.read?'Read':'Unread').id('notification-state-'+item.id)}
        Text(item.header || item.title || item.type).fontWeight(item.read?FontWeight.Normal:FontWeight.Bold).id('notification-title-'+item.id)
        if(item.body){Text(item.body)}
        Text([item.agent,item.wiki,item.timestamp].filter(value=>!!value).join(' · ')).fontSize(12)
        ForEach(item.links,(link:NotificationLink)=>{Button(link.label).onClick(()=>this.openNotification(item,link))})
        Button(item.read?'Mark unread':'Mark read').id('notification-mark-'+item.id).onClick(()=>this.action(async()=>this.markNotificationItems([item],!item.read)))
      }.width('100%').padding(12).backgroundColor(palette(this.effectiveTheme()).paper)
    },(item:NotificationItem)=>notificationKey(item)+':'+String(item.read)+':'+String(this.notificationSelected.includes(notificationKey(item))))
    if(!this.shownNotifications().length){Text('No notifications').id('notification-empty')}
    if(this.notificationContinuation){Button('Load more').id('notification-more').onClick(()=>this.action(async()=>this.loadNotifications(true)))}
  }
  @Builder
  resultRows() {
    ForEach(this.results, (page: Article) => {
      Row(){
      Button() {
        Column({ space: 4 }) { Text(page.title).fontSize(18).fontWeight(FontWeight.Medium); Text(page.description || page.language).fontSize(13).fontColor(palette(this.effectiveTheme()).secondary); }
        .alignItems(HorizontalAlign.Start).width('100%').padding(12)
      }.id('article-' + page.language + '-' + page.title).type(ButtonType.Normal).backgroundColor(palette(this.effectiveTheme()).paper).fontColor(palette(this.effectiveTheme()).primary).layoutWeight(1).onClick(() => this.open(page,'',false,this.screen==='Discover'?this.discoverHistorySource:HistorySource.Search))
      if(Runtime.capabilityEnabled('save_article_sheet')){
        Button('Save').id('search-save-'+page.language+'-'+page.title).onClick(()=>this.action(async()=>{
          this.saveReturn=this.screen;this.saveTarget=null;this.saveSheetPendingUnsave=[];this.saveSheetEvent='';this.saveSheetCreating=false;
          await this.openSaveArticleSheet(page);
        }))
      }
      }.width('100%')
    }, (page: Article) => pageKey(page))
  }
  @Builder
  home() {
    Text('The free encyclopedia').fontSize(24).margin(12)
    Text('Read, discover and save knowledge in your language.').margin(12)
    Button('Search Wikipedia').id('home-search').onClick(() => this.navigate('Search'))
    Button('Random articles').id('random-articles').onClick(() => this.action(async () => { this.results = await Runtime.api.random(this.language); this.discoverHistorySource=HistorySource.Random; this.screen = 'Discover'; }))
    Button('Continue reading').onClick(() => this.navigate('History'))
    TextInput({ text:this.feedDay, placeholder:'YYYY-MM-DD' }).id('feed-date').onChange((value:string) => this.feedDay = value)
    Row({ space:8 }) {
      Button('Refresh Explore').id('feed-refresh').enabled(!this.feedLoading).onClick(() => this.loadFeed())
      Button('Previous day').id('feed-previous').enabled(!this.feedLoading && !!this.feedLoadedDay).onClick(() => { this.feedDay = previousFeedDate(this.feedLoadedDay); this.loadFeed(); })
    }
    Button('Customize Explore').id('feed-customize').onClick(() => this.navigate('Explore settings'))
    if (this.feedLoading) { Text('Loading Explore…').id('feed-loading') }
    if (this.feedError) { Text(this.feedError).id('feed-error').fontColor('#b32424') }
    if (this.feedLoadedDay) { Text(this.feedLoadedDay + ' · ' + this.feedLanguage).id('feed-loaded-date') }
    if (this.feedCached) { Text('Showing saved Explore content. Images may require a connection.').id('feed-cached') }
    ForEach(visibleFeedCards(this.feedItems, this.feedPreferences), (item:FeedCard) => {
      Column({ space:8 }) {
        Text(item.title).id('feed-card-' + item.id).fontSize(22).fontWeight(FontWeight.Bold)
        if (item.image) { Image(item.image).objectFit(ImageFit.Contain).width('100%').height(220) }
        if (item.text) { Text(item.text).fontSize(16) }
        if (item.artist) { Text(item.artist).fontSize(13) }
        if (item.license) { Text(item.license).fontSize(13) }
        if (item.licenseUrl) { Button('License terms').onClick(() => this.action(async () => Runtime.external(item.licenseUrl))) }
        if (item.fileTitle) { Button('File description').onClick(() => this.action(async () => Runtime.external('https://commons.wikimedia.org/wiki/' + encodeURIComponent(item.fileTitle.replace(/ /g,'_'))))) }
        ForEach(item.pages, (page:Article, index:number) => {
          Button() {
            Column({ space:4 }) { Text(page.title).fontSize(18); Text(page.description).fontSize(14) }.alignItems(HorizontalAlign.Start).padding(10)
          }.id('feed-open-' + item.id + '-' + index).width('100%').type(ButtonType.Normal).onClick(() => this.open(page,'',false,feedHistorySource(item.kind)))
        }, (page:Article) => pageKey(page))
      }.alignItems(HorizontalAlign.Start).padding(12).width('100%').border({ width:1, color:'#c8ccd1' })
    }, (item:FeedCard) => item.id)
  }
  private languageLabel(code:string):string {const index=languageCodes.indexOf(code);return (index>=0?languageNames[index]:code)+' ('+code+')';}
  private addLanguage():void {
    try{const code=validLanguage(this.addedLanguage);this.appLanguages=this.appLanguages.filter((item:string)=>item!==code).concat([code]);this.addedLanguage='';this.error='';}
    catch(error){this.error=(error as Error).message;}
  }
  private moveLanguage(code:string,delta:number):void {
    const values=this.appLanguages.slice(),index=values.indexOf(code),target=index+delta;
    if(index<0 || target<0 || target>=values.length)return;
    values.splice(index,1);values.splice(target,0,code);this.appLanguages=values;this.language=values[0];
  }
  @Builder
  searchPage() {
    Select(this.appLanguages.map((code:string):SelectOption=>({value:this.languageLabel(code)}))).id('search-language').selected(Math.max(0,this.appLanguages.indexOf(this.searchLanguage || this.language))).value(this.languageLabel(this.searchLanguage||this.language)).onSelect((index:number)=>{this.searchLanguage=this.appLanguages[index];this.clearHybrid();this.search(false);})
    Row(){Text('Only places');Toggle({type:ToggleType.Switch,isOn:this.searchPlaces}).id('search-places').onChange((value:boolean)=>{this.searchPlaces=value;this.clearHybrid();this.search(false);});}
    if(Runtime.capabilityEnabled('hybrid_search') && Runtime.hybridFeatureAvailable(this.searchLanguage || this.language)){
      Row(){
        Text('Hybrid search (r/50574)');
        Toggle({type:ToggleType.Switch,isOn:this.hybridEnabled}).id('search-hybrid').onChange((value:boolean)=>{
          this.action(async()=>{
            const language=this.searchLanguage||this.language;
            if(value)await Runtime.hybridOptIn(language,this.query);
            else await Runtime.hybridOptOut(language,this.query);
            this.hybridEnabled=value;this.clearHybrid();
            if(this.query.trim())await this.search(false);
          });
        });
      }
    }
    TextInput({ placeholder: 'Search Wikipedia', text: this.query }).id('search-input').onChange((value: string) => this.changedSearch(value)).onSubmit(() => this.search(false))
    Button('Search').id('search-submit').onClick(() => this.search(false))
    if(this.hybridEnabled && !this.hybridRequested && this.query.trim() && Runtime.hybridFeatureAvailable(this.searchLanguage||this.language)){
      Button('Try semantic search').id('search-hybrid-start').onClick(()=>{this.hybridRequested=true;this.search(false);})
    }
    if(this.hybridRequested){Button('Back to standard search').id('search-standard').onClick(()=>{this.clearHybrid();this.search(false);})}
    if(Runtime.capabilityEnabled('hybrid_search') && this.hybridMode==='hybrid'){
      Text('Hybrid '+this.hybridPhase+(this.hybridNotice?' · '+this.hybridNotice:'')).id('search-hybrid-status').fontSize(13).fontColor(palette(this.effectiveTheme()).secondary)
      if(this.hybridRetry){Button('Retry hybrid search').id('search-hybrid-retry').onClick(()=>this.action(async()=>{await Runtime.hybridRetry();this.applyHybridState();}))}
      ForEach(this.hybridSections,(section:string)=>{
        Text(section==='semantic'?'Semantic results':'Lexical results').id('search-hybrid-section-'+section).fontSize(14).fontWeight(FontWeight.Medium)
        ForEach(section==='semantic'?this.hybridSemantic:this.hybridLexical,(title:string,index:number)=>{
          Row(){
            Button(title.replace(/_/g,' ')).id('search-hybrid-'+(section==='semantic'?'sem':'lex')+'-'+index).layoutWeight(1).onClick(()=>this.open({title:title.split('#')[0].replace(/_/g,' '),language:this.searchLanguage||this.language,description:'',thumbnail:'',pageId:0,revision:0,namespace:0} as Article, title.includes('#')?title.split('#')[1]:'',false,HistorySource.Search))
            if(section==='semantic'){
              Button('Up').id('search-hybrid-up-'+index).onClick(()=>this.action(async()=>Runtime.hybridRate(title,index,true)))
              Button('Down').id('search-hybrid-down-'+index).onClick(()=>this.action(async()=>Runtime.hybridRate(title,index,false)))
            }
          }
        },(title:string)=>section+':'+title)
      },(section:string)=>section)
      Button('Turn off hybrid search').id('search-hybrid-optout').onClick(()=>this.action(async()=>{await Runtime.hybridOptOut(this.searchLanguage||this.language,this.query);this.hybridEnabled=false;this.applyHybridState();await this.search(false);}))
    } else {
      Text(this.results.length + ' results').fontSize(13).fontColor(palette(this.effectiveTheme()).secondary)
      this.resultRows()
      if(this.results.length===0){
        ForEach(this.languageCounts,(item:LanguageCount)=>{
          Button(this.languageLabel(item.language)+': '+item.count+' results').id('search-fallback-'+item.language).enabled(item.count>0).onClick(()=>{this.searchLanguage=item.language;this.search(false);})
        },(item:LanguageCount)=>item.language)
      }
      if (this.next !== null) { Button('More results').onClick(() => this.search(true)) }
    }
  }
  @Builder
  listPage() {
    if (Runtime.capabilityEnabled('save_article_sheet')) {
      Refresh({refreshing:$$this.savedRefreshing}) {
        Column(){this.savedCollectionsPage()}.width('100%')
      }.onRefreshing(()=>this.refreshSavedCollections())
    } else {
    this.readingSearchInput()
    Button('Sync reading lists').id('reading-sync').onClick(() => this.navigate('Reading list sync'))
    Row() {
      Button('Import lists').id('import-lists').onClick(()=>this.action(async()=>{if(await Runtime.importLists())this.notice='Reading lists imported';}))
      Button('Export lists').id('export-lists').onClick(()=>this.action(async()=>{if(await Runtime.exportLists(this.lists.map((list:ReadingList)=>list.id)))this.notice='Reading lists exported';}))
    }
    Row() {
      Select([{ value: 'Name A–Z' }, { value: 'Name Z–A' }, { value: 'Recently modified' }, { value: 'Oldest modified' }]).id('list-sort').selected(this.listSort).value(['Name A–Z','Name Z–A','Recently modified','Oldest modified'][this.listSort]).onSelect((index: number) => this.action(async()=>Runtime.library.readingSort(index,false)))
      Button('New list').id('new-list').onClick(() => { this.listName = ''; this.listDescription = ''; this.screen = 'New list'; })
    }
    this.readingSearchResults()
    }
  }
  private refreshSavedCollections(): void {
    this.action(async()=>{
      this.savedRefreshing=true;
      try {
        const user=await Runtime.api.user(this.language);
        if(user.anonymous || /^~\d{4}-.+/.test(user.name)) {
          AlertDialog.show({title:'Sign in to sync',message:'A permanent Wikipedia account is required to sync saved articles.',primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:'Sign in',action:()=>{this.screen='Account';}}});
          return;
        }
        await Runtime.syncLists(true,true);
      } finally {this.savedRefreshing=false;}
    });
  }
  private savedMembershipLabel(page: Article): string {
    const state=Runtime.library.snapshot();
    const ids=state.saved.filter((entry:SavedPage)=>pageKey(entry.page)===pageKey(page)).map((entry:SavedPage)=>entry.listId);
    return state.lists.filter((list:ReadingList)=>ids.includes(list.id)).map((list:ReadingList)=>list.title).join(' · ');
  }
  @Builder
  savedCollectionsPage() {
    Button(this.savedRefreshing?'Refreshing…':'Refresh saved articles').id('saved-refresh').enabled(!this.savedRefreshing).onClick(()=>this.refreshSavedCollections())
    Row() {
      Button('All articles').id('saved-all-articles').onClick(() => { this.savedCollections?.selectTab('ALL_ARTICLES'); this.selectedPages=[]; this.refresh(); })
      Button('Collections').id('saved-collections').onClick(() => { this.savedCollections?.selectTab('COLLECTIONS'); this.selectedPages=[]; this.refresh(); })
    }
    TextInput({placeholder:'Search saved',text:this.savedContentQuery}).id('saved-search').onChange((value:string) => {
      this.savedContentQuery=value; this.savedCollections?.search(value); this.selectedPages=[];
      if(this.savedSearchTimer>=0)clearTimeout(this.savedSearchTimer);
      if(!value.length)this.refresh();
      else this.savedSearchTimer=setTimeout(()=>{this.savedSearchTimer=-1;this.refresh();},150);
    })
    Select([{value:'Name A–Z'},{value:'Name Z–A'},{value:'Recently modified'},{value:'Oldest modified'}]).id('saved-sort').selected(this.savedContentSort).value(['Name A–Z','Name Z–A','Recently modified','Oldest modified'][this.savedContentSort]).onSelect((index:number)=>this.action(async()=>{await this.savedCollections?.sort(index);}))
    Button('Sync reading lists').id('reading-sync').onClick(()=>this.navigate('Reading list sync'))
    if(this.savedContentTab==='ALL_ARTICLES') {
      Button(this.savedContentFilter==='ALL_ARTICLES'?'Only outside collections':'Show all articles').id('saved-filter-default-only').onClick(()=>{this.savedCollections?.selectFilter(this.savedContentFilter==='ALL_ARTICLES'?'NOT_IN_COLLECTION':'ALL_ARTICLES');this.selectedPages=[];this.refresh();})
      Button('Select all').id('saved-select-all').onClick(()=>{this.selectedPages=this.savedCollections?.visiblePageKeys() || [];})
      Text(this.selectedPages.length+' selected').id('saved-selected-count')
      Button('Add to another collection').id('saved-add-selected').enabled(this.selectedPages.length>0).onClick(()=>{this.listName='';this.listDescription='';this.screen='Add selected to collection';})
      Button('Download selected offline').id('saved-download-selected').enabled(this.selectedPages.length>0).onClick(()=>this.action(()=>this.saveSelectedOffline()))
      Button('Remove selected downloads').id('saved-remove-download-selected').enabled(this.selectedPages.length>0).onClick(()=>this.action(async()=>{await Runtime.removeSelectedOffline(this.selectedPages);this.selectedPages=[];this.notice='Downloads removed';}))
      Button('Delete selected').id('saved-delete-selected').enabled(this.selectedPages.length>0).onClick(()=>AlertDialog.show({title:'Delete selected articles?',message:'Remove selected articles from all collections.',primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:'Delete',action:()=>this.action(async()=>{const removed=await Runtime.library.deleteSavedArticles(this.selectedPages);this.selectedPages=[];await Runtime.reconcileOffline();this.offerSavedRemovalUndo(removed);})}}))
      if(this.deletedSavedMemberships.length){Button('Undo deletion').id('saved-delete-undo').onClick(()=>this.action(async()=>{await Runtime.library.restoreSavedArticles(this.takeSavedRemovalUndo());await Runtime.reconcileOffline();}))}
      if(!this.savedContentPages.length){Text('No saved articles').id('saved-content-empty')}
      ForEach(this.savedContentPages,(saved:SavedPage)=>{
        Row(){
          Checkbox().id('saved-select-'+saved.page.language+'-'+saved.page.title).select(this.selectedPages.includes(pageKey(saved.page))).onChange((checked:boolean)=>{const key=pageKey(saved.page);this.selectedPages=this.selectedPages.filter((value:string)=>value!==key);if(checked)this.selectedPages=this.selectedPages.concat([key]);})
          Column(){
            Button(articleDisplayTitle(saved.page)).id('saved-'+saved.page.language+'-'+saved.page.title).onClick(()=>this.open(saved.page,'',false,HistorySource.ReadingList))
            Text(this.savedMembershipLabel(saved.page)).id('saved-memberships-'+saved.page.language+'-'+saved.page.title).fontSize(13)
            if(saved.offline){Text('Available offline').id('saved-offline-'+saved.page.language+'-'+saved.page.title).fontSize(12)}
          }.layoutWeight(1)
        }
      },(saved:SavedPage)=>pageKey(saved.page))
    } else {
      Button('New collection').id('new-list').onClick(()=>{if(Runtime.library.snapshot().lists.length>=MAX_READING_LISTS_LIMIT){this.notice='Reading list limit reached';return;}this.listName='';this.listDescription='';this.screen='New list';})
      if(!this.savedContentLists.length){Text('No collections').id('saved-content-empty')}
      ForEach(this.savedContentLists,(list:ReadingList)=>{
        Button(list.title).id('list-'+list.id).onClick(()=>{this.listId=list.id;this.listName=list.title;this.listDescription=list.description;this.navigate('List');})
      },(list:ReadingList)=>String(list.id))
    }
    Row(){
      Button('Import lists').id('import-lists').onClick(()=>this.action(async()=>{await Runtime.importLists();}))
      Button('Export lists').id('export-lists').onClick(()=>this.action(async()=>{await Runtime.exportLists(this.lists.map((list:ReadingList)=>list.id));}))
    }
  }
  @Builder
  readingSearchInput() {
    TextInput({placeholder:'Filter my lists and articles',text:this.readingQuery}).id('reading-filter').onChange((value:string)=>{this.readingQuery=value;this.selectedPages=[];this.selectingPages=false;this.refresh();})
    if(this.readingQuery){Button('Clear filter').id('reading-filter-clear').onClick(()=>{this.readingQuery='';this.refresh();})}
  }
  @Builder
  readingSearchResults() {
    ForEach(this.matchingLists,(list:ReadingList)=>{
      Button(list.title).id('list-'+list.id).width('100%').onClick(()=>{this.readingQuery='';this.selectedPages=[];this.selectingPages=false;this.listId=list.id;this.listName=list.title;this.listDescription=list.description;this.navigate('List');})
    },(list:ReadingList)=>String(list.id))
    if(this.readingQuery.trim()){
      Text(this.matchingLists.length+' lists · '+this.matchingPages.length+' articles').id('reading-filter-count')
      ForEach(this.matchingPages,(page:Article)=>{Button(articleDisplayTitle(page)+' · '+page.language).id('reading-match-'+page.language+'-'+page.title).width('100%').onClick(()=>this.open(page,'',false,HistorySource.ReadingList))},(page:Article)=>pageKey(page))
      if(!this.matchingLists.length && !this.matchingPages.length){Text('No matching lists or articles').id('reading-filter-empty')}
    }
  }
  @Builder
  listDetail() {
    Text(this.listName).fontSize(24)
    Text(this.listDescription)
    this.readingSearchInput()
    if(this.readingQuery.trim()) {this.readingSearchResults()} else {
    Select([{value:'Name A–Z'},{value:'Name Z–A'},{value:'Oldest modified'},{value:'Recently modified'}]).id('page-sort').selected(this.pageSort).value(['Name A–Z','Name Z–A','Oldest modified','Recently modified'][this.pageSort]).onSelect((index:number)=>this.action(async()=>Runtime.library.readingSort(index,true)))
    Button('Export this list').id('export-list').onClick(()=>this.action(async()=>{if(await Runtime.exportLists([this.listId]))this.notice='Reading list exported';}))
    Button(this.selectingPages?'Done selecting':'Select articles').id('list-select').onClick(()=>{this.selectingPages=!this.selectingPages;this.selectedPages=[];})
    if(this.selectingPages){
      Text(this.selectedPages.length+' selected').id('list-selected-count')
      Row(){
        Button('Select all').id('list-select-all').onClick(()=>this.selectedPages=this.saved.map((saved:SavedPage)=>pageKey(saved.page)))
        Button('Clear').id('list-select-clear').onClick(()=>this.selectedPages=[])
      }
      Row(){
        Button('Copy').id('list-copy').enabled(this.selectedPages.length>0).onClick(()=>{this.transferMove=false;this.transferReturn='List';this.screen='Transfer articles';})
        Button('Move').id('list-move').enabled(this.selectedPages.length>0).onClick(()=>{this.transferMove=true;this.transferReturn='List';this.screen='Transfer articles';})
        Button('Remove selected').id('list-remove-selected').enabled(this.selectedPages.length>0).onClick(()=>AlertDialog.show({title:'Remove selected articles?',message:this.selectedPages.length+' articles will be removed from this list.',primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:'Remove',action:()=>this.action(async()=>{const removed=await Runtime.library.deleteSavedArticles(this.selectedPages,this.listId);await Runtime.reconcileOffline();this.selectedPages=[];this.offerSavedRemovalUndo(removed,true);})}}))
      }
    }
    if(this.deletedListMemberships.length){Button('Undo removal').id('list-remove-undo').onClick(()=>this.action(async()=>{await Runtime.library.restoreSavedArticles(this.takeSavedRemovalUndo(true));await Runtime.reconcileOffline();}))}
    Button('Download or update this list').id('download-list').onClick(() => this.action(async () => { await Runtime.downloadList(this.listId); this.notice = 'Downloads queued'; }))
    if (this.listId !== 0) {
      Button('Edit list').onClick(() => this.navigate('Edit list'))
      Button('Delete list').onClick(() => AlertDialog.show({ title: 'Delete this reading list?', message: 'Articles in other lists will remain saved.', primaryButton: { value: 'Cancel', action: () => {} }, secondaryButton: { value: 'Delete', action: () => this.action(async () => { await Runtime.library.deleteList(this.listId); await Runtime.reconcileOffline(); this.screen = 'Saved'; }) } }))
    }
    ForEach(this.saved, (saved: SavedPage) => {
      Row() {
        if(this.selectingPages){Checkbox().id('select-'+saved.page.language+'-'+saved.page.title).select(this.selectedPages.includes(pageKey(saved.page))).onChange((checked:boolean)=>{const key=pageKey(saved.page);this.selectedPages=this.selectedPages.filter((item:string)=>item!==key);if(checked)this.selectedPages=[...this.selectedPages,key];})}
        Button(articleDisplayTitle(saved.page)).id('saved-' + saved.page.language + '-' + saved.page.title).layoutWeight(1).onClick(() => this.open(saved.page,'',false,HistorySource.ReadingList))
        Button('Remove').onClick(() => this.action(async () => { const removed=await Runtime.library.deleteSavedArticles([pageKey(saved.page)],this.listId);await Runtime.reconcileOffline();this.offerSavedRemovalUndo(removed,true); }))
      }
    }, (saved: SavedPage) => pageKey(saved.page))
    }
  }
  @Builder
  listForm() {
    TextInput({ placeholder: 'List name', text: this.listName }).id('list-name').onChange((value: string) => this.listName = value)
    TextInput({ placeholder: 'Description', text: this.listDescription }).id('list-description').onChange((value: string) => this.listDescription = value)
    Button('Save list').id('save-list').onClick(() => this.action(async () => {
      if (this.screen === 'New list') await Runtime.library.createList(this.listName, this.listDescription);
      else await Runtime.library.renameList(this.listId, this.listName, this.listDescription);
      this.screen = 'Saved';
    }))
  }
  @Builder
  articleTools() {
    if(!(this.readingFocus && this.hideReaderChrome) || this.findVisible || this.citationBackLinks){
    if(this.pronunciationState!=='idle'){
      Row({space:8}){
        Text(this.pronunciationState==='loading'?'Loading audio':this.pronunciationState==='playing'?'Playing pronunciation':this.pronunciationState==='completed'?'Pronunciation finished':this.pronunciationState==='error'?this.pronunciationError:'Audio paused').id('pronunciation-status').layoutWeight(1)
        if(['loading','playing','paused'].includes(this.pronunciationState)){Button('Stop audio').id('pronunciation-stop').onClick(()=>this.action(async()=>Runtime.pronunciation.stop()))}
      }.padding(8)
    }
    Row() {
      Text(this.current.title).fontSize(20).maxLines(1).layoutWeight(1)
      Button('More').id('reader-more').onClick(() => this.readerMenu = !this.readerMenu)
    }.padding({ left: 12, right: 12 })
    if (this.offlineReader) { Text('Reading downloaded article').id('reader-offline').fontSize(12) }
    Row({ space: 5 }) {
      if (Runtime.capabilityEnabled('save_article_sheet')) {
        Button('Save').id('save-article-sheet').onClick(() => this.action(async () => {this.saveTarget=null;this.saveReturn='Article';await this.openSaveArticleSheet();}))
      } else {
        Button('Save').id('save-article').onClick(() => {this.saveTarget=null;this.saveReturn='Article';this.navigate('Save to list');})
      }
      Button('Contents').id('reader-contents').onClick(() => this.navigate('Contents'))
      Button('Find').id('reader-find').onClick(() => { this.toggleArticleFind(); })
      Button('Watch').id('reader-watch').onClick(() => this.action(async () => { const status = await Runtime.api.watchStatus(this.current); this.watched = status.watched; this.watchExpiry = status.expiry; this.screen = 'Watch page'; }))
      Button('Discussion').id('reader-discussion').onClick(() => this.action(async () => this.loadTalk()))
    }
    if (this.readerMenu) {
    Row({ space: 5 }) {
      Button('Edit').id('reader-edit').onClick(() => this.action(async () => this.edit()))
      if(this.document?.summary&&descriptionEditable(this.current.language,this.document.summary)){Button('Edit description').id('reader-description-edit').onClick(()=>this.action(()=>this.editDescription()))}
      Button('Edit a section').id('reader-edit-section').onClick(() => this.action(async () => { this.editSections = await Runtime.api.editSections(this.current); this.screen = 'Edit sections'; }))
      Button('History').id('reader-revisions').onClick(() => this.action(async () => this.loadRevisions()))
      Button('Tabs').onClick(() => this.navigate('Tabs'))
    }
    Row({ space: 5 }) {
      Button('Back').id('reader-back').onClick(() => this.backPage(-1))
      Button('Forward').id('reader-forward').onClick(() => this.backPage(1))
      Button('Refresh').id('reader-refresh').onClick(() => this.open(this.current, '', true))
    }
    Row({ space: 5 }) {
      Button('Languages').onClick(() => this.action(async () => { this.languages = await Runtime.api.languageLinks(this.current); this.screen = 'Languages'; }))
      Button('Categories').id('reader-categories').onClick(()=>this.action(()=>this.showCategories(this.current)))
    }
    Row({space:5}) {
      Button('Media').id('reader-media').enabled(this.mediaItems.length > 0).onClick(() => { this.mediaIndex = -1; this.nextImage(1); })
      if(this.current.coordinates?.length){Button('Map').id('reader-map').onClick(()=>{this.placesInitial=this.current;this.screen='Places';})}
      Button('Share').id('reader-share').onClick(() => {this.selectedQuote='';this.screen='Share article';})
    }
    }
    if(this.citationBackLinks){
      Row({space:4}){
        Button('Reference '+this.citationBackLinks.referenceText).id('reader-citation-return').layoutWeight(1)
          .onClick(()=>this.returnToReference())
        Text(`${this.citationPosition+1} of ${this.citationBackLinks.anchors.length}`).id('reader-citation-count')
        Button('Previous').id('reader-citation-previous').onClick(()=>this.cycleCitation(-1))
        Button('Next').id('reader-citation-next').onClick(()=>this.cycleCitation(1))
        Button('Close').id('reader-citation-close').onClick(()=>this.citationBackLinks=null)
      }.width('100%')
    }else if (this.findVisible) {
      Row() {
        TextInput({ text: this.findText, placeholder: 'Find in article' }).id('reader-find-input').layoutWeight(1).onChange((text: string) => this.updateArticleFind(text))
        Text(this.findCount).id('reader-find-count')
        Button('Previous').id('reader-find-previous').enabled(this.findHasMatches).onClick(() => this.controller.searchNext(false))
        Button('Next').id('reader-find-next').enabled(this.findHasMatches).onClick(() => this.controller.searchNext(true))
      }
    }
    }
    Stack({ alignContent: Alignment.TopStart }) {
      Web({ src: 'about:blank', controller: this.controller }).id('article-web').textZoomRatio(this.textScale).javaScriptAccess(true).domStorageAccess(false).fileAccess(false).onlineImageAccess(true)
      .editMenuOptions({
        onCreateMenu:(items:TextMenuItem[]):TextMenuItem[]=>{
          const extra:TextMenuItem[]=[{id:TextMenuItemId.of('wiki-search'),content:'Search Wikipedia'},{id:TextMenuItemId.of('wiki-quote'),content:'Share quote'},{id:TextMenuItemId.of('wiki-edit'),content:'Edit here'}];
          if(this.current.language==='en')extra.push({id:TextMenuItemId.of('wiki-define'),content:'Define'});
          return items.concat(extra);
        },
        onMenuItemClick:(item:TextMenuItem):boolean=>{
          for(const kind of ['search','quote','edit','define'])if(item.id.equals(TextMenuItemId.of('wiki-'+kind))){this.selectionAction(kind);return true;}
          return false;
        }
      })
      .onControllerAttached(() => { this.readerStarted = false; })
      .onPageEnd(() => {
        if (!this.readerStarted) { this.readerStarted = true; this.renderArticle(); }
        else {
          if (this.anchor) { this.controller.runJavaScript(scrollToAnchorScript(this.anchor)); this.anchor = ''; }
          else if (!this.restoredPosition && Runtime.readingPosition > 0) this.controller.runJavaScript('window.scrollTo(0,' + Runtime.readingPosition + ')');
          this.restoredPosition = true;
          this.observeReader();
        }
      })
      .onInterceptRequest((event) => { if (event && /^https:\/\//.test(event.request.getRequestUrl())) return this.resourceResponse(event.request.getRequestUrl()); return null; })
      .onSearchResultReceive((event) => {
        if (!event || !this.findVisible || !this.findText) return;
        this.findHasMatches = event.numberOfMatches > 0;
        this.findCount = String(this.findHasMatches ? event.activeMatchOrdinal + 1 : 0) + ' / ' + event.numberOfMatches;
      })
      .onTouch((event:TouchEvent)=>{
        if(!this.readingFocus || !event.touches.length)return;
        const y=event.touches[0].screenY;
        if(event.type===TouchType.Down)this.readerTouchY=y;
        else if(event.type===TouchType.Move){
          const delta=y-this.readerTouchY;
          // Use physical gesture direction. Hiding chrome resizes ArkWeb and
          // may itself emit a reverse scroll event; that must not reopen it.
          if(delta>16){this.hideReaderChrome=false;this.readerTouchY=y;}
          else if(delta< -16 && this.readerOffset>20){this.hideReaderChrome=true;this.readerTouchY=y;}
        }
      })
      .onScroll((event) => {
        // The overlay follows the actual viewport even while PCS is loading.
        // Only persistence waits for restoration, so startup cannot erase the
        // saved position or leave the lead image covering scrolled text.
        if(event){if(event.yOffset<20)this.hideReaderChrome=false;this.readerOffset=event.yOffset;if(this.restoredPosition)Runtime.updateReadingPosition(event.yOffset);}
      })
      .onLoadIntercept((event) => event ? this.intercept(event.data.getRequestUrl()) : true).width('100%').height('100%')
      if (this.loadImages && this.leadImage && this.readerOffset < 180) {
        Image(this.leadSource()).id('reader-lead-image').brightness(this.dimImages && darkTheme(this.effectiveTheme())?155/255:1).objectFit(ImageFit.Cover).width('100%').height(180).translate({ y: -this.readerOffset }).onClick(() => this.showImage(this.leadImage))
      }
    }.width('100%').layoutWeight(1).clip(true)
  }
  @Builder
  settingsPage() {
    Scroll() {
      Column({ space: 8 }) {
        // Appearance first (Android ThemeChooser parity); keep above long language lists.
        Text('Text size: ' + this.textScale + '%').id('settings-text-size-label')
        Row({ space: 12 }) {
          Button('A-').id('settings-text-size-decrease').onClick(() => { this.textScale = Math.max(50, this.textScale - 10) })
          Slider({ value: this.textScale, min: 50, max: 200, step: 10 }).id('settings-text-size').layoutWeight(1).onChange((value: number) => this.textScale = value)
          Button('A+').id('settings-text-size-increase').onClick(() => { this.textScale = Math.min(200, this.textScale + 10) })
        }
        Select([{value:'System'},{value:'Light'},{value:'Dark'},{value:'Black'},{value:'Sepia'}]).id('settings-theme').selected(['system','light','dark','black','sepia'].indexOf(this.theme)).value(this.theme).onSelect((index:number)=>this.theme=['system','light','dark','black','sepia'][index])
        Select([{value:'Sans serif'},{value:'Serif'}]).id('settings-font').selected(this.fontFamily==='serif'?1:0).value(this.fontFamily==='serif'?'Serif':'Sans serif').onSelect((index:number)=>this.fontFamily=index===1?'serif':'sans-serif')
        Row(){Text('Dim images in dark themes');Toggle({type:ToggleType.Switch,isOn:this.dimImages}).id('settings-dim-images').onChange((value:boolean)=>this.dimImages=value);}
        Row(){Text('Collapse tables');Toggle({type:ToggleType.Switch,isOn:this.collapseTables}).id('settings-collapse-tables').onChange((value:boolean)=>this.collapseTables=value);}
        Row(){Text('Load images');Toggle({type:ToggleType.Switch,isOn:this.loadImages}).id('settings-load-images').onChange((value:boolean)=>this.loadImages=value);}
        Row(){Text('Reading focus mode');Toggle({type:ToggleType.Switch,isOn:this.readingFocus}).id('settings-reading-focus').onChange((value:boolean)=>{this.readingFocus=value;this.hideReaderChrome=false;});}
        Row() { Text('Download saved articles and resources'); Toggle({ type: ToggleType.Switch, isOn: this.downloadSaved }).onChange((value: boolean) => this.downloadSaved = value); }
        Row() { Text('Show article link previews'); Toggle({type:ToggleType.Switch,isOn:this.linkPreviews}).id('settings-link-previews').onChange((value:boolean)=>this.linkPreviews=value); }
        Row() { Text('Download only over Wi-Fi'); Toggle({ type: ToggleType.Switch, isOn: this.downloadWifiOnly }).id('download-wifi-only').onChange((value: boolean) => this.downloadWifiOnly = value); }
        Text('Offline storage limit (MiB)')
        TextInput({ text: this.offlineQuotaMb }).id('offline-quota').type(InputType.Number).onChange((value: string) => this.offlineQuotaMb = value)
        Button('Save settings').id('save-settings').onClick(() => this.action(async () => this.settings()))
        Text('Wikipedia language code')
        TextInput({ text: this.language, placeholder: 'en' }).id('settings-language').onChange((value: string) => this.language = value)
        Text('Preferred Wikipedia languages')
        ForEach(this.appLanguages,(code:string,index:number)=>{
          Column(){
            Text(this.languageLabel(code))
            Row(){
              Button('Move up').id('language-up-'+code).enabled(index>0).onClick(()=>this.moveLanguage(code,-1))
              Button('Move down').id('language-down-'+code).enabled(index<this.appLanguages.length-1).onClick(()=>this.moveLanguage(code,1))
              Button('Remove').id('language-remove-'+code).enabled(this.appLanguages.length>1).onClick(()=>{this.appLanguages=this.appLanguages.filter((item:string)=>item!==code);this.language=this.appLanguages[0];})
            }
          }
        },(code:string)=>code)
        TextInput({text:this.addedLanguage,placeholder:'Language code, e.g. de'}).id('settings-add-language').onChange((value:string)=>this.addedLanguage=value)
        Button('Add language').id('language-add').onClick(()=>this.addLanguage())
      }.width('100%')
    }.width('100%').layoutWeight(1)
  }
  private async finishIntroduction():Promise<void> {
    await this.settings();await Runtime.library.completeOnboarding();this.introduction=false;this.notice='';this.screen='Explore';this.consumeLink();
  }
  @Builder
  introductionContent(page:number) {
    Column({space:18}) {
      if(page===0){Image($r('app.media.onboarding_0')).width(160).height(160).objectFit(ImageFit.Contain)}
      else if(page===1){Image($r('app.media.onboarding_1')).width(160).height(160).objectFit(ImageFit.Contain)}
      else if(page===2){Image($r('app.media.onboarding_2')).width(160).height(160).objectFit(ImageFit.Contain)}
      else {Image($r('app.media.onboarding_3')).width(160).height(160).objectFit(ImageFit.Contain)}
      Text(onboardingTitles[page]).id('onboarding-title-'+page).fontSize(30).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center)
      Text(onboardingDescriptions[page]).fontSize(19)
      if(page===0){
        ForEach(this.appLanguages,(code:string)=>{Text(this.languageLabel(code)).id('onboarding-language-'+code).fontSize(20)},(code:string)=>code)
        Button('Add or edit languages').id('onboarding-languages').onClick(()=>{this.languageQuery='';this.screen='Onboarding languages';})
        Button('About Wikipedia').id('onboarding-about').onClick(()=>this.action(()=>Runtime.external(onboardingLinks['about'])))
      }else if(page===2){
        Button('Join Wikipedia').id('onboarding-login').onClick(()=>this.screen='Account')
        Button('Offline reading and data').id('onboarding-offline').onClick(()=>this.action(()=>Runtime.external(onboardingLinks['offline'])))
      }else if(page===3){
        Button('Privacy policy').id('onboarding-privacy').onClick(()=>this.action(()=>Runtime.external(onboardingLinks['privacy'])))
        Button('Terms of use').id('onboarding-terms').onClick(()=>this.action(()=>Runtime.external(onboardingLinks['termsOfUse'])))
      }
    }.width('100%').padding(24)
  }
  @Builder
  introductionView() {
    Column({space:12}) {
      Swiper(this.introductionPager){
        ForEach([0,1,2,3],(page:number)=>{Scroll(){this.introductionContent(page)}.width('100%').height('100%')})
      }.index(this.introductionPage).loop(false).indicator(true).onChange((index:number)=>this.introductionPage=index).layoutWeight(1).width('100%')
      Text('Page '+(this.introductionPage+1)+' of 4').id('onboarding-page').accessibilityText('Page '+(this.introductionPage+1)+' of 4')
      Row({space:12}) {
        if(this.introductionPage<3){Button('Skip').id('onboarding-skip').enabled(!this.busy).onClick(()=>this.action(()=>this.finishIntroduction()))}
        if(this.introductionPage>0){Button('Back').id('onboarding-back').onClick(()=>this.introductionPager.showPrevious())}
        if(this.introductionPage<3){Button('Next').id('onboarding-next').onClick(()=>this.introductionPager.showNext())}
        else {Button('Get started').id('onboarding-done').enabled(!this.busy).onClick(()=>this.action(()=>this.finishIntroduction()))}
      }.padding(16)
    }.layoutWeight(1).width('100%')
  }
  @Builder
  introductionLanguages() {
    Text('Wikipedia languages').fontSize(24)
    ForEach(this.appLanguages,(code:string,index:number)=>{
      Column(){
        Text(this.languageLabel(code)).id('onboarding-selected-'+code)
        Row({space:6}){
          Button('Move up').id('onboarding-up-'+code).enabled(index>0).onClick(()=>this.moveLanguage(code,-1))
          Button('Move down').id('onboarding-down-'+code).enabled(index<this.appLanguages.length-1).onClick(()=>this.moveLanguage(code,1))
          Button('Remove').id('onboarding-remove-'+code).enabled(this.appLanguages.length>1).onClick(()=>{this.appLanguages=this.appLanguages.filter((item:string)=>item!==code);this.language=this.appLanguages[0];})
        }
      }
    },(code:string)=>code)
    Button('Done').id('onboarding-languages-done').onClick(()=>this.action(async()=>{await this.settings();this.notice='';this.screen='Onboarding';}))
    TextInput({text:this.languageQuery,placeholder:'Search languages'}).id('onboarding-language-search').onChange((value:string)=>this.languageQuery=value)
    ForEach(languageCodes.filter((code:string,index:number)=>!this.appLanguages.includes(code) && (code+' '+languageNames[index]).toLowerCase().includes(this.languageQuery.toLowerCase())),(code:string)=>{
      Button(this.languageLabel(code)).id('onboarding-add-'+code).onClick(()=>{this.addedLanguage=code;this.addLanguage();})
    },(code:string)=>code)
  }
  @Builder
  accountPage() {
    Text(this.account ? 'Logged in as ' + this.account : this.registration?'Create a Wikipedia account':'Log in to Wikipedia')
    if(!this.account && this.registration){
      TextInput({placeholder:'Username',text:this.username}).id('register-username').onChange((value:string)=>this.checkUsername(value))
      if(this.registrationUsernameNotice){Text(this.registrationUsernameNotice).id('register-username-status')}
      TextInput({placeholder:'Password',text:this.password}).type(InputType.Password).id('register-password').onChange((value:string)=>this.password=value)
      TextInput({placeholder:'Repeat password',text:this.retypedPassword}).type(InputType.Password).id('register-repeat').onChange((value:string)=>this.retypedPassword=value)
      TextInput({placeholder:'Email (optional)',text:this.registrationEmail}).type(InputType.Email).id('register-email').onChange((value:string)=>this.registrationEmail=value)
      if(this.registrationChallenge==='captcha'){
        Text(this.captchaQuestion)
        if(this.captchaUrl){Image(this.captchaUrl).objectFit(ImageFit.Contain).width('100%').height(100)}
        TextInput({placeholder:'CAPTCHA response',text:this.code}).id('register-captcha').onChange((value:string)=>this.code=value)
      }
      if(this.registrationChallenge==='hcaptcha'){
        Web({src:'about:blank',controller:this.captchaController}).javaScriptAccess(true).fileAccess(false).domStorageAccess(false).id('register-hcaptcha').width('100%').height(420)
          .onControllerAttached(()=>this.captchaStarted=false)
          .onPageEnd(()=>{if(!this.captchaStarted){this.captchaStarted=true;this.captchaController.loadData(hcaptchaHtml(this.language,darkTheme(this.effectiveTheme())),'text/html','UTF-8','https://meta.wikimedia.org/','https://meta.wikimedia.org/');}})
        Button('Continue after verification').id('register-captcha-continue').onClick(()=>this.action(async()=>this.createAccount()))
        Button('Retry verification').id('register-captcha-retry').onClick(()=>this.captchaController.loadData(hcaptchaHtml(this.language,darkTheme(this.effectiveTheme())),'text/html','UTF-8','https://meta.wikimedia.org/','https://meta.wikimedia.org/'))
      }else{Button('Create account').id('register-submit').onClick(()=>this.action(async()=>this.createAccount()))}
      Button('Back to login').id('register-cancel').onClick(()=>this.resetAuthentication())
    }else if (!this.account) {
      if(this.loginKind==='password' || this.loginKind==='captcha'){
        TextInput({placeholder:'Username',text:this.username}).id('login-username').onChange((value:string)=>this.username=value)
      }else{Text(this.username)}
      if(['password','captcha','password-reset'].includes(this.loginKind)){
        TextInput({placeholder:this.loginKind==='password-reset'?'New password':'Password',text:this.password}).type(InputType.Password).id('login-password').onChange((value:string)=>this.password=value)
      }
      if(this.loginKind==='password-reset'){
        TextInput({placeholder:'Repeat new password',text:this.retypedPassword}).type(InputType.Password).id('login-password-repeat').onChange((value:string)=>this.retypedPassword=value)
      }
      if(this.loginKind==='totp' || this.loginKind==='email'){
        TextInput({placeholder:this.loginKind==='email'?'Email authentication code':'Authentication code',text:this.code}).id('login-auth-code').onChange((value:string)=>this.code=value)
      }
      if(this.loginKind==='captcha'){
        if(this.captchaQuestion){Text(this.captchaQuestion)}
        if(this.captchaUrl){Image(this.captchaUrl).id('login-captcha-image').objectFit(ImageFit.Contain).width('100%').height(100)}
        TextInput({placeholder:'CAPTCHA response',text:this.code}).id('login-captcha-response').onChange((value:string)=>this.code=value)
      }
      Button(this.loginKind==='password'?'Log in':'Continue').id('login-submit').onClick(()=>this.action(async()=>this.login()))
      if(this.loginKind==='password'){
        Button('Create account').id('register-open').onClick(()=>{this.resetAuthentication();this.registration=true;})
        Button('Forgot password?').id('login-forgot').onClick(()=>this.action(async()=>Runtime.external(Runtime.api.origin(this.language)+'/wiki/Special:PasswordReset')))
      }
      if(this.loginKind!=='password'){Button('Cancel sign-in').id('login-cancel').onClick(()=>this.resetAuthentication())}
    } else { Button('Log out').id('account-logout').onClick(() => AlertDialog.show({title:'Log out?',message:'This will log you out on all devices where you are currently logged in. Do you want to continue?',primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:'Log out',action:()=>this.action(async()=>{await Runtime.logout(this.language);this.notifications=[];this.account='';this.resetAuthentication();})}})) }
  }
  @Builder
  talkReader() {
    Row({ space: 6 }) {
      Button('Back to topics').id('talk-back').onClick(() => this.screen = 'Discussion')
      if (this.talkTopic?.name) {
        Button(this.talkSubscriptionKnown ? (this.talkSubscription ? 'Unsubscribe' : 'Subscribe') : 'Subscription').onClick(() => this.action(async () => {
          if (!this.talkTopic) return;
          if (!this.talkSubscriptionKnown) { this.talkSubscription = await Runtime.api.talkSubscribed(this.discussionPage(), this.talkTopic.name); this.talkSubscriptionKnown = true; }
          else this.talkSubscription = await Runtime.api.subscribeTalk(this.discussionPage(), this.talkTopic.name, !this.talkSubscription);
        }))
      }
    }
    if (this.talkTopic?.replies.length) {
      Button(this.talkExpanded ? 'Collapse replies' : 'Expand replies').id('talk-expand').onClick(() => { this.talkExpanded = !this.talkExpanded; this.renderTalk(); })
    }
    Web({ src: 'about:blank', controller: this.talkController }).id('talk-web').javaScriptAccess(false).fileAccess(false).domStorageAccess(false)
      .onPageEnd(() => {
        if (!this.talkLoaded) {
          this.talkLoaded = true; this.renderTalk();
        }
      })
      .onLoadIntercept((event) => {
        if (!event) return true;
        const url = event.data.getRequestUrl();
        if (this.talkAllowLoad && url.startsWith('data:text/html;')) { this.talkAllowLoad = false; return false; }
        if (url.startsWith('wikipedia-talk://reply/')) {
          const id = decodeURIComponent(url.substring('wikipedia-talk://reply/'.length));
          if (this.talkThread.some((item:TalkItem) => item.id === id && item.type === 'comment')) this.composeTalk(id);
          return true;
        }
        if (/^https?:\/\//.test(url)) { this.action(async () => Runtime.external(url)); return true; }
        return url !== 'about:blank';
      }).width('100%').layoutWeight(1)
  }
  @Builder
  previewTools() {
    Row() {
      Button('Back to editing').id('preview-back').onClick(() => this.screen = this.previewReturn)
      Text('Preview — not published').fontSize(16)
    }
    Web({ src: 'about:blank', controller: this.previewController }).id('edit-preview-web').textZoomRatio(this.textScale).javaScriptAccess(true).fileAccess(false).domStorageAccess(false)
      .onPageEnd(() => {
        if (!this.previewLoaded) {
          this.previewLoaded = true; this.previewAllowLoad = true;
          const origin = Runtime.api.origin(this.previewPage.language);
          this.previewController.loadData(this.previewHtml, 'text/html', 'UTF-8', origin + '/wiki/' + encodeURIComponent(this.previewPage.title), origin);
        }
      })
      .onInterceptRequest((event) => { if (event && /^https:\/\//.test(event.request.getRequestUrl())) return this.resourceResponse(event.request.getRequestUrl()); return null; })
      .onLoadIntercept((event) => {
        if (!event) return true;
        const url = event.data.getRequestUrl();
        if (this.previewAllowLoad && url.startsWith('data:text/html;')) { this.previewAllowLoad = false; return false; }
        if (/^https?:\/\//.test(url)) { this.action(async () => Runtime.external(url)); return true; }
        return !url.startsWith('about:') && !url.startsWith('#');
      }).layoutWeight(1).width('100%')
  }
  @Builder
  descriptionEditor() {
    Text(this.descriptionPage.title).fontSize(24)
    Text(this.descriptionCaption?'Caption on Commons':(localDescription(this.descriptionPage.language)?'Short description on Wikipedia':'Description on Wikidata')).fontSize(16)
    TextArea({text:this.descriptionText,placeholder:this.descriptionCaption?'Caption':'Description'}).id('description-text').height(120).onChange((value:string)=>{this.descriptionText=value;this.scheduleDescriptionDraft();})
    if(validateDescription(this.descriptionText,this.descriptionPage.language,this.descriptionCaption).error){Text(validateDescription(this.descriptionText,this.descriptionPage.language,this.descriptionCaption).error).id('description-error')}
    if(validateDescription(this.descriptionText,this.descriptionPage.language,this.descriptionCaption).warning){Text(validateDescription(this.descriptionText,this.descriptionPage.language,this.descriptionCaption).warning).id('description-warning')}
    TextInput({text:this.descriptionComment,placeholder:'Edit summary (optional)'}).id('description-comment').onChange((value:string)=>{this.descriptionComment=value;this.scheduleDescriptionDraft();})
    Button('Keep draft').id('description-keep').onClick(()=>this.action(async()=>{await this.keepDescriptionDraft();this.notice='Draft saved on this device';}))
    Button(this.descriptionCaption?'Publish caption':'Publish description').id('description-publish').enabled(!this.busy&&!validateDescription(this.descriptionText,this.descriptionPage.language,this.descriptionCaption).error&&this.descriptionText.trim()!==this.descriptionOriginal).onClick(()=>AlertDialog.show({title:this.descriptionCaption?'Publish caption?':'Publish description?',message:'Your changes will be public and attributed to your account.',primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:'Publish',action:()=>this.action(()=>this.publishDescription())}}))
    Button('Discard draft').id('description-discard').onClick(()=>AlertDialog.show({title:'Discard description draft?',message:'Your saved draft for this article will be removed.',primaryButton:{value:'Keep editing',action:()=>{}},secondaryButton:{value:'Discard',action:()=>this.action(async()=>{if(this.descriptionTimer>=0){clearTimeout(this.descriptionTimer);this.descriptionTimer=-1;}await Runtime.library.removeDescriptionDraft(this.descriptionPage);this.screen=this.descriptionCaption?'Gallery':(this.document?'Article':'Drafts');})}}))
  }
  private async publishEdit(): Promise<void> {
    this.editConflictVisible = false;
    try {
      await this.keepDraft();
      await Runtime.api.submitEdit(this.current, this.editText, this.editSummary, this.editRevision, this.editSection, this.editCaptchaId, this.editCaptchaWord);
      await Runtime.library.removeDraft(this.current, this.editSection);
      this.editCaptchaId = ''; this.editCaptchaQuestion = ''; this.editCaptchaWord = '';
      this.notice = 'Changes published'; this.screen = 'History';
    } catch (error) {
      const message = (error as Error).message || '';
      if (message.startsWith('CAPTCHA_REQUIRED:')) {
        const payload = JSON.parse(message.slice('CAPTCHA_REQUIRED:'.length)) as Record<string, string>;
        this.editCaptchaId = payload.id || '';
        this.editCaptchaQuestion = payload.question || '';
        this.editCaptchaWord = '';
        this.notice = 'Solve the CAPTCHA to publish';
        return;
      }
      if (message === 'EDIT_CONFLICT') {
        this.editConflictVisible = true;
        this.notice = 'Edit conflict';
        return;
      }
      throw new Error(message || 'Publish failed');
    }
  }
  @Builder
  editor() {
    Text('Editing ' + this.current.title + (this.editSection ? ' · Section ' + this.editSection : ' · Whole page')).fontSize(20)
    TextArea({ text: this.editText, placeholder: 'Article source' }).id('edit-source').height(300).onChange((value: string) => this.editText = value)
    TextInput({ placeholder: 'Edit summary', text: this.editSummary }).id('edit-summary').onChange((value: string) => this.editSummary = value)
    if (this.editConflictVisible) {
      Text('Edit conflict').id('edit-conflict-title').fontSize(18).fontColor('#b32424')
      Text('The page has already been modified by a different user, and is conflicting with your edit. Please copy your edits, go back and refresh the page, then try editing again.').id('edit-conflict-message')
      Button('OK').id('edit-conflict-ok').onClick(() => { this.editConflictVisible = false; this.notice = ''; })
    }
    if (this.editCaptchaId) {
      Text('To help protect against automated spam, solve this CAPTCHA').id('edit-captcha-prompt')
      if (this.editCaptchaQuestion) { Text(this.editCaptchaQuestion + ' =').id('edit-captcha-question') }
      TextInput({ placeholder: 'CAPTCHA response', text: this.editCaptchaWord }).id('edit-captcha-response').onChange((value: string) => this.editCaptchaWord = value)
    }
    Button('Keep draft').id('keep-draft').onClick(() => this.action(async () => this.keepDraft()))
    Button('Preview changes').id('edit-preview').onClick(() => this.action(async () => this.preview()))
    Button('Publish changes').id('edit-publish').onClick(() => AlertDialog.show({ title: 'Publish to Wikipedia?', message: 'Your changes will be public and attributed to your account.', primaryButton: { value: 'Cancel', action: () => {} }, secondaryButton: { value: 'Publish', action: () => this.action(async () => this.publishEdit()) } }))
  }
  @Builder
  activityRows() {
    TextInput({ text:this.activityQuery, placeholder:'Search title, contributor or summary' }).id('activity-search').onChange((value:string) => this.activityQuery = value)
    Text(filterActivity(this.activityItems, this.activityQuery).length + ' changes').id('activity-count')
    if (this.activityContinue) { Button('Older changes').id('activity-more').onClick(() => this.action(async () => this.loadActivity(true))) }
    ForEach(filterActivity(this.activityItems, this.activityQuery), (item:ActivityItem) => {
      Column({ space:6 }) {
        Text(item.timestamp).fontSize(13)
        if(activityIsLog(item)){Text(item.title).id('activity-log-'+(item.logid||0)).fontWeight(FontWeight.Bold)}
        else {Button(item.title).id('activity-page-' + item.revid).onClick(() => { const page = emptyArticle(); page.title = item.title; page.language = this.language; this.open(page); })}
        Text(item.user + (item.minor ? ' · minor edit' : '') + (item.bot ? ' · bot' : '')).fontSize(14)
        Text(activitySummary(item))
        if(activityIsLog(item)){if(activityLogLabel(item)){Text(activityLogLabel(item)).fontSize(13)}}
        else {Text(String(item.sizediff ?? ((item.newlen || 0) - (item.oldlen || 0))) + ' bytes').fontSize(13)}
        if (!activityIsLog(item) && item.revid > 0) { Button('View changes').id('activity-diff-' + item.revid).onClick(() => this.action(async () => this.activityDiff(item))) }
      }.width('100%').padding(12).opacity(activityIsLog(item)?0.5:1)
    }, (item:ActivityItem) => activityIdentity(item))
  }
  @Builder
  watchlistFilters() {
    Select([{ value:'Latest revision per page' },{ value:'All revisions' }]).selected(this.watchFilters.allRevisions ? 1 : 0).value(this.watchFilters.allRevisions?'All revisions':'Latest revision per page').onSelect((index:number) => this.changeWatchFilter('revisions', index ? 'all' : 'latest'))
    Select([{ value:'All seen/unseen changes' },{ value:'Unseen changes' },{ value:'Seen changes' }]).selected(['','unread','!unread'].indexOf(this.watchFilters.seen)).value(['All seen/unseen changes','Unseen changes','Seen changes'][['','unread','!unread'].indexOf(this.watchFilters.seen)]).onSelect((index:number) => this.changeWatchFilter('seen', ['','unread','!unread'][index]))
    Select([{ value:'All editors' },{ value:'Bots' },{ value:'Humans' }]).selected(['','bot','!bot'].indexOf(this.watchFilters.bots)).value(['All editors','Bots','Humans'][['','bot','!bot'].indexOf(this.watchFilters.bots)]).onSelect((index:number) => this.changeWatchFilter('bots', ['','bot','!bot'][index]))
    Select([{ value:'All edits' },{ value:'Minor edits' },{ value:'Non-minor edits' }]).selected(['','minor','!minor'].indexOf(this.watchFilters.minor)).value(['All edits','Minor edits','Non-minor edits'][['','minor','!minor'].indexOf(this.watchFilters.minor)]).onSelect((index:number) => this.changeWatchFilter('minor', ['','minor','!minor'][index]))
    Select([{ value:'All users' },{ value:'Unregistered users' },{ value:'Registered users' }]).selected(['','anon','!anon'].indexOf(this.watchFilters.users)).value(['All users','Unregistered users','Registered users'][['','anon','!anon'].indexOf(this.watchFilters.users)]).onSelect((index:number) => this.changeWatchFilter('users', ['','anon','!anon'][index]))
    ForEach(['edit','new','categorize','external','log'], (type:string, index:number) => {
      Row({ space:8 }) { Checkbox().select(this.watchFilters.types.includes(type)).onChange(() => this.changeWatchFilter('type', type)); Text(['Page edits','Page creations','Category changes','Wikidata edits','Logged actions'][index]) }
    })
    Button('Apply filters').id('watchlist-apply').onClick(() => this.action(async () => { await Runtime.library.watchFilters(this.watchFilters); await this.loadActivity(); }))
    Button('Reset filters').id('watchlist-reset').onClick(() => this.action(async () => { this.watchFilters = defaultWatchFilters(); await Runtime.library.watchFilters(this.watchFilters); await this.loadActivity(); }))
  }
  @Builder
  body() {
    if (this.screen === 'Explore') { this.home() }
    else if (this.screen === 'Explore settings') {
      Text('Customize Explore').fontSize(24)
      ForEach(this.feedPreferences, (item:FeedPreference, index:number) => {
        Row({ space:8 }) {
          Checkbox({ name:item.kind }).id('feed-toggle-' + item.kind).select(item.enabled).onChange((value:boolean) => this.feedSetting(item.kind,value))
          Text(item.kind).layoutWeight(1)
          Button('Up').id('feed-up-' + item.kind).enabled(index > 0).onClick(() => this.feedSetting(item.kind,item.enabled,-1))
          Button('Down').id('feed-down-' + item.kind).enabled(index < this.feedPreferences.length - 1).onClick(() => this.feedSetting(item.kind,item.enabled,1))
        }.width('100%')
      }, (item:FeedPreference) => item.kind)
      Button('Reset Explore').id('feed-reset').onClick(() => this.action(async () => { const items = defaultFeedPreferences(); await Runtime.library.feedPreferences(items); this.feedPreferences = items; }))
      Button('Done').id('feed-settings-done').onClick(() => this.navigate('Explore'))
    }
    else if (this.screen === 'Search') { this.searchPage() }
    else if (this.screen === 'Discover') { this.resultRows() }
    else if (this.screen === 'Reading list sync') {
      Text('Sync reading lists').fontSize(24)
      Text(this.listSyncEnabled ? 'Sync enabled for '+this.listSyncOwner : 'Sync is off')
      if(this.listSyncCursor) { Text('Last completed sync: '+this.listSyncCursor).id('reading-sync-last') }
      if(this.listSyncError) { Text(this.listSyncError).id('reading-sync-error').fontColor('#b32424') }
      if(this.listSyncTeardownPending){Text('Server list removal is pending')}
      if(this.listSyncSignedOut){
        Text('Log in to sync your reading lists.')
        Button('Log in').id('reading-sync-login').onClick(()=>{this.account='';this.screen='Account';})
      }
      if(!this.listSyncSignedOut && (this.listSyncEnabled || this.listSyncTeardownPending)) {
        Button('Sync now').id('reading-sync-now').onClick(() => this.action(async () => { await Runtime.syncLists();this.notice=Runtime.listSyncSkipped?'Reading list sync is currently unavailable':'Reading lists synced'; }))
        if(this.listSyncEnabled)Button('Turn off sync on this device').id('reading-sync-disable').onClick(() => this.action(async () => Runtime.library.disableReadingSync()))
      }
      if(!this.listSyncEnabled && !this.listSyncSignedOut) {
        Button('Enable sync').id('reading-sync-enable').onClick(() => AlertDialog.show({title:'Sync your reading lists?',message:'Your local reading lists will merge with the reading lists in your signed-in Wikipedia account.',primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:'Enable',action:()=>this.action(async()=>{await Runtime.syncLists(true);this.notice=Runtime.listSyncSkipped?'Reading list sync is currently unavailable':'Reading lists synced';})}}))
      }
      if(this.listSyncOwner && !this.listSyncSignedOut) {
        Button('Delete synced lists from account').id('reading-sync-delete-remote').onClick(() => AlertDialog.show({title:'Delete all reading lists from this account?',message:'This removes the server copies used by your other devices. Lists saved on this device are kept.',primaryButton:{value:'Cancel',action:()=>{}},secondaryButton:{value:'Delete',action:()=>this.action(async()=>{await Runtime.deleteRemoteLists();this.notice=Runtime.listSyncSkipped?'Reading list sync is currently unavailable':'Server reading lists removed';})}}))
      }
    }
    else if(this.screen==='Places remove lists'){
      Text('Remove from saved lists').fontSize(22)
      ForEach(this.placesLists,(list:ReadingList)=>{Row(){Checkbox().id('places-remove-list-'+list.id).select(this.placesRemoveIds.includes(list.id)).onChange((checked:boolean)=>{this.placesRemoveIds=this.placesRemoveIds.filter((id)=>id!==list.id);if(checked)this.placesRemoveIds=this.placesRemoveIds.concat([list.id]);});Text(list.title)}},(list:ReadingList)=>String(list.id))
      Button('Remove').id('places-remove-selected').enabled(this.placesRemoveIds.length>0).onClick(()=>this.action(async()=>{for(const id of this.placesRemoveIds)await Runtime.library.unsave(this.placesManagePage,id);await Runtime.reconcileOffline();this.screen='Places';this.notice='Article removed from selected lists';}))
      Button('Cancel').id('places-remove-cancel').onClick(()=>this.screen='Places')
    }
    else if (this.screen === 'Add selected to collection') {
      Text('Add articles to collection').fontSize(22)
      ForEach(this.lists,(list:ReadingList)=>{
        Button(list.title).id('saved-add-to-'+list.id).onClick(()=>this.action(()=>this.addSavedSelection(list.id)))
      },(list:ReadingList)=>String(list.id))
      TextInput({placeholder:'New collection name',text:this.listName}).id('saved-add-new-title').onChange((value:string)=>this.listName=value)
      TextInput({placeholder:'Description',text:this.listDescription}).id('saved-add-new-description').onChange((value:string)=>this.listDescription=value)
      Button('Create collection').id('saved-add-new-create').enabled(!!this.listName.trim()).onClick(()=>this.action(async()=>{
        if(Runtime.library.snapshot().lists.length>=MAX_READING_LISTS_LIMIT){this.selectedPages=[];this.screen='Saved';this.notice='Reading list limit reached';return;}
        await Runtime.library.createList(this.listName,this.listDescription);
        const created=Runtime.library.snapshot().lists.find((list:ReadingList)=>list.title===this.listName.trim());
        if(!created)throw new Error('List not found');await this.addSavedSelection(created.id);
      }))
      Button('Cancel').id('saved-add-cancel').onClick(()=>{this.selectedPages=[];this.screen='Saved';})
    }
    else if (this.screen === 'Transfer articles') {
      Text(this.transferMove?'Move articles to':'Copy articles to').fontSize(22)
      ForEach(this.lists.filter((list:ReadingList)=>list.id!==this.listId),(list:ReadingList)=>{
        Button(list.title).id('transfer-to-'+list.id).onClick(()=>this.action(async()=>{await Runtime.library.bulkPages(this.listId,this.selectedPages,list.id,this.transferMove);await Runtime.reconcileOffline();this.selectedPages=[];this.selectingPages=false;this.screen=this.transferReturn;this.notice=this.transferMove?'Articles moved':'Articles copied';}))
      },(list:ReadingList)=>String(list.id))
      Button('Cancel').id('transfer-cancel').onClick(()=>this.screen=this.transferReturn)
    }
    else if (this.screen === 'Saved') { this.listPage() }
    else if (this.screen === 'List') { this.listDetail() }
    else if (this.screen === 'New list' || this.screen === 'Edit list') { this.listForm() }
    else if (this.screen === 'History') {
      TextInput({placeholder:'Search history',text:this.historyQuery}).id('history-search').onChange((value:string)=>{this.historyQuery=value;this.selectedHistory=[];})
      Button('Clear history').id('history-clear').onClick(() => AlertDialog.show({ title: 'Clear browsing history?', message: 'This removes history from this device.', primaryButton: { value: 'Cancel', action: () => {} }, secondaryButton: { value: 'Clear', action: () => this.action(async () => {await Runtime.library.clearHistory();this.deletedHistory=[];this.selectedHistory=[];}) } }))
      if(this.selectedHistory.length){Button('Delete selected ('+this.selectedHistory.length+')').id('history-delete-selected').onClick(()=>this.action(async()=>{this.deletedHistory=await Runtime.library.removeHistory(this.selectedHistory);this.selectedHistory=[];}))}
      if(this.deletedHistory.length){Button('Undo history deletion').id('history-undo').onClick(()=>this.action(async()=>{await Runtime.library.restoreHistory(this.deletedHistory);this.deletedHistory=[];}))}
      if(!historyGroups(this.history,this.historyQuery).length){Text(this.historyQuery.trim()?'No matching history':'No browsing history').id('history-empty')}
      ForEach(historyGroups(this.history,this.historyQuery), (group: HistoryGroup) => {
        Text(group.label).id('history-day-'+group.key).fontSize(18)
        ForEach(group.entries,(item:HistoryPage)=>{
          Row(){
            Checkbox().id('history-select-'+item.page.language+'-'+item.page.title).select(this.selectedHistory.includes(pageKey(item.page))).onChange((checked:boolean)=>{const key=pageKey(item.page);this.selectedHistory=this.selectedHistory.filter((value:string)=>value!==key);if(checked)this.selectedHistory=this.selectedHistory.concat([key]);})
            Column(){
              Button(historyTitle(item.page)).id('article-' + item.page.language + '-' + item.page.title).width('100%').onClick(() => this.open(item.page,'',false,HistorySource.History))
              if(item.page.description){Text(item.page.description).fontSize(13)}
            }.layoutWeight(1)
            if(item.page.thumbnail){
              Image(item.page.thumbnail).id('history-thumbnail-'+item.page.language+'-'+item.page.title)
                .width(56).height(56).objectFit(ImageFit.Cover)
            }
          }
        },(item:HistoryPage)=>pageKey(item.page))
      }, (group: HistoryGroup) => group.key)
    } else if (this.screen === 'Save to list') {
      ForEach(this.lists, (list: ReadingList) => { Button(list.title).id('save-to-list-' + list.id).onClick(() => this.action(async () => { const document=this.saveTarget || this.document;if(document)await Runtime.save(document,list.id);this.saveTarget=null;this.screen=this.saveReturn;this.notice='Article saved'; })) }, (list: ReadingList) => String(list.id))
    } else if (this.screen === 'Contents') {
      Button('Introduction').id('reader-introduction').onClick(()=>{this.anchor='';Runtime.updateReadingPosition(0);this.readerOffset=0;this.screen='Article';})
      ForEach(this.contents, (title: string, index: number) => {
        Button(title).id('reader-section-' + index).onClick(() => {
          if (!this.document) return;
          const section = this.document.sections[index];
          if (!section) return;
          // Live PCS removed MenuItemType.referenceList; opening the native sheet from the
          // References/Notes TOC entry matches the Android ReferenceDialog / footer intent.
          if (sectionHasReferenceList(this.document.html, section.anchor)) {
            const references = pageReferences(this.document.html);
            if (references.length) {
              this.showReferences(references, 0, true);
              return;
            }
          }
          this.anchor = section.anchor;
          this.screen = 'Article';
        })
      })
    } else if (this.screen === 'Edit sections') {
      Button('Introduction').id('edit-section-0').onClick(() => this.action(async () => this.edit('0')))
      ForEach(this.editSections, (section:WikiSection) => {
        Button(htmlText(section.line)).id('edit-section-' + section.index).enabled(/^\d+$/.test(section.index)).onClick(() => this.action(async () => this.edit(section.index)))
      }, (section:WikiSection) => section.index)
    } else if (this.screen === 'Categories'||this.screen==='Category') {
      this.categoryView()
    } else if (this.screen === 'Languages') {
      ForEach(this.languages, (link: LanguageLink) => { Button(link.autonym || link.lang).onClick(() => { const page = emptyArticle(); page.language = link.lang; page.title = link.title; this.open(page,'',false,HistorySource.LanguageLink); }) }, (link: LanguageLink) => link.lang)
    } else if (this.screen === 'Discussion') {
      Text(this.talkTitle).id('talk-title').fontSize(22)
      Row({ space: 8 }) {
        Button('New topic').id('talk-new-topic').onClick(() => this.composeTalk(''))
        Button('Archives').id('talk-archives').onClick(() => this.action(async () => this.openTalkArchives()))
      }
      TextInput({ placeholder: 'Search topics and replies', text: this.talkQuery }).id('talk-search').onChange((value: string) => { this.talkQuery = value; this.talkVisible = talkTopics(this.talkItems, value, this.talkSort); })
      Select([{ value: 'Newest topics' }, { value: 'Oldest topics' }, { value: 'Title descending' }, { value: 'Title ascending' }, { value: 'Recently updated' }, { value: 'Least recently updated' }]).selected(this.talkSort).value(['Newest topics','Oldest topics','Title descending','Title ascending','Recently updated','Least recently updated'][this.talkSort]).onSelect((index: number) => this.action(async () => { await Runtime.library.talkSort(index); this.talkSort = index; this.talkVisible = talkTopics(this.talkItems, this.talkQuery, index); }))
      Text(this.talkVisible.length + ' topics').id('talk-count')
      if (!this.talkVisible.length) { Text(this.talkQuery ? 'No matching topics' : 'No discussion topics yet') }
      ForEach(this.talkVisible, (item: TalkItem, index: number) => {
        Column({ space: 4 }) {
          Button((talkText(item.html) || 'Page information') + ' · ' + talkReplies(item).length + ' replies').id('talk-topic-' + index).onClick(() => this.action(async () => { await this.markTalk(item, true); this.talkTopic = item; this.talkSubscriptionKnown = false; this.talkThread = [item].concat(talkReplies(item)); this.talkLoaded = false; this.screen = 'Talk thread'; }))
          Button(this.isTalkRead(item) ? 'Mark as unread' : 'Mark as read').id('talk-read-' + index).onClick(() => this.action(async () => this.markTalk(item, !this.isTalkRead(item))))
        }
      }, (item: TalkItem) => item.id)
    } else if (this.screen === 'Talk compose') {
      Text(this.talkCommentId ? 'Reply to discussion' : 'New discussion topic').fontSize(22)
      if (!this.talkCommentId) { TextInput({ text:this.talkSubject, placeholder:'Subject' }).id('talk-subject').onChange((value:string) => this.talkSubject = value) }
      TextArea({ text:this.talkMessage, placeholder:'Write your message' }).id('talk-message').height(280).onChange((value:string) => this.talkMessage = value)
      if (this.editCaptchaId) {
        Text('To help protect against automated spam, solve this CAPTCHA').id('talk-captcha-prompt')
        if (this.editCaptchaQuestion) { Text(this.editCaptchaQuestion + ' =').id('talk-captcha-question') }
        TextInput({ placeholder: 'CAPTCHA response', text: this.editCaptchaWord }).id('talk-captcha-response').onChange((value: string) => this.editCaptchaWord = value)
      }
      Button('Save draft').id('talk-save-draft').onClick(() => this.action(async () => { await this.keepTalkDraft(); this.notice = 'Discussion draft saved'; }))
      Button('Preview message').id('talk-preview').onClick(() => this.action(async () => this.preview(true)))
      Button('Saved messages').id('talk-templates').onClick(() => this.action(async () => { await this.keepTalkDraft(); this.screen = 'Talk templates'; }))
      Button('Publish').id('talk-publish').onClick(() => this.publishTalk())
    } else if (this.screen === 'Talk templates') {
      Text('Saved messages').fontSize(22)
      Button('New saved message').id('talk-template-new').onClick(() => { this.talkTemplateId = 0; this.talkTemplateSubject = this.talkSubject; this.talkTemplateMessage = this.talkMessage; this.screen = 'Talk template edit'; })
      Button('Example messages').id('talk-template-examples').onClick(() => { this.talkExamples = exampleTalkTemplates(this.current.language); this.screen = 'Talk examples'; })
      if (this.talkDeletedTemplates.length) {
        Button('Undo deletion').id('talk-template-undo').onClick(() => this.action(async () => { await Runtime.library.restoreTalkTemplates(this.talkDeletedTemplates); this.talkDeletedTemplates = []; }))
      }
      if (this.talkTemplates.length) {
        Row({ space:6 }) {
          Button(this.talkTemplateSelection.length === this.talkTemplates.length ? 'Clear selection' : 'Select all').id('talk-template-select-all').onClick(() => { this.talkTemplateSelection = this.talkTemplateSelection.length === this.talkTemplates.length ? [] : this.talkTemplates.map((item:TalkTemplate) => item.id); })
          Button('Delete selected (' + this.talkTemplateSelection.length + ')').id('talk-template-delete-selected').enabled(this.talkTemplateSelection.length > 0).onClick(() => this.deleteTalkTemplates(this.talkTemplateSelection.slice()))
        }
      }
      ForEach(this.talkTemplates, (item:TalkTemplate) => {
        Column({ space:6 }) {
          Row({ space:6 }) {
            Checkbox().id('talk-template-select-' + item.id).select(this.talkTemplateSelection.includes(item.id)).onChange((selected:boolean) => { this.talkTemplateSelection = this.talkTemplateSelection.filter((id:number) => id !== item.id); if (selected) this.talkTemplateSelection = this.talkTemplateSelection.concat([item.id]); })
            Text(item.subject).fontWeight(FontWeight.Bold).layoutWeight(1)
          }
          Button('Use message').id('talk-template-use-' + item.id).onClick(() => { this.talkSubject = item.subject; this.talkMessage = item.message; this.screen = 'Talk compose'; })
          Row({ space:6 }) {
            Button('Edit').id('talk-template-edit-' + item.id).onClick(() => { this.talkTemplateId = item.id; this.talkTemplateSubject = item.subject; this.talkTemplateMessage = item.message; this.screen = 'Talk template edit'; })
            Button('Up').id('talk-template-up-' + item.id).onClick(() => this.action(async () => Runtime.library.moveTalkTemplate(item.id, -1)))
            Button('Down').id('talk-template-down-' + item.id).onClick(() => this.action(async () => Runtime.library.moveTalkTemplate(item.id, 1)))
            Button('Delete').id('talk-template-delete-' + item.id).onClick(() => this.deleteTalkTemplates([item.id]))
          }
        }.width('100%').padding(10)
      }, (item:TalkTemplate) => String(item.id))
    } else if (this.screen === 'Talk examples') {
      Text('Example messages').fontSize(22)
      ForEach(this.talkExamples, (item:TalkTemplate, index:number) => {
        if (index === 0) { Text(item.message) }
        else {
          Column({ space:8 }) {
            Text(item.subject).fontWeight(FontWeight.Bold)
            Text(item.message)
            Button('Customize message').id('talk-example-' + index).onClick(() => { this.talkTemplateId = 0; this.talkTemplateSubject = item.subject; this.talkTemplateMessage = item.message; this.screen = 'Talk template edit'; })
          }.width('100%').padding(10)
        }
      }, (item:TalkTemplate) => item.title)
    } else if (this.screen === 'Talk template edit') {
      TextInput({ text:this.talkTemplateSubject, placeholder:'Subject' }).id('talk-template-subject').onChange((value:string) => this.talkTemplateSubject = value)
      TextArea({ text:this.talkTemplateMessage, placeholder:'Message' }).id('talk-template-message').height(280).onChange((value:string) => this.talkTemplateMessage = value)
      Button('Save message').id('talk-template-save').onClick(() => this.action(async () => { await Runtime.library.saveTalkTemplate(this.talkTemplateId, this.talkTemplateSubject, this.talkTemplateMessage); this.screen = 'Talk templates'; }))
    } else if (this.screen === 'Talk archives') {
      Button('Back to topics').onClick(() => this.screen = 'Discussion')
      Text('Archived discussions').id('talk-archive-title').fontSize(22)
      if (!this.talkArchives.length) { Text('No archived discussions found') }
      ForEach(this.talkArchives, (page: Article) => { Button(page.title).onClick(() => this.action(async () => this.loadTalk(page,this.discussionReturn))) }, (page:Article) => pageKey(page))
      if (this.talkArchiveNext !== null) { Button('More archives').onClick(() => this.action(async () => this.openTalkArchives(true))) }
    } else if (this.screen === 'Revisions') {
      Text('Article revision history').fontSize(22)
      Text(this.revisions.length + ' revisions loaded').id('revision-count')
      if (this.revisionContinue) { Button('Older revisions').id('revisions-more').onClick(() => this.action(async () => this.loadRevisions(true))) }
      ForEach(this.revisions, (revision: Revision) => {
        Column({ space: 6 }) {
          Text(revision.timestamp + ' · ' + revision.user + '\n' + revision.comment).padding(12)
          Button('View changes').id('revision-diff-' + revision.revid).onClick(() => this.action(async () => this.showDiff(revision)))
        }
      }, (revision: Revision) => String(revision.revid))
    } else if (this.screen === 'Diff') {
      Button('Back to ' + this.diffReturn.toLowerCase()).id('diff-back').onClick(() => this.screen = this.diffReturn)
      Text('Changes in revision ' + this.diffRevision).id('revision-diff-title').fontSize(20)
      if(this.diffContext){
        Text(this.diffContext.page.title).id('diff-page-title')
        Row({space:8}){
          Button('Previous edit').id('diff-previous').enabled(!this.busy&&this.diffFrom>0).onClick(()=>this.action(async()=>{await this.openDiff(this.diffContext!.page.language,this.diffFrom);}))
          Button('Next edit').id('diff-next').enabled(!this.busy&&this.diffContext!.latest>this.diffRevision).onClick(()=>this.action(async()=>{const page=this.diffContext!.page,id=await Runtime.api.nextRevision(page,this.diffRevision);await this.openDiff(page.language,id);}))
        }
        Button('Share changes').id('diff-share').onClick(()=>this.action(()=>Runtime.shareText(this.diffContext!.page.title,revisionUrl(this.diffContext!.page,this.diffRevision,this.diffFrom))))
        Button('Copy changes link').id('diff-copy').onClick(()=>this.action(async()=>{await Runtime.copyText(revisionUrl(this.diffContext!.page,this.diffRevision,this.diffFrom));this.diffActionNotice='Changes link copied';}))
        if(this.diffContext.revision.user&&!this.diffContext.revision.userhidden){
          Button('Contributor activity').id('diff-contributor').onClick(()=>this.action(async()=>{this.language=this.diffContext!.page.language;this.contributionUser=this.diffContext!.revision.user;this.screen='Contributions';await this.loadActivity();}))
          Button('Contributor discussion').id('diff-talk').onClick(()=>this.action(()=>this.loadTalk({language:this.diffContext!.page.language,title:'User talk:'+this.diffContext!.revision.user},'Diff')))
        }

        Text(this.diffContext.revision.user+' · '+this.diffContext.revision.timestamp).id('diff-author')
        Text(this.diffContext.revision.comment || '').id('diff-summary')
        if(!this.diffContext.user.anonymous){
          Button(this.diffContext.watched?'Unwatch article':'Watch article').id('diff-watch').enabled(!this.busy).onClick(()=>this.action(async()=>{const context=this.diffContext!;await Runtime.api.watch(context.page,context.watched);this.diffContext=await Runtime.api.revisionContext(context.page.language,context.revision.revid);}))
        }
        if(this.diffMayThank()){Button(this.diffThanked?'Thanked':'Thank').id('diff-thank').enabled(!this.busy&&!this.diffThanked).onClick(()=>this.confirmDiffAction('thank'))}
        if(this.diffMayUndo()){
          TextInput({text:this.diffComment,placeholder:'Reason for undo (optional)'}).id('diff-undo-summary').onChange((value:string)=>this.diffComment=value)
          Button('Undo edit').id('diff-undo').enabled(!this.busy).onClick(()=>this.confirmDiffAction('undo'))
        }
        if(this.diffMayRollback()){Button('Rollback').id('diff-rollback').enabled(!this.busy).onClick(()=>this.confirmDiffAction('rollback'))}
        if(this.diffActionNotice){Text(this.diffActionNotice).id('diff-action-notice')}
      }
      if (!this.diffItems.length) { Text('No content changes') }
      ForEach(this.diffItems, (item: DiffItem) => {
        Column({ space: 4 }) {
          Text((item.lineNumber > 0 ? 'Line ' + item.lineNumber + ' · ' : '') + (item.type === 4 ? 'Moved from' : item.type === 5 ? 'Moved to' : item.type === 1 ? 'Added' : item.type === 2 ? 'Removed' : 'Changed')).fontSize(12)
          Text() {
            ForEach(diffSegments(item), (segment: DiffSegment) => {
              Span(segment.text).fontColor(segment.kind === 'add' ? '#14866d' : segment.kind === 'remove' ? '#b32424' : '#202122')
                .fontWeight(segment.kind === 'context' ? FontWeight.Normal : FontWeight.Bold)
                .decoration({ type: segment.kind === 'remove' ? TextDecorationType.LineThrough : TextDecorationType.None })
            })
          }.fontSize(15).width('100%').copyOption(CopyOptions.LocalDevice)
        }.width('100%').padding(10)
      })
    } else if (this.screen === 'Tabs') {
      Button('New tab').onClick(() => { this.newTab = true; this.navigate('Search'); })
      ForEach(this.tabs, (tab: BrowserTab) => {
        Row() {
          Button(tab.position >= 0 ? tab.stack[tab.position].title : 'New tab').layoutWeight(1).onClick(async () => { await this.action(async () => Runtime.library.selectTab(tab.id)); const page = Runtime.library.currentPage(); if (page) await this.open(page); })
          Button('Close').onClick(() => this.action(async () => Runtime.library.closeTab(tab.id)))
        }
      }, (tab: BrowserTab) => String(tab.id))
    }
    else if (this.screen === 'Image') {
      Text(this.mediaTitle).id('gallery-title').fontSize(18)
      if (this.videoUrl) {
        Row({ space: 8 }) {
          Button('Seek -10s').id('gallery-video-seek-back').enabled(!this.busy).onClick(()=>this.action(async()=>{
            if(webVideo(this.videoUrl))await this.galleryWebController.runJavaScript(videoSeekScript(-10));
            else this.galleryVideoController.setCurrentTime(Math.max(0,(this.galleryVideoLoggedPosition||0)-10),SeekMode.Accurate);
          }))
          Button('Seek +10s').id('gallery-video-seek-forward').enabled(!this.busy).onClick(()=>this.action(async()=>{
            if(webVideo(this.videoUrl))await this.galleryWebController.runJavaScript(videoSeekScript(10));
            else this.galleryVideoController.setCurrentTime((this.galleryVideoLoggedPosition||0)+10,SeekMode.Accurate);
          }))
          Button(this.galleryVideoFullscreen?'Exit fullscreen':'Fullscreen').id('gallery-video-fullscreen').enabled(!this.busy).onClick(()=>this.action(async()=>{
            this.galleryVideoFullscreen=!this.galleryVideoFullscreen;
            if(webVideo(this.videoUrl)){
              try{await this.galleryWebController.runJavaScript(videoToggleFullscreenScript());}catch(error){console.warn('Gallery fullscreen: '+(error as Error).message);}
            }
          }))
          if(webVideo(this.videoUrl) && (this.mediaDetails?.timedText?.length || 0) > 0){
            Button(this.galleryCaptionsOn?'Captions on':'Captions off').id('gallery-video-captions').enabled(!this.busy).onClick(()=>this.action(async()=>{
              this.galleryCaptionsOn=!this.galleryCaptionsOn;
              try{await this.galleryWebController.runJavaScript(videoCaptionsToggleScript(this.galleryCaptionsOn));}catch(error){console.warn('Gallery captions: '+(error as Error).message);}
            }))
          }
        }
        if(webVideo(this.videoUrl)){
          Web({src:'about:blank',controller:this.galleryWebController}).id('gallery-video').width('100%').height(this.galleryVideoFullscreen?'100%':300)
            .javaScriptAccess(true).fileAccess(false).domStorageAccess(false).mediaPlayGestureAccess(false)
            .javaScriptProxy({object:this.galleryMediaBridge,name:'WikipediaMediaBridge',methodList:['postMessage'],controller:this.galleryWebController})
            .onPageEnd(()=>{if(!this.galleryWebLoaded){this.galleryWebLoaded=true;this.galleryWebController.loadData(videoHtml(this.videoUrl,this.galleryVersion,this.mediaDetails?.timedText || [],this.current.language || 'en',this.galleryCaptionsOn),'text/html','UTF-8','https://wikipedia-media.local/');}})
            .onLoadIntercept((event)=>{if(!event)return true;const url=event.data.getRequestUrl();return url!=='about:blank' && url!=='https://wikipedia-media.local/' && !url.startsWith('data:text/html') && !/[?&]action=timedtext(?:&|$)/.test(url);})
        }else{
        Video({ src: this.videoUrl,controller:this.galleryVideoController }).id('gallery-video').controls(true).autoPlay(true).width('100%').height(this.galleryVideoFullscreen?'100%':300)
          .onStart(()=>console.info('Wikipedia gallery video state=playing'))
          .onPause(()=>console.info('Wikipedia gallery video state=paused'))
          .onFinish(()=>console.info('Wikipedia gallery video state=completed'))
          .onUpdate((event)=>{if(event && event.time>=this.galleryVideoLoggedPosition+2){this.galleryVideoLoggedPosition=event.time;console.info('Wikipedia gallery video position='+event.time);}})
          .onError((error:BusinessError) => { console.error('Wikipedia gallery video error='+error.code+' '+error.message);this.videoUrl = ''; this.galleryVideoFullscreen=false; this.error = 'This video could not be played. Open its file description to view available formats.'; })
        }
      } else {
      Stack() {
        Image(this.imageSource()).id('gallery-image').objectFit(ImageFit.Contain).width('100%').height(300).scale({ x: this.imageScale, y: this.imageScale }).translate({ x: this.imageOffsetX, y: this.imageOffsetY })
      }.width('100%').height(300).clip(true).gesture(GestureGroup(GestureMode.Parallel,
        PinchGesture().onActionStart(() => { this.gestureScale = this.imageScale; }).onActionUpdate((event) => { this.imageScale = Math.max(1, Math.min(8, this.gestureScale * event.scale)); }),
        PanGesture().onActionStart(() => { this.gestureX = this.imageOffsetX; this.gestureY = this.imageOffsetY; }).onActionUpdate((event) => { if (this.imageScale > 1) { this.imageOffsetX = this.gestureX + event.offsetX; this.imageOffsetY = this.gestureY + event.offsetY; } })
      ))
      }
      if (this.mediaDetails && this.mediaIndex >= 0 && this.mediaItems[this.mediaIndex].type === 'video' && !this.videoUrl) {
        Button('Play video').id('gallery-play-video').onClick(() => { if (this.mediaDetails) this.videoUrl = mediaVideo(this.mediaDetails); })
      }
      Row({ space: 8 }) {
        Button('Previous').id('gallery-previous').enabled(this.mediaItems.length > 1).onClick(() => this.nextImage(-1))
        Text((this.mediaIndex >= 0 ? this.mediaIndex + 1 : 1) + ' / ' + Math.max(1, this.mediaItems.length)).id('gallery-position')
        Button('Next').id('gallery-next').enabled(this.mediaItems.length > 1).onClick(() => this.nextImage(1))
      }
      Text(this.mediaCaption).id('gallery-caption')
      if (this.mediaDetails) {
        Text(this.mediaDetails.description).id('gallery-description')
        Text(this.mediaDetails.artist + '\n' + this.mediaDetails.credit).id('gallery-attribution')
        Text(this.mediaDetails.license).id('gallery-license')
        Text(this.mediaDetails.width + ' × ' + this.mediaDetails.height)
        if (this.mediaDetails.licenseUrl) { Button('License terms').id('gallery-license-link').onClick(() => this.action(async () => { if (this.mediaDetails) await Runtime.external(this.mediaDetails.licenseUrl); })) }
        Button('Share image').id('gallery-share-image').onClick(()=>this.action(async()=>Runtime.shareImage(this.imageUrl,this.mediaTitle,this.mediaDetails?.descriptionUrl || articleUrl(this.current))))
        Button('Save media file').id('gallery-save-file').enabled(!this.busy).onClick(()=>this.action(async()=>{if(this.mediaDetails){this.notice=await Runtime.saveMedia(this.mediaDetails,this.mediaTitle);if(this.notice==='Media download started')this.screen='Media downloads';}}))
        if (commonsCaptionEditable(this.mediaTitle,this.mediaDetails.descriptionUrl||'')) { Button('Edit caption').id('gallery-caption-edit').onClick(() => this.action(() => this.editCaption())) }
        if (this.mediaDetails.descriptionUrl) { Button('File description').id('gallery-description-link').onClick(() => this.action(async () => { if (this.mediaDetails) await Runtime.external(this.mediaDetails.descriptionUrl); })) }
      }
    }
    else if(this.screen==='Media downloads'){
      Text('Media downloads').fontSize(22)
      if(this.mediaDownloadError){Text(this.mediaDownloadError).id('media-download-error').fontColor('#b32424')}
      Text('Downloads continue in the background. Save a completed file to a folder of your choice.').fontSize(13)
      if(!this.mediaDownloads.length){Text('No media downloads')}
      ForEach(this.mediaDownloads,(job:MediaJobView)=>{
        MediaDownloadRow({job:job,onSave:(id:string)=>this.action(async()=>{this.notice=await Runtime.mediaDownloads.save(id)?'Media file saved':'Media save cancelled';}),onControl:(id:string,action:string)=>this.action(async()=>{if(action==='retry')await Runtime.mediaDownloads.retry(id);else await Runtime.mediaDownloads.control(id,action);})})
      },(job:MediaJobView)=>job.id)
    }
    else if (this.screen === 'Downloads') {
      Text('Offline downloads').fontSize(22)
      if(this.backgroundDownloadError){Text('Background download: '+this.backgroundDownloadError).id('download-background-error')}
      Text('Storage used: ' + (Runtime.offline.usedBytes() / 1024 / 1024).toFixed(1) + ' MiB')
      Text('Articles, reader styles, scripts and images. Streaming audio and video require a connection.').fontSize(13)
      if (Runtime.offline.lastError) { Text(Runtime.offline.lastError).fontColor('#b32424') }
      ForEach(this.preparingDownloads,(intent:SavedDownloadIntent)=>{
        Column({space:6}){
          Text(intent.page.title).fontSize(18)
          Text(intent.error?'Waiting to retry article preparation':'Preparing article for offline reading').id('download-preparing-'+intent.page.title)
          if(intent.error){Text(intent.error).fontColor('#b32424')}
          Row({space:8}){
            if(intent.error){Button('Retry').id('download-intent-retry-'+intent.page.title).onClick(()=>this.action(()=>this.confirmMobileDownload((allowMetered:boolean)=>Runtime.retrySavedDownload(intent.page,allowMetered))))}
            Button('Remove download').id('download-intent-remove-'+intent.page.title).onClick(()=>this.action(async()=>Runtime.removeDownload(intent.page)))
          }
        }.padding(12).width('100%')
      },(intent:SavedDownloadIntent)=>intent.key+':'+intent.generation+':'+intent.error)
      ForEach(this.downloads, (job: OfflineJob) => {
        Column({ space: 6 }) {
          Text(job.document.page.title).fontSize(18)
          Text(job.status + ' · ' + job.resources.filter((r) => r.record !== null).length + ' / ' + job.resources.length).id('download-status-' + job.document.page.title)
          if (job.error) { Text(job.error).fontColor('#b32424') }
          Row({ space: 8 }) {
            if (job.status === 'queued' || job.status === 'downloading' || job.status === 'waiting' || (job.nextAttempt || 0) > 0) { Button('Cancel').id('download-cancel-' + job.document.page.title).onClick(() => this.action(async () => Runtime.offline.cancel(job.key))) }
            if (job.status === 'failed' || job.status === 'cancelled') { Button('Retry').id('download-retry-' + job.document.page.title).onClick(() => this.action(()=>this.confirmMobileDownload((allowMetered:boolean)=>Runtime.requestSelectedOffline([job.key],allowMetered)))) }
            if (job.status === 'ready') { Button('Read offline').id('download-read-' + job.document.page.title).onClick(() => this.open(job.document.page)) }
          }
          Row({ space: 8 }) {
            Button('Update').id('download-update-' + job.document.page.title).onClick(() => this.action(()=>this.confirmMobileDownload((allowMetered:boolean)=>Runtime.download(job.document.page,allowMetered))))
            Button('Remove download').id('download-remove-' + job.document.page.title).onClick(() => this.action(async () => Runtime.removeDownload(job.document.page)))
          }
        }.padding(12).width('100%')
      }, (job: OfflineJob) => job.key + ':' + job.status + ':' + job.resources.filter((r) => r.record !== null).length + ':' + job.error)
    }
    else if (this.screen === 'Link preview') {
      Text(this.linkSummary?htmlText(this.linkSummary.displayTitle):this.linkPage.title).id('link-preview-title').fontSize(24)
      if(this.linkSummary){
        if(this.linkSummary.thumbnail){Image(this.linkPreviewImage()).id('link-preview-image').width('100%').height(180).objectFit(ImageFit.Contain)}
        Text(this.linkSummary.description).id('link-preview-description')
        Text(this.linkSummary.extract).id('link-preview-extract').copyOption(CopyOptions.LocalDevice)
        Button('Continue to article').id('link-preview-read').onClick(()=>this.open(this.linkPage,this.linkAnchor,false,this.previewHistorySource))
        Button('Open in new tab').id('link-preview-new-tab').onClick(()=>{if(this.linkReturn==='Places'){this.action(async()=>{await Runtime.library.backgroundTab(this.linkPage);this.linkVersion++;this.screen='Places';this.notice='Article opened in a background tab';});}else{this.newTab=true;this.open(this.linkPage,this.linkAnchor,false,this.previewHistorySource);}})
        Button('Save').id('link-preview-save').onClick(()=>this.action(async()=>this.savePreview()))
        Button('Share').id('link-preview-share').onClick(()=>this.action(async()=>Runtime.shareArticle(this.linkPage)))
      }else if(!this.busy){Button('Retry preview').id('link-preview-retry').onClick(()=>this.action(async()=>this.showLinkPreview(this.linkPage,this.linkAnchor,this.previewHistorySource)))}
      Button(this.linkReturn==='Category'?'Back to category':this.linkReturn==='Places'?'Back to places':'Back to article').id('link-preview-back').onClick(()=>{this.linkVersion++;this.screen=this.linkReturn;})
    }
    else if (this.screen === 'Share article') {
      Text(this.current.title).fontSize(24)
      Text(quotedArticle(this.current,this.selectedQuote)).id('share-preview').copyOption(CopyOptions.LocalDevice)
      Button('Copy link').id('share-copy-link').onClick(()=>this.action(async()=>{await Runtime.copyText(articleUrl(this.current));this.notice='Link copied';}))
      if(this.selectedQuote){Button('Copy quote').id('share-copy-quote').onClick(()=>this.action(async()=>{await Runtime.copyText(quotedArticle(this.current,this.selectedQuote));this.notice='Quote and source copied';}))}
      Button('Share to app').id('share-open-system').onClick(()=>this.action(async()=>Runtime.shareArticle(this.current,this.selectedQuote)))
      Button('Back to article').id('share-back').onClick(()=>this.screen='Article')
    }
    else if (this.screen === 'Definition') {
      Text(this.definitionTerm).id('definition-term').fontSize(24)
      ForEach(this.definitionItems,(usage:DefinitionUsage)=>{
        Text(usage.partOfSpeech).fontWeight(FontWeight.Bold)
        ForEach(usage.definitions,(item:Definition,index:number)=>{
          Text(){
            Span(String(index+1)+'. ')
            ForEach(item.spans || [],(span:DefinitionSpan)=>{
              Span(span.text).fontColor(span.term?palette(this.effectiveTheme()).link:palette(this.effectiveTheme()).primary).fontWeight(span.bold?FontWeight.Bold:FontWeight.Normal)
                .fontStyle(span.italic?FontStyle.Italic:FontStyle.Normal).onClick(()=>{if(span.term)this.defineTerm(span.term);})
            })
          }.copyOption(CopyOptions.LocalDevice)
          ForEach(item.exampleSpans || [],(example:DefinitionSpan[])=>{
            Text(){ForEach(example,(span:DefinitionSpan)=>{
              Span(span.text).fontColor(span.term?palette(this.effectiveTheme()).link:palette(this.effectiveTheme()).secondary).fontWeight(span.bold?FontWeight.Bold:FontWeight.Normal)
                .fontStyle(FontStyle.Italic).onClick(()=>{if(span.term)this.defineTerm(span.term);})
            })}.copyOption(CopyOptions.LocalDevice)
          })
        })
      })
      Text('Definitions from Wiktionary · CC BY-SA').fontSize(12)
      Button('View on Wiktionary').id('definition-source').onClick(()=>this.action(async()=>Runtime.external('https://en.wiktionary.org/wiki/'+encodeURIComponent(this.definitionTerm.replace(/ /g,'_')))))
      Button('Back to article').id('definition-back').onClick(()=>this.screen='Article')
    }
    else if (this.screen === 'References') {
      Row({ space: 12 }) {
        Button('Back to article').id('reference-sheet-back').onClick(() => this.screen = 'Article')
        Text(this.referenceListMode ? 'References' : 'Reference').id('reference-sheet-title').fontSize(24)
      }.width('100%')
      if (this.referenceListMode) {
        Text(String(this.referenceItems.length) + ' citations').id('reference-sheet-count')
        ForEach(this.referenceItems, (item: PageReference, index: number) => {
          Column({ space: 4 }) {
            Text(referenceLabel(item, index)).id('reference-item-label-' + index).fontWeight(FontWeight.Bold)
            Text(referenceBody(item)).id('reference-item-body-' + index).copyOption(CopyOptions.LocalDevice)
          }.width('100%').padding(12).alignItems(HorizontalAlign.Start)
          .id('reference-item-' + index)
          .onClick(() => { this.referenceListMode = false; this.referenceIndex = index; })
        }, (item: PageReference, index: number) => (item.id || item.text || String(index)) + ':' + index)
      } else if (this.referenceItems.length) {
        Text(referenceLabel(this.referenceItems[this.referenceIndex], this.referenceIndex) + ' (' + String(this.referenceIndex + 1) + '/' + String(this.referenceItems.length) + ')')
          .id('reference-current-label').fontWeight(FontWeight.Bold)
        Text(referenceBody(this.referenceItems[this.referenceIndex])).id('reference-current-body').copyOption(CopyOptions.LocalDevice)
        if (this.referenceItems.length > 1) {
          Row({ space: 8 }) {
            Button('Previous').id('reference-previous').onClick(() => {
              this.referenceIndex = (this.referenceIndex + this.referenceItems.length - 1) % this.referenceItems.length;
            })
            Button('Next').id('reference-next').onClick(() => {
              this.referenceIndex = (this.referenceIndex + 1) % this.referenceItems.length;
            })
          }
        }
      }
    }
    else if (this.screen === 'Page issues') {
      Row({ space: 12 }) {
        Button('Back to article').id('page-issues-back').onClick(() => this.screen = 'Article')
        Text('Page issues').id('page-issues-title').fontSize(24)
      }.width('100%')
      Text(String(this.pageIssueItems.length) + ' notices').id('page-issues-count')
      ForEach(this.pageIssueItems, (item: PageIssue, index: number) => {
        Text(pageIssueBody(item)).id('page-issue-item-' + index).copyOption(CopyOptions.LocalDevice)
          .width('100%').padding(12)
      }, (item: PageIssue, index: number) => item.text + ':' + index)
    }
    else if (this.screen === 'Onboarding languages') { this.introductionLanguages() }
    else if (this.screen === 'Settings') { this.settingsPage() }
    else if (this.screen === 'Reading challenge') {
      Text('Reading Challenge').fontSize(24)
      Text('r/50585 FormExtension widget-host · Glance stand-in').fontSize(12).fontColor(palette(this.effectiveTheme()).secondary)
      Text(this.challengeLabel).id('challenge-label').fontSize(16)
      Text('State: '+this.challengeName).id('challenge-state')
      Text('Streak: '+this.challengeStreak+' / 25').id('challenge-streak')
      Text('Widget: '+this.challengeWidget).id('challenge-widget')
      Text('Form: '+this.challengeFormCombination+' · '+this.challengeFormLayout+'/'+this.challengeFormSize).id('challenge-form-binding')
      Text('CTA: '+this.challengeFormCta).id('challenge-form-cta')
      Text('Host forms: '+String(this.challengeHostForms)+(this.challengeHostInstalled?' · installed':' · not installed')).id('challenge-host-forms')
      if (this.challengeShowOnboarding) {
        Text('Onboarding available').id('challenge-onboarding-flag')
        Button('Dismiss onboarding').id('challenge-onboarding-dismiss').onClick(()=>this.action(async()=>{
          await Runtime.challengeMarkOnboardingShown();
          this.applyChallengeState();
        }))
      }
      if (this.challengeShowInstall) {
        Text('Install prompt available').id('challenge-install-flag')
        Button('Open widget manager').id('challenge-install-open').onClick(()=>this.action(async()=>{
          await Runtime.challengeMarkInstallPromptShown();
          Runtime.manageWidgets(false, true);
          this.applyChallengeState();
        }))
      }
      if(this.challengeName==='not_enrolled'){
        Button('Join challenge').id('challenge-enroll').onClick(()=>this.action(async()=>{await Runtime.challengeEnroll();this.applyChallengeState();}))
      }
      Button('Refresh challenge').id('challenge-refresh').onClick(()=>this.action(async()=>this.refreshChallenge()))
      Button('Manage Reading Challenge widget').id('manage-challenge-widget').onClick(()=>this.action(async()=>Runtime.manageWidgets(false, true)))
    }
    else if (this.screen === 'Year in review') {
      Text('Year in Review').fontSize(24).id('yir-title')
      if (Runtime.yearInReview2026Enabled()) {
        Text('Year in Review 2026 (r/50614)').id('yir-2026-badge').fontSize(12)
      }
      if (this.yirPhase === 'loading') { Text('Loading Year in Review…').id('yir-phase') }
      if (this.yirPhase === 'error') {
        Text(this.yirError || 'Load failed').id('yir-error')
        Button('Try again').id('yir-retry').onClick(()=>this.action(async()=>this.refreshYearInReview()))
      }
      if (this.yirDonateToolbar) {
        Button('Donate').id('yir-donate-toolbar').onClick(() => this.action(async () => Runtime.openYearInReviewDonation()))
      }
      if (this.yirPhase === 'success') { Text('Slide '+this.yirIndicator).id('yir-indicator') }
      Column({ space: 8 }) {
        if (this.yirMap && this.yirMap.pages.length) {
          YearInReviewMap({ data: this.yirMap, dark: darkTheme(this.effectiveTheme()), images: this.loadImages,
            onRendered: (): void => { this.yirMapRendered = true; } })
        }
        Text(this.yirHeadline).id('yir-headline').fontSize(18).width('100%')
          .textAlign(this.yirMap ? TextAlign.Start : TextAlign.Center)
        Text(this.yirBody).id('yir-body')
        ForEach(this.yirItems, (item: string, index: number) => {
          Text(item).id('yir-item-'+index)
        }, (item: string, index: number) => item+':'+index)
      }.id('yir-share-slide').width('100%').backgroundColor(palette(this.effectiveTheme()).background)
      if (this.yirMap && this.yirMap.pages.length) {
        Button('About this map').id('yir-geo-info').onClick(() => {
          Runtime.external('https://www.mediawiki.org/wiki/Special:MyLanguage/Wikimedia_Apps/Team/Wikipedia_Year_in_Review/Frequently_Asked_Questions#Frequently_asked_questions');
        })
      }
      if (this.yirAllowDonate) {
        Button('Donate').id('yir-reward-donate').onClick(() => this.action(async () => Runtime.openYearInReviewDonation()))
      }
      if (this.yirPhase === 'success') {
        Row({ space: 8 }) {
          Button('Previous').id('yir-prev').enabled(!this.yirSharing).onClick(()=>{Runtime.yearInReviewPrev();this.applyYirState();})
          Button('Next').id('yir-next').enabled(!this.yirSharing).onClick(()=>{Runtime.yearInReviewNext();this.applyYirState();})
          Button('Share').id('yir-share').enabled(!this.yirSharing && (!this.yirMap || this.yirMapRendered))
            .onClick(()=>this.action(async()=>this.shareYearInReview()))
        }
      }
    }
    else if (this.screen === 'Feed interests') {
      Text('Personalization').fontSize(24).id('personalization-title')
      Text('Compose-parity chrome · PersonalizationPage / OnboardingBottomBar / SelectionBottomBar · not pixel parity')
        .fontSize(12).fontColor(palette(this.effectiveTheme()).secondary)
      Text('Page: '+this.personalizationPage).id('personalization-page')
      Text('Mode: '+(this.personalizationInterestsOnly ? 'interests_only' : 'full_flow')).id('personalization-mode')
      Text('Action: '+this.personalizationActionSource).id('personalization-action-source')
      Text('Phase: '+this.interestCuriosityPhase).id('interest-curiosity-phase')
      Text('Selected: '+String(this.interestSelectedCount)).id('interest-selected-count')
      Text('Articles: '+this.interestArticlesKind).id('interest-articles-kind')
      if (this.interestUpdated) { Text('Interests updated · For you cache cleared').id('interest-updated') }
      if (this.personalizationBuilding || this.interestCuriosityPhase === 'building') {
        Text(this.interestBuildingLabel || 'Building your feed…').id('interest-building-label').fontSize(18)
        Text('Building elapsed: '+String(this.personalizationBuildingElapsed)+'ms').id('personalization-building-elapsed')
        Button('Tick building 2000ms').id('interest-building-advance').onClick(() => this.action(async () => {
          this.clearPersonalizationBuildingTimer();
          Runtime.personalizationTickBuilding(2000);
          let phase = this.interestCuriosityPhase;
          for (let step = 0; step < 5 && phase !== 'ready'; step += 1) {
            phase = (await Runtime.interestAdvanceBuilding()).phase;
          }
          this.applyInterestState();
          await this.refreshHomeSurface();
          this.screen = 'Home';
        }))
      } else if (this.interestCuriosityPhase === 'ready' || this.personalizationBuildingFinished) {
        Text('Feed ready').id('interest-building-ready')
        Button('Open Home feed').id('interest-open-home').onClick(() => this.action(async () => {
          this.clearPersonalizationBuildingTimer();
          await this.refreshHomeSurface();
          this.screen = 'Home';
        }))
      } else if (this.personalizationPage === 'CURIOSITY') {
        Text(this.personalizationCuriosityTitle).fontSize(22).id('interest-curiosity-title')
        Text(this.personalizationCuriosityBody).id('personalization-curiosity-body')
      } else if (this.personalizationPage === 'HOME_PREFERENCE') {
        Text('Home feed preference').fontSize(20).id('personalization-home-pref-title')
        Text('Community: '+this.personalizationHomeCommunityKind).id('personalization-home-community-kind')
        Text('Personalized: '+this.personalizationHomePersonalizedKind).id('personalization-home-personalized-kind')
        Button('Prefer Community').id('personalization-home-community')
          .onClick(() => { Runtime.personalizationSetHomePreference('COMMUNITY'); this.applyPersonalizationChrome(); })
        Button('Prefer For you').id('personalization-home-personalized')
          .onClick(() => { Runtime.personalizationSetHomePreference('PERSONALIZED'); this.applyPersonalizationChrome(); })
        Text('Selected preference: '+this.personalizationHomePref).id('personalization-home-pref-value')
      } else {
        Text('Select interests').fontSize(20).id('interest-selection-title')
        Button('Reload initial articles').id('interest-reload').onClick(() => this.action(async () => {
          await Runtime.interestLoadInitial();
          this.applyInterestState();
        }))
        if (this.personalizationShowDeselect) {
          Text(this.personalizationSelectionLabel).id('personalization-selection-label')
          Button('Deselect all').id('interest-deselect-all').onClick(() => this.action(async () => {
            await Runtime.interestDeselectAll();
            this.applyInterestState();
            this.applyHomeFeedState();
          }))
        } else {
          Text(this.personalizationMinimumHint).id('personalization-minimum-hint')
        }
        // Legacy continue id kept for Round-13 native smoke compatibility.
        Button('Continue').id('interest-curiosity-continue').enabled(this.interestCanContinue)
          .onClick(() => this.action(async () => { await this.personalizationNextStep(); }))
        Text('Topics').fontSize(18).id('interest-topics-heading')
        ForEach(this.interestTopics.slice(0, 12), (row: OnboardingTopic) => {
          Row({ space: 8 }) {
            Text(row.topic.label).layoutWeight(1).id('interest-topic-label-' + row.topic.topicId)
            Toggle({ type: ToggleType.Switch, isOn: row.isSelected }).id('interest-topic-' + row.topic.topicId)
              .onChange((value: boolean) => this.action(async () => {
                if (value === row.isSelected) return;
                await Runtime.interestToggleTopic(row.topic.topicId, []);
                this.applyInterestState();
                this.applyHomeFeedState();
              }))
          }.width('100%')
        }, (row: OnboardingTopic) => row.topic.topicId + ':' + (row.isSelected ? '1' : '0'))
        Text('Articles').fontSize(18).id('interest-articles-heading')
        ForEach(this.interestArticles.slice(0, 12), (page: InterestPageTitle) => {
          Row({ space: 8 }) {
            Text((this.interestArticleSelected(page) ? '✓ ' : '') + page.displayTitle)
              .layoutWeight(1).id('interest-article-' + page.apiTitle)
            Button(this.interestArticleSelected(page) ? 'Unselect' : 'Select')
              .id('interest-article-toggle-' + page.apiTitle)
              .onClick(() => this.action(async () => {
                await Runtime.interestToggleArticle(page);
                this.applyInterestState();
                this.applyHomeFeedState();
              }))
          }.width('100%')
        }, (page: InterestPageTitle) => page.lang + ':' + page.apiTitle)
      }
      if (!(this.personalizationBuilding || this.interestCuriosityPhase === 'building' || this.interestCuriosityPhase === 'ready' || this.personalizationBuildingFinished)) {
        Row({ space: 8 }) {
          if (this.personalizationShowSkip) {
            Button('Skip').id('interest-curiosity-skip').onClick(() => this.action(async () => {
              this.clearPersonalizationBuildingTimer();
              Runtime.personalizationSkip();
              await Runtime.interestResetCuriosity();
              this.applyPersonalizationChrome();
              this.screen = 'Explore';
            }))
          }
          if (this.personalizationShowIndicator) {
            Text(this.personalizationIndicator).id('personalization-page-indicator')
          }
          Button(this.personalizationNextLabel).id('personalization-next')
            .onClick(() => this.action(async () => { await this.personalizationNextStep(); }))
        }.width('100%')
      }
    }
    else if (this.screen === 'Article topics') {
      Text('Article topics').fontSize(24)
      Text('r/50585→r/50603 app/topics · PCS pcs:topics ingest · not Room/interest UI parity').fontSize(12).fontColor(palette(this.effectiveTheme()).secondary)
      Text('Catalog: '+this.topicCatalog.length).id('topics-catalog-count')
      TextInput({ placeholder: 'queryTopicId or taxonId', text: this.topicQueryLookup }).id('topics-lookup-input')
        .onChange((value: string) => { this.topicQueryLookup = value; })
      Button('Lookup topic').id('topics-lookup').onClick(() => {
        const byQuery = Runtime.articleTopicForQuery(this.topicQueryLookup);
        const byTaxon = Runtime.articleTopicForTaxon(this.topicQueryLookup);
        const hit = byQuery || byTaxon || Runtime.articleTopic(this.topicQueryLookup);
        this.topicLookupResult = hit
          ? (hit.topicId + ' → ' + hit.queryTopicId + ' · taxons ' + hit.taxonIds.length)
          : 'not found';
      })
      if (this.topicLookupResult) { Text(this.topicLookupResult).id('topics-lookup-result') }
      Button('Ingest PCS topics from open article').id('topics-ingest-pcs').onClick(() => this.action(async () => {
        if (!this.document || !this.document.html) {
          this.topicLookupResult = 'open an article first';
          return;
        }
        const rows = await Runtime.ingestDocumentTopics(this.document);
        const mapped = Runtime.mappedTopicIdsFromHtml(this.document.html);
        this.topicLookupResult = 'pcs ingest ' + rows.length + ' taxons · mapped ' + mapped.map((row: TopicScore) => row.topic).join(',');
        this.topicTopStats = await Runtime.topTopicsByArticleCount(0, Date.now(), 5);
      }))
      Button('Seed demo page topics').id('topics-seed').onClick(() => this.action(async () => {
        const adaScores: TopicScore[] = [
          topicScore('biography', 0.9),
          topicScore('mathematics', 0.7),
          topicScore('computers-and-internet', 0.6)
        ];
        const babbageScores: TopicScore[] = [
          topicScore('biography', 0.8),
          topicScore('computers-and-internet', 0.75)
        ];
        await Runtime.upsertPageTopics(pageTopicEntry('en', '0', 'Ada_Lovelace'), adaScores);
        await Runtime.upsertPageTopics(pageTopicEntry('en', '0', 'Charles_Babbage'), babbageScores);
        const now = Date.now();
        this.topicTopStats = await Runtime.topTopicsByArticleCount(0, now, 5);
      }))
      Button('Refresh top topics').id('topics-refresh-top').onClick(() => this.action(async () => {
        this.topicTopStats = await Runtime.topTopicsByArticleCount(0, Date.now(), 5);
      }))
      Text('Top by article count').fontSize(18).id('topics-top-heading')
      ForEach(this.topicTopStats, (stat: TopicReadStats) => {
        Text(stat.topic + ': ' + stat.articleCount + ' articles / ' + stat.timeSpentSec + 's')
          .id('topics-stat-' + stat.topic)
      }, (stat: TopicReadStats) => stat.topic)
      Text('Sample catalog').fontSize(18)
      ForEach(this.topicCatalog.slice(0, 8), (topic: ArticleTopic) => {
        Text(topic.label + ' (' + topic.topicId + ' → ' + topic.queryTopicId + ')')
          .id('topics-item-' + topic.topicId)
      }, (topic: ArticleTopic) => topic.topicId)
    }
    else if (this.screen === 'Home') {
      Text('Home').fontSize(24)
      Text('r/50590 app/feed dual-tab · multi-age AggregatedFeed · not full Compose HomeScreen parity').fontSize(12).fontColor(palette(this.effectiveTheme()).secondary)
      Text('Preference: '+this.homeFeedPreference).id('home-surface-preference')
      Text('Selected tab: '+this.homeFeedTab).id('home-surface-tab')
      Row({space:8}){
        Button('Community tab').id('home-tab-community').onClick(()=>this.action(async()=>{await Runtime.homeFeedSelectTab('COMMUNITY');this.applyHomeFeedState();}))
        Button('For you tab').id('home-tab-for-you').onClick(()=>this.action(async()=>{await Runtime.homeFeedSelectTab('FOR_YOU');this.applyHomeFeedState();}))
      }
      Button('Refresh Home').id('home-surface-refresh').onClick(()=>this.action(async()=>{await this.refreshHomeSurface();}))
      Button('Load multi-age Community').id('home-multi-age-load').onClick(()=>this.action(async()=>{await this.loadHomeMultiAge();}))
      if(this.homeFeedTab==='COMMUNITY'){
        Text('Community').fontSize(18).id('home-community-heading')
        Text('Day sections: '+this.homeMultiAgeCount).id('home-multi-age-count').fontSize(12).fontColor(palette(this.effectiveTheme()).secondary)
        Text('Module containers: '+this.homeCommunityGroups.length).id('home-community-container-count').fontSize(12).fontColor(palette(this.effectiveTheme()).secondary)
        if(this.homeCommunityEmpty){Text('Empty: '+this.homeCommunityEmpty).id('home-community-empty')}
        if(this.homeDaySections.length>0){
          // Compact age strip keeps day-section IDs in the first viewport for native smoke
          // (detail columns below can push ages 1..n off-screen / out of uitest dumps).
          Column({space:4}){
            ForEach(this.homeDaySections,(section:HomeScreenDaySection)=>{
              Text(section.dayLabel+' · age '+section.age+' · '+section.groups.length+' modules')
                .id('home-day-section-'+section.age).fontSize(14).fontWeight(FontWeight.Medium)
            },(section:HomeScreenDaySection)=>'day-strip-'+section.age)
          }.width('100%').id('home-day-section-strip')
          ForEach(this.homeDaySections,(section:HomeScreenDaySection)=>{
            Column({space:6}){
              Text(section.dayLabel).id('home-day-section-detail-'+section.age).fontSize(16).fontWeight(FontWeight.Medium)
              Text(homeScreenDayLabel(section.age)+' · age '+section.age+' · '+section.groups.length+' modules')
                .id('home-day-section-meta-'+section.age).fontSize(12).fontColor(palette(this.effectiveTheme()).secondary)
              ForEach(section.chrome,(chrome:ModuleChromeView, index:number)=>{
                Column({space:4}){
                  Text(chrome.title).id('home-day-'+section.age+'-module-'+chrome.kind+'-'+index).fontSize(15).fontWeight(FontWeight.Medium)
                  if(chrome.subtitle){Text(chrome.subtitle).id('home-day-'+section.age+'-module-sub-'+chrome.kind+'-'+index).fontSize(12).fontColor(palette(this.effectiveTheme()).secondary)}
                  if(chrome.primaryText){Text(chrome.primaryText).maxLines(3)}
                  ForEach(section.groups[index].cards,(card:CommunityCardItem)=>{
                    Row({space:8}){
                      Text(card.title).layoutWeight(1).id('home-community-card-'+card.id)
                      Button('Hide card').id('home-community-hide-'+card.id).onClick(()=>this.action(async()=>{await Runtime.homeFeedHideCommunityCard(card.hideKey);this.applyHomeFeedState();}))
                    }.width('100%')
                  },(card:CommunityCardItem)=>card.id+':'+card.hideKey)
                }.width('100%').padding(8)
              },(chrome:ModuleChromeView, index:number)=>section.age+':'+chrome.kind+':'+index+':'+chrome.cardIds.join(','))
            }.width('100%').padding({ top: 8, bottom: 8 })
          },(section:HomeScreenDaySection)=>'day-'+section.age+':'+section.groups.length)
        } else {
          ForEach(this.homeCommunityChrome,(chrome:ModuleChromeView, index:number)=>{
            Column({space:4}){
              Text(chrome.title).id('home-community-module-'+chrome.kind+'-'+index).fontSize(16).fontWeight(FontWeight.Medium)
              if(chrome.subtitle){Text(chrome.subtitle).id('home-community-module-sub-'+chrome.kind+'-'+index).fontSize(12).fontColor(palette(this.effectiveTheme()).secondary)}
              if(chrome.primaryText){Text(chrome.primaryText).maxLines(3)}
              ForEach(this.homeCommunityGroups[index].cards,(card:CommunityCardItem)=>{
                Row({space:8}){
                  Text(card.title).layoutWeight(1).id('home-community-card-'+card.id)
                  Button('Hide card').id('home-community-hide-'+card.id).onClick(()=>this.action(async()=>{await Runtime.homeFeedHideCommunityCard(card.hideKey);this.applyHomeFeedState();}))
                }.width('100%')
              },(card:CommunityCardItem)=>card.id+':'+card.hideKey)
            }.width('100%').padding(8)
          },(chrome:ModuleChromeView, index:number)=>chrome.kind+':'+index+':'+chrome.cardIds.join(','))
        }
      } else {
        Text('For you').fontSize(18).id('home-for-you-heading')
        Text('Pager '+this.homeForYouPagerIndicator).id('home-for-you-pager-indicator')
        if(this.homeInterestHidden){Text('Interest module hidden').id('home-interest-hidden')}
        if(this.homeForYouEmpty){Text('Empty: '+this.homeForYouEmpty).id('home-for-you-empty')}
        if(this.homeForYouPagerCount>0){
          Row({space:8}){
            Button('Prev module').id('home-for-you-pager-prev').enabled(this.homeForYouPagerIndex>0)
              .onClick(()=>this.applyForYouPager(forYouPagerPrev(this.homeForYouPager)))
            Button('Next module').id('home-for-you-pager-next').enabled(this.homeForYouPagerIndex<this.homeForYouPagerCount-1)
              .onClick(()=>this.applyForYouPager(forYouPagerNext(this.homeForYouPager)))
          }
          Text(this.homeForYouPagerTitle).id('home-for-you-pager-title').fontSize(16).fontWeight(FontWeight.Medium)
          ForEach(this.homeForYouPagerCards,(card:ForYouCardItem)=>{
            Row({space:8}){
              Text(card.displayTitle).layoutWeight(1).id('home-for-you-card-'+card.hideKey)
              Button('Hide').id('home-for-you-hide-'+card.hideKey).onClick(()=>this.action(async()=>{
                const module=forYouPagerCurrent(this.homeForYouPager);
                if(!module){return;}
                await Runtime.homeFeedHideForYouCard(module, card.hideKey);
                this.applyHomeFeedState();
              }))
            }.width('100%')
          },(card:ForYouCardItem)=>card.hideKey)
        } else {
          ForEach(this.homeForYouModules,(module:ForYouModuleItem)=>{
            Column({space:4}){
              Text(module.kind+' · age '+module.age).id('home-for-you-module-'+module.kind+'-'+module.age+'-'+module.index)
              ForEach(module.cards,(card:ForYouCardItem)=>{
                Row({space:8}){
                  Text(card.displayTitle).layoutWeight(1).id('home-for-you-card-'+card.hideKey)
                  Button('Hide').id('home-for-you-hide-'+card.hideKey).onClick(()=>this.action(async()=>{await Runtime.homeFeedHideForYouCard(module, card.hideKey);this.applyHomeFeedState();}))
                }.width('100%')
              },(card:ForYouCardItem)=>card.hideKey)
            }.width('100%').padding(8)
          },(module:ForYouModuleItem)=>module.kind+':'+module.age+':'+module.index)
        }
      }
      Button('Home feed settings').id('home-open-settings').onClick(()=>this.action(async()=>{await this.refreshHomeFeed();this.screen='Home feed settings';}))
    }
    else if (this.screen === 'Home feed settings') {
      Text('Home feed settings').fontSize(24)
      Text('r/50590 settings/homefeed · not full Compose parity').fontSize(12).fontColor(palette(this.effectiveTheme()).secondary)
      Text('Preference: '+this.homeFeedPreference).id('home-feed-preference')
      Text('Selected tab: '+this.homeFeedTab).id('home-feed-tab')
      Button('Prefer Community').id('home-feed-prefer-community').onClick(()=>this.action(async()=>{await Runtime.homeFeedSetPreference('COMMUNITY');this.applyHomeFeedState();}))
      Button('Prefer For you').id('home-feed-prefer-for-you').onClick(()=>this.action(async()=>{await Runtime.homeFeedSetPreference('PERSONALIZED');this.applyHomeFeedState();}))
      Button('Community modules').id('home-feed-community').onClick(()=>this.screen='Home feed community')
      Button('For you modules').id('home-feed-for-you').onClick(()=>this.screen='Home feed for you')
      Button("What's driving this").id('home-feed-configuration').onClick(()=>this.screen='Home feed configuration')
      Button('Reset hidden modules').id('home-feed-reset').onClick(()=>this.action(async()=>{await Runtime.homeFeedResetModules();this.applyHomeFeedState();}))
    }
    else if (this.screen === 'Home feed community') {
      Text('Community modules').fontSize(24)
      ForEach(COMMUNITY_MODULES, (key: string) => {
        Row({ space: 8 }) {
          Text(key).layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: isModuleVisible(this.homeFeedHidden, key) }).id('home-module-' + key)
            .onChange((value: boolean) => this.action(async () => this.toggleHomeModule(key, value)))
        }
      }, (key: string) => key)
      if (this.homeFeedEmptyDialog) {
        Text('All Community modules off').id('home-feed-empty-dialog')
        Button('Keep all off').id('home-feed-empty-confirm').onClick(() => { this.homeFeedEmptyDialog = ''; })
        Button('Cancel').id('home-feed-empty-cancel').onClick(() => this.action(async () => {
          const key = this.homeFeedEmptyDialog; this.homeFeedEmptyDialog = ''; if (key) await this.toggleHomeModule(key, true);
        }))
      }
    }
    else if (this.screen === 'Home feed for you') {
      Text('For you modules').fontSize(24)
      ForEach(FOR_YOU_MODULES, (key: string) => {
        Row({ space: 8 }) {
          Text(key).layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: isModuleVisible(this.homeFeedHidden, key) }).id('home-module-' + key)
            .onChange((value: boolean) => this.action(async () => this.toggleHomeModule(key, value)))
        }
      }, (key: string) => key)
      if (this.homeFeedEmptyDialog) {
        Text('All For you modules off').id('home-feed-empty-dialog')
        Button('Keep all off').id('home-feed-empty-confirm').onClick(() => { this.homeFeedEmptyDialog = ''; })
        Button('Cancel').id('home-feed-empty-cancel').onClick(() => this.action(async () => {
          const key = this.homeFeedEmptyDialog; this.homeFeedEmptyDialog = ''; if (key) await this.toggleHomeModule(key, true);
        }))
      }
    }
    else if (this.screen === 'Home feed configuration') {
      Text("What's driving this").fontSize(24)
      ForEach(this.homeFeedConfig, (item: FeedConfigurationItem) => {
        Text(item.type + (item.empty ? ' · empty' : ' · ready')).id('home-feed-config-' + item.type)
      }, (item: FeedConfigurationItem) => item.type)
    }
    else if (this.screen === 'Save article sheet') {
      Text('Save article').fontSize(24)
      Text(this.saveSheetTitle).id('save-sheet-title')
      Text(this.saveSheetSaved ? 'Saved' : 'Not saved').id('save-sheet-status')
      Button(this.saveSheetSaved ? 'Unsave' : 'Save').id('save-sheet-toggle').onClick(() => this.action(async () => {
        const event = await Runtime.saveArticleToggleSaved();
        this.applySaveSheetState(event);
      }))
      if (this.saveSheetEvent === 'show_unsave_confirmation') {
        Text('Remove from all collections?').id('save-sheet-unsave-dialog')
        Button('Cancel').id('save-sheet-unsave-cancel').onClick(()=>{this.saveSheetEvent='';this.saveSheetPendingUnsave=[];})
        Button('Confirm unsave').id('save-sheet-unsave-confirm').onClick(() => this.action(async () => {
          const event = await Runtime.saveArticleConfirmUnsave(this.saveSheetPendingUnsave);
          this.applySaveSheetState(event);
        }))
      }
      Button('New collection').id('save-sheet-new').onClick(() => this.action(async () => {
        const event = await Runtime.saveArticleRequestNewCollection();
        this.applySaveSheetState(event);
        if (event.kind === 'show_create_collection') {
          this.saveSheetCreating=true;this.saveSheetNewTitle='';this.saveSheetNewDescription='';
        }
      }))
      if(this.saveSheetCreating){
        TextInput({placeholder:'Collection name',text:this.saveSheetNewTitle}).id('save-sheet-new-title').onChange((value:string)=>this.saveSheetNewTitle=value)
        TextInput({placeholder:'Description',text:this.saveSheetNewDescription}).id('save-sheet-new-description').onChange((value:string)=>this.saveSheetNewDescription=value)
        Button('Cancel').id('save-sheet-new-cancel').onClick(()=>{this.saveSheetCreating=false;this.saveSheetEvent='';})
        Button('Create collection').id('save-sheet-new-create').enabled(!!this.saveSheetNewTitle.trim()).onClick(()=>this.action(async()=>{
          const created=await Runtime.saveArticleCreateCollection(this.saveSheetNewTitle,this.saveSheetNewDescription);
          this.saveSheetCreating=false;this.applySaveSheetState(created);this.lists=Runtime.library.lists();
        }))
      }
      ForEach(this.saveSheetCollections, (collection: SaveCollectionUiModel) => {
        Button((collection.containsArticle ? '✓ ' : '') + collection.title + ' · ' + String(collection.totalPages))
          .id('save-sheet-collection-' + collection.id)
          .onClick(() => this.action(async () => {
            const event = await Runtime.saveArticleToggleCollection(collection.id);
            this.applySaveSheetState(event);
            this.lists = Runtime.library.lists();
          }))
      }, (collection: SaveCollectionUiModel) => String(collection.id) + ':' + (collection.containsArticle ? '1' : '0'))
    }
    else if (this.screen === 'Account') { this.accountPage() }
    else if (this.screen === 'Notifications') { this.notificationPage() }
    else if (this.screen === 'Edit') { this.editor() }
    else if (this.screen === 'Description') { this.descriptionEditor() }
    else if (this.screen === 'Drafts') {
      ForEach(this.descriptionDrafts,(draft:DescriptionDraft)=>{Button(draft.title+' · Description').id('description-draft-'+draft.title).onClick(()=>this.action(async()=>{const page=emptyArticle();page.title=draft.title;page.language=draft.language;await this.editDescription(page);}))},(draft:DescriptionDraft)=>pageKey(draft))
      ForEach(this.drafts, (draft: Draft) => { Button(draft.page.title + (draft.section ? ' · Section ' + draft.section : '')).onClick(() => { const page = emptyArticle(); page.title = draft.page.title; page.language = draft.page.language; this.current = page; this.action(async () => this.edit(draft.section || '')); }) }, (draft: Draft) => pageKey(draft.page) + ':' + (draft.section || ''))
    } else if (this.screen === 'Contributions') {
      Text('User contributions').fontSize(24)
      TextInput({ text:this.contributionUser, placeholder:'Contributor username' }).id('contribution-user').onChange((value:string) => this.contributionUser = value)
      if(this.contributionStats){
        Text(this.contributionStats.project).id('contribution-project')
        Text(this.contributionStats.edits.toLocaleString()+' edits').id('contribution-edits')
        if(this.contributionStats.registration){Text('Registered: '+this.contributionStats.registration).id('contribution-registration')}
      }
      if(this.contributionStatsError){Text(this.contributionStatsError).id('contribution-stats-error')}
      Button('All namespaces').id('contribution-namespaces-all').onClick(()=>{this.contributionExcludedNamespaces=[];this.activityContinue='';})
      ForEach([0,1,2,3],(namespace:number)=>{
        Row({space:8}){Checkbox().id('contribution-namespace-'+namespace).select(!this.contributionExcludedNamespaces.includes(namespace)).onChange((selected:boolean)=>{this.contributionExcludedNamespaces=selected?this.contributionExcludedNamespaces.filter(value=>value!==namespace):this.contributionExcludedNamespaces.concat([namespace]);this.activityContinue='';});Text(['Articles','Talk pages','User pages','User talk pages'][namespace])}
      })
      Select([{ value:'All contributions' },{ value:'Minor edits' },{ value:'Non-minor edits' },{ value:'New pages' },{ value:'Latest revisions' }]).selected(['','minor','!minor','new','top'].indexOf(this.contributionFilter)).value(['All contributions','Minor edits','Non-minor edits','New pages','Latest revisions'][['','minor','!minor','new','top'].indexOf(this.contributionFilter)]).onSelect((index:number) => this.contributionFilter = ['','minor','!minor','new','top'][index])
      Toggle({ type:ToggleType.Switch, isOn:this.contributionOldest }).onChange((value:boolean) => this.contributionOldest = value)
      Text('Oldest contributions first')
      Button('Load contributions').id('contributions-load').onClick(() => this.action(async () => this.loadActivity()))
      this.activityRows()
    } else if (this.screen === 'Watchlist') {
      Text('Watchlist · ' + this.language).fontSize(24)
      this.watchlistFilters()
      this.activityRows()
    } else if (this.screen === 'Watch page') {
      Text(this.current.title).fontSize(24)
      Text(this.watched ? 'On your watchlist' : 'Not on your watchlist').id('watch-status')
      if (this.watchExpiry) { Text('Expires: ' + this.watchExpiry) }
      Select([{ value:'Permanently' },{ value:'One week' },{ value:'One month' },{ value:'Three months' },{ value:'Six months' }]).selected(['never','1 week','1 month','3 months','6 months'].indexOf(this.watchDuration)).value(['Permanently','One week','One month','Three months','Six months'][['never','1 week','1 month','3 months','6 months'].indexOf(this.watchDuration)]).onSelect((index:number) => this.watchDuration = ['never','1 week','1 month','3 months','6 months'][index])
      Button(this.watched ? 'Update watch duration' : 'Add to watchlist').id(this.watched ? 'watch-update' : 'watch-add').onClick(() => this.action(async () => { await Runtime.api.watch(this.current, false, this.watchDuration); const status = await Runtime.api.watchStatus(this.current); this.watched = status.watched; this.watchExpiry = status.expiry; }))
      if (this.watched) { Button('Remove from watchlist').id('watch-remove').onClick(() => this.action(async () => { await Runtime.api.watch(this.current, true); this.watched = false; this.watchExpiry = ''; })) }
    } else if (this.screen === 'More') {
      Button('Media downloads').id('media-downloads').onClick(()=>this.navigate('Media downloads'))
      Button('Offline downloads').id('offline-downloads').onClick(() => this.navigate('Downloads'))
      Button('Settings').id('settings').onClick(() => this.navigate('Settings'))
      Button('Donate').id('donate-entry').onClick(() => this.openDonateDialog())
      Button('Search home screen widget').id('manage-widgets').onClick(()=>this.action(async()=>Runtime.manageWidgets()))
      Button('Featured article home screen widget').id('manage-featured-widget').onClick(()=>this.action(async()=>Runtime.manageWidgets(true)))
      if (Runtime.capabilityEnabled('reading_challenge')) {
        Button('Reading Challenge (r/50585)').id('reading-challenge').onClick(()=>this.action(async()=>{await this.refreshChallenge();this.screen='Reading challenge';}))
      }
      if (Runtime.capabilityEnabled('year_in_review_base')) {
        Button('Year in Review').id('year-in-review').onClick(()=>this.action(async()=>{await this.refreshYearInReview();this.screen='Year in review';}))
      }
      Button('Home feed settings (r/50590)').id('home-feed-settings').onClick(()=>this.action(async()=>{await this.refreshHomeFeed();this.screen='Home feed settings';}))
      Button('Home (r/50590 feed)').id('home-feed-surface').onClick(()=>this.action(async()=>{await this.refreshHomeSurface();this.screen='Home';}))
      if (Runtime.capabilityEnabled('interest_selection')) {
        Button('Feed interests / curiosity').id('feed-interests').onClick(()=>this.action(async()=>{
          this.clearPersonalizationBuildingTimer();
          await Runtime.personalizationOpen(false);
          await this.refreshInterests();
          this.applyPersonalizationChrome();
          this.screen='Feed interests';
        }))
        Button('Feed interests only').id('feed-interests-only').onClick(()=>this.action(async()=>{
          this.clearPersonalizationBuildingTimer();
          await Runtime.personalizationOpen(true);
          await this.refreshInterests();
          this.applyPersonalizationChrome();
          this.screen='Feed interests';
        }))
      }
      if (Runtime.capabilityEnabled('article_topics')) {
        Button('Article topics (r/50603)').id('article-topics').onClick(()=>this.action(async()=>{
          this.topicCatalog=Runtime.articleTopics();
          await Runtime.pageTopicStore();
          this.topicTopStats=await Runtime.topTopicsByArticleCount(0, Date.now(), 5);
          this.screen='Article topics';
        }))
      }
      Button('Account').id('account').onClick(() => this.action(async () => { this.screen = 'Account'; const user = await Runtime.api.user(this.language); this.account = user.anonymous ? '' : user.name;await Runtime.notificationCache.bind(this.account); }))
      Button('Notifications').id('notifications').onClick(()=>this.action(async()=>{this.notifications=[];this.notificationContinuation='';this.notificationSelected=[];this.screen='Notifications';await this.loadNotifications();}))
      Button('Places').id('open-places').onClick(()=>{this.placesInitial=null;this.screen='Places';})
      Button('Drafts').onClick(() => this.navigate('Drafts'))
      Button('Contributions').id('contributions').onClick(() => this.action(async () => { this.activityItems = []; this.activityContinue = ''; this.activityQuery = ''; this.contributionStats=null;this.contributionStatsError='';this.navigate('Contributions');const user=await Runtime.api.user(this.language);this.account=user.anonymous?'':user.name;this.contributionUser=this.account; }))
      Button('Watchlist').id('watchlist').onClick(() => this.action(async () => { this.activityItems = []; this.activityContinue = ''; this.activityQuery = ''; this.screen = 'Watchlist'; await this.loadActivity(); }))
      Button('Open tabs').onClick(() => this.navigate('Tabs'))
      Button('Activity').id('more-activity-tab').onClick(() => {
        const snapshot = Runtime.library.snapshot();
        this.activityInsights = buildEditingInsights(snapshot);
        this.activityTimeline = buildTimelineSummaries(snapshot, this.activityTabCustom);
        this.screen = 'ActivityTab';
      })
      Button('Suggested edits').id('more-suggested-edits').onClick(() => {
        this.screen = 'SuggestedEdits';
      })
      if (Runtime.evergreenAccountEnabled()) {
        Button('Account encouragement (beta/50604)').id('evergreen-account-entry').onClick(() => this.action(async () => {
          const ctrl = new EvergreenAccountController(
            true,
            '2026-06-15',
            new MemoryEvergreenPrefsPersistence({ impressions: 0, lastImpressionDate: '' })
          );
          ctrl.setReadingDays(['2026-06-01', '2026-06-05']);
          const res = await ctrl.resumeApplication();
          this.evergreenController = ctrl;
          this.evergreenStatus = res.visible ? 'encouragement_shown' : 'suppressed';
          this.evergreenImpressions = res.persistence.impressions;
          this.screen = 'EvergreenAccount';
        }))
      }
      if (Runtime.homeReadAloudEnabled()) {
        Button('Home Read-Aloud (r/50610)').id('home-read-aloud-entry').onClick(() => {
          const store = new HomeReadAloudStore(true, {
            sessionId: 'wiki07-harmony',
            state: {
              moduleEnabled: true,
              experimentGroup: 'treatment',
              language: 'en',
              audioResolved: true,
              audioUrl: 'https://upload.wikimedia.org/wikipedia/commons/sample.ogg',
              durationMillis: 45000
            }
          });
          const opened = store.dispatch({ name: 'openReadAloudModule', topicId: 'science' });
          this.readAloudStore = store;
          this.readAloudSurface = opened.moduleVisible ? opened.surface : 'hidden';
          this.readAloudStatus = opened.isPlaying ? 'playing' : 'paused';
          this.screen = 'HomeReadAloud';
        })
      }
      if (Runtime.notificationExperimentEnabled()) {
        Button('Notifications Experiment V1 (beta/50615)').id('notification-exp-entry').onClick(() => {
          const store = new NotificationExperimentStore(true, {
            sessionId: 'wiki09-harmony',
            persistence: { testActive: true, notificationEnabled: true },
            external: { language: 'en', supportedLanguages: ['en'], group: 'treatment', articleTitle: 'Earth', discoverSource: 'interests' }
          });
          store.dispatch({ name: 'evaluateEligibility' });
          store.dispatch({ name: 'evaluateExperimentEnabled' });
          const st = store.dispatch({ name: 'scheduleExperimentNotification', now: '2026-10-28T10:00', fromFiredAlarm: false });
          this.notifExpStore = store;
          this.notifExpStatus = st.experimentEnabled ? 'enrolled:' + st.groupName : 'ineligible';
          this.notifExpSchedule = st.scheduledLocal;
          this.screen = 'NotificationExp';
        })
      }
      Text('Wikipedia content is available under CC BY-SA. Article history provides attribution.').padding(16)
    } else if (this.screen === 'Donate') {
      Text('Support Wikipedia').id('donate-dialog-title').fontSize(22).fontWeight(FontWeight.Bold)
      Text('Donate to the Wikimedia Foundation. No charge is made until you complete payment on the web.').id('donate-dialog-subtitle').fontSize(14)
      Text('Campaign: ' + this.donateCampaignId).id('donate-campaign-id').fontSize(12)
      Text('Payment flow: ' + this.donateFlowAction).id('donate-flow-action').fontSize(12)
      Button('Other payment methods (Web)').id('donate-option-other').onClick(() => {
        this.notice = 'External web payment ready (campaign: ' + this.donateCampaignId + ')';
      })
      Button('Back to More').id('donate-dialog-close').onClick(() => {
        this.screen = 'More';
      })
      Divider().margin({ top: 8, bottom: 8 })
      Text('Donation reminder').fontSize(18).fontWeight(FontWeight.Medium)
      if (Runtime.donationReminderV3Enabled()) {
        Text('Donation Reminder V3 (r/50605)').id('donate-v3-badge').fontSize(12)
      }
      Text(this.donateConfig.userEnabled ? 'Reminder enabled' : 'Reminder disabled').id('donate-reminder-status').fontSize(14)
      Row({ space: 6 }) {
        ForEach(
          Runtime.donationReminderV3Enabled() ? V3_FREQUENCY_PRESETS : DONATION_REMINDER_READ_FREQUENCY_OPTIONS,
          (freq: number) => {
            Button(String(freq) + (this.donateFrequency === freq ? ' *' : '')).id('donate-freq-' + String(freq)).onClick(() => {
              this.donateFrequency = freq;
            })
          }
        )
      }
      if (Runtime.donationReminderV3Enabled()) {
        Row({ space: 6 }) {
          ForEach(V3_AMOUNT_PRESETS, (amt: number) => {
            Button('$' + String(amt)).id('donate-v3-amount-' + String(amt)).onClick(() => {
              this.donateAmountInput = String(amt);
            })
          })
        }
      }
      TextInput({ text: this.donateAmountInput, placeholder: 'Amount' }).id('donate-amount-input').onChange((value: string) => {
        this.donateAmountInput = value;
      })
      Button('Save donation reminder').id('donate-reminder-save').onClick(() => this.action(async () => {
        const nextConfig: DonationReminderConfig = {
          userEnabled: true,
          promptLastSeen: this.donateConfig.promptLastSeen,
          setupTimestamp: this.donateConfig.setupTimestamp > 0 ? this.donateConfig.setupTimestamp : Date.now(),
          articleVisit: this.donateConfig.articleVisit,
          articleFrequency: this.donateFrequency,
          donateAmount: parseDonateAmount(this.donateAmountInput),
          isReminderReady: this.donateConfig.isReminderReady,
          timesReminderShown: this.donateConfig.timesReminderShown,
          goalReachedCount: this.donateConfig.goalReachedCount,
        };
        await Runtime.library.setDonationReminderConfig(nextConfig);
        this.donateConfig = Runtime.library.donationReminderConfig();
        this.notice = 'Donation reminder saved';
      }))
      Button('Disable donation reminder').id('donate-reminder-disable').onClick(() => this.action(async () => {
        const baseConfig = dismissDonationReminder(this.donateConfig);
        const disabledConfig: DonationReminderConfig = {
          userEnabled: false,
          promptLastSeen: baseConfig.promptLastSeen,
          setupTimestamp: baseConfig.setupTimestamp,
          articleVisit: baseConfig.articleVisit,
          articleFrequency: baseConfig.articleFrequency,
          donateAmount: baseConfig.donateAmount,
          isReminderReady: false,
          timesReminderShown: baseConfig.timesReminderShown,
          goalReachedCount: baseConfig.goalReachedCount,
        };
        await Runtime.library.setDonationReminderConfig(disabledConfig);
        this.donateConfig = Runtime.library.donationReminderConfig();
        this.notice = 'Donation reminder disabled';
      }))
    } else if (this.screen === 'ActivityTab') {
      Text('Activity').id('activity-tab-title').fontSize(22).fontWeight(FontWeight.Bold)
      Text('Articles read: ' + String(this.activityInsights.articlesRead) + ' · Saved: ' + String(this.activityInsights.savedCount) + ' · Edits: ' + String(this.activityInsights.totalEdits)).id('activity-tab-insights').fontSize(14)
      ForEach(this.activityTimeline.slice(0, 10), (entry: TimelineEntrySummary) => {
        Text('[' + entry.source + '] ' + entry.title + ' (' + entry.dayKey + ')').fontSize(13)
      })
      Button('Back to More').id('activity-tab-back').onClick(() => {
        this.screen = 'More';
      })
    } else if (this.screen === 'SuggestedEdits') {
      Text('Suggested edits').id('suggested-edits-title').fontSize(22).fontWeight(FontWeight.Bold)
      Text((this.suggestedEditQueue.current()?.displayTitle || 'No suggestions') + (this.suggestedEditQueue.current()?.description ? ' — ' + this.suggestedEditQueue.current()?.description : '')).id('suggested-edits-card').fontSize(15)
      if (this.suggestedEditQueue.current()?.extract) {
        Text(this.suggestedEditQueue.current()?.extract || '').fontSize(13)
      }
      if (preferredSuggestionThumbUrl(this.suggestedEditQueue.current()?.thumbnailUrl || '')) {
        Text('Thumb: ' + preferredSuggestionThumbUrl(this.suggestedEditQueue.current()?.thumbnailUrl || '')).fontSize(11)
      }
      Button('Next suggestion (' + String(this.suggestedEditQueue.remainingCount()) + ' left · #' + String(this.suggestedEditIndex + 1) + ')').id('suggested-edits-next').onClick(() => {
        this.suggestedEditQueue.next();
        this.suggestedEditIndex++;
      })
      if (formatErrorViewState('', !Runtime.connectivity.isOnline()).visible) {
        Text(formatErrorViewState('', !Runtime.connectivity.isOnline()).title).id('suggested-edits-offline').fontSize(12)
      }
      Button('Back to More').id('suggested-edits-back').onClick(() => {
        this.screen = 'More';
      })
    } else if (this.screen === 'EvergreenAccount') {
      Text('Evergreen Account Encouragement (beta/50604)').id('evergreen-account-badge').fontSize(20).fontWeight(FontWeight.Bold)
      Text('State: ' + this.evergreenStatus + ' · Impressions: ' + String(this.evergreenImpressions)).id('evergreen-account-status').fontSize(14)
      Button('Dismiss permanently').id('evergreen-account-dismiss').onClick(() => this.action(async () => {
        if (this.evergreenController) {
          const after = await this.evergreenController.pressPermanentCloseAndRelaunch();
          this.evergreenStatus = after.decisionAfterRelaunch.shouldShow ? 'encouragement_shown' : 'permanently_dismissed';
        }
      }))
      Button('Back to More').id('evergreen-account-back').onClick(() => {
        this.screen = 'More';
      })
    } else if (this.screen === 'HomeReadAloud') {
      Text('Home Read-Aloud TTS (r/50610)').id('read-aloud-badge').fontSize(20).fontWeight(FontWeight.Bold)
      Text('Surface: ' + this.readAloudSurface + ' · Playback: ' + this.readAloudStatus).id('read-aloud-status').fontSize(14)
      Button(this.readAloudStatus === 'playing' ? 'Pause Read-Aloud' : 'Play Read-Aloud').id('read-aloud-toggle').onClick(() => {
        if (this.readAloudStore) {
          const next = this.readAloudStore.dispatch({ name: this.readAloudStatus === 'playing' ? 'pressPause' : 'pressPlay' });
          this.readAloudStatus = next.isPlaying ? 'playing' : 'paused';
        }
      })
      Button('Back to More').id('read-aloud-back').onClick(() => {
        this.screen = 'More';
      })
    } else if (this.screen === 'NotificationExp') {
      Text('Notifications Experiment V1 (beta/50615)').id('notification-exp-badge').fontSize(20).fontWeight(FontWeight.Bold)
      Text('Status: ' + this.notifExpStatus + (this.notifExpSchedule ? ' · Next: ' + this.notifExpSchedule : '')).id('notification-exp-status').fontSize(14)
      Button('Trigger scheduled notification').id('notification-exp-toggle').onClick(() => {
        if (this.notifExpStore) {
          const fired = this.notifExpStore.dispatch({ name: 'showExperimentNotification' });
          this.notifExpStatus = fired.notificationPosted ? 'posted:' + fired.title : 'failed';
          this.notifExpSchedule = fired.scheduledLocal;
        }
      })
      Button('Back to More').id('notification-exp-back').onClick(() => {
        this.screen = 'More';
      })
    }
  }
  build() {
    WithTheme({theme:this.nativeTheme(),colorMode:darkTheme(this.effectiveTheme())?ThemeColorMode.DARK:ThemeColorMode.LIGHT}) {
    Column({ space: 8 }) {
      if(!(this.screen==='Article' && this.readingFocus && this.hideReaderChrome)){
      Row() {
        if (this.screen === 'Image') { Button('Back').id('image-close').onClick(() => this.navigate('Article')) }
        Text('Wikipedia').fontSize(24).fontWeight(FontWeight.Bold).layoutWeight(1); Text(this.language).fontSize(16);
      }.padding(12)
      }
      if (this.busy) { Progress({ value: 30, total: 100, type: ProgressType.Linear }).width('100%') }
      if (this.error) { Text(this.error).id('error-message').fontColor('#b32424').padding(8) }
      if(this.notice){
        Row(){
          Text(this.notice).id('notice-message').fontColor('#14866d').padding(8).layoutWeight(1)
          if(['Added to collection','Already in collection'].includes(this.notice) && this.savedNoticeListId>=0){
            Button('View collection').id('saved-collection-view').onClick(()=>{
              if(Date.now()<=this.savedNoticeDeadline){
                const list=Runtime.library.snapshot().lists.find((item:ReadingList)=>item.id===this.savedNoticeListId);
                this.clearSavedCollectionNotice();
                if(list){this.listId=list.id;this.listName=list.title;this.listDescription=list.description;this.navigate('List');}
              }else this.clearSavedCollectionNotice();
            })
          }
        }.width('100%')
      }
      if (!this.ready) { Text('Opening your library…'); Button('Retry').onClick(() => this.start()); }
      else if(this.screen==='Onboarding'){this.introductionView()}
      else if (this.screen === 'Article') { this.articleTools() }
      else if (this.screen === 'Preview') { this.previewTools() }
      else if (this.screen === 'Talk thread') { this.talkReader() }
      else if(this.screen==='Places'){PlacesView({initialPage:this.placesInitial,tabCount:this.tabs.length,onTabs:()=>{this.tabsFromPlaces=true;this.screen='Tabs';},dark:darkTheme(this.effectiveTheme()),onClose:()=>this.navigate('Explore'),onSelect:(page:Article)=>{this.placesArticleKey=pageKey(page);this.action(()=>this.showLinkPreview(page,'',HistorySource.Places));},onRead:(page:Article)=>{this.placesArticleKey=pageKey(page);this.newTab=true;this.open(page,'',false,HistorySource.Places);},onAction:(action:string,page:Article)=>this.action(()=>this.placesAction(action,page))}).layoutWeight(1)}
      else { Scroll(this.pageScroller) { Column({ space: 12 }) { this.body() }.width('100%').padding(12) }.layoutWeight(1).width('100%') }
      if (this.ready && !this.introduction && !(this.screen==='Article' && this.readingFocus && this.hideReaderChrome)) {
        Row({ space: 4 }) {
          ForEach(['Explore', 'Search', 'Saved', 'History', 'More'], (tab: string) => {
            Button(tab).id('nav-' + tab.toLowerCase()).fontSize(12).padding({ left: 2, right: 2 }).layoutWeight(1).onClick(() => this.navigate(tab))
          })
        }.width('100%').padding(8)
      }
    }.width('100%').height('100%').backgroundColor(palette(this.effectiveTheme()).background)
    }
  }
}
