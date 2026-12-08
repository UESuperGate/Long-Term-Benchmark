/*
 * ArkTS port of ui/postsrs/PostRsListViewModel.kt (WordPress Android 27.7): redesigned posts list
 * with shared ui/rs loading, refresh coordination, error utils, density toggle, view & comment counts,
 * multi-author names, hero/thumbnail featured images, FluxC change listener, and reveal requests.
 */
import {
  AccountStore, AppPrefsWrapper, AuthorFilterSelection, BlazeFeatureUtils, Cancellable, CollectionListState,
  MainScheduler, NetworkUtilsWrapper, ObservablePostCollection, PostEndpointType, PostListFilter, PostModel,
  PostStore, RsApiException, RsPostStatus, SiteModel, SnackbarMessage, StatsDataSource, WpRequestResult,
  WpServiceProvider
} from '../../sdk/Sdk';
import {
  ContentListDensity, ContentListRowActions, densityOf, isDensityCondensed, MIN_SEARCH_QUERY_LENGTH,
  postItemStateToContentItem, SEARCH_DEBOUNCE_MS, toContentListRowActions
} from '../rs/contentlist/ContentList';
import { FeaturedImageUrls } from '../rs/data/MediaDisplayUrl';
import { RsSiteRestClient } from '../rs/data/RsSiteRestClient';
import { RsFluxCBridge, RsPostChangeListener, RsUploadedPost } from '../rs/RsBridges';
import {
  checkNetworkAndNotify, RefreshHandle, RsCollectionScope, RsErrorUtils, RsReveal, RsTabLoading,
  RsTabRefreshJobs, RsTabUiState, sendWithRetry, toRsException, toRsPostStatus
} from '../rs/RsCore';
import { RsVisibleRows } from '../rs/RsCore';
import { RsAuthorNames, RsCommentCountFetcher, RsFeaturedImages, RsViewCounts } from '../rs/RsMetricsAndMedia';
import { ALL_POST_RS_TABS, allPostStatuses, PostRsListTab, tabOrder, tabStatuses } from './PostRsListTab';
import { PostRsConfirmation, PostRsListEvent, PostRsMenuAction, PostRsUiModel } from './PostRsModels';

export type PostEventSink = (event: PostRsListEvent) => void;
export type PostSnackbarSink = (message: SnackbarMessage) => void;
export type PostRevealSink = (reveal: RsReveal<PostRsListTab>) => void;
type TabMutator = (state: RsTabUiState<PostRsUiModel>) => void;

export class PostRsListViewModel {
  private static readonly PAGE_SIZE: number = 20;
  private static readonly POST_TYPE: string = 'post';
  private static readonly NOW_LABEL: string = 'rs_date_now';

  tabStates: Map<PostRsListTab, RsTabUiState<PostRsUiModel>> = new Map<PostRsListTab, RsTabUiState<PostRsUiModel>>();
  isOpeningPost: boolean = false;
  isSearchActive: boolean = false;
  searchQuery: string = '';
  pendingConfirmation: PostRsConfirmation | null = null;
  avatarUrl: string | null;
  isAuthorFilterSupported: boolean;
  density: ContentListDensity;
  authorFilter: AuthorFilterSelection;

  private selectedSite: SiteModel | null;
  private serviceProvider: WpServiceProvider;
  private restClient: RsSiteRestClient;
  private postStore: PostStore;
  private fluxCBridge: RsFluxCBridge;
  private blazeFeatureUtils: BlazeFeatureUtils;
  private networkUtilsWrapper: NetworkUtilsWrapper;
  private accountStore: AccountStore;
  private appPrefsWrapper: AppPrefsWrapper;
  private mainScheduler: MainScheduler;
  private changeListener: RsPostChangeListener;
  private commentCountFetcher: RsCommentCountFetcher;
  private onEvent: PostEventSink;
  private onSnackbar: PostSnackbarSink;
  private onReveal: PostRevealSink;

  private openingJob: Cancellable | null = null;
  private activeSearchTab: PostRsListTab = PostRsListTab.PUBLISHED;
  private collections: Map<PostRsListTab, ObservablePostCollection> = new Map<PostRsListTab, ObservablePostCollection>();
  private collectionScope: RsCollectionScope = new RsCollectionScope();
  private initializingTabs: PostRsListTab[] = [];
  private userRefreshingTabs: PostRsListTab[] = [];
  private refreshJobs: RsTabRefreshJobs<PostRsListTab> = new RsTabRefreshJobs<PostRsListTab>();
  private searchDebounceJob: Cancellable | null = null;

  private isScreenVisible: boolean = false;
  private hasDeferredChange: boolean = false;
  private pendingReveal: RsReveal<PostRsListTab> | null = null;

  private fetchedTabs: PostRsListTab[] = [];
  private visiblePostIds: RsVisibleRows<PostRsListTab> = new RsVisibleRows<PostRsListTab>();
  private viewCounts: RsViewCounts<PostRsListTab>;
  private featuredImages: RsFeaturedImages<PostRsListTab>;
  private authorNames: RsAuthorNames<PostRsListTab>;
  private commentCountCache: Map<number, number | null> = new Map<number, number | null>();
  private inFlightCommentCounts: number[] = [];
  private canFetchViewCounts: boolean;

  constructor(
    selectedSite: SiteModel | null,
    serviceProvider: WpServiceProvider,
    restClient: RsSiteRestClient,
    postStore: PostStore,
    fluxCBridge: RsFluxCBridge,
    blazeFeatureUtils: BlazeFeatureUtils,
    networkUtilsWrapper: NetworkUtilsWrapper,
    accountStore: AccountStore,
    appPrefsWrapper: AppPrefsWrapper,
    mainScheduler: MainScheduler,
    changeListener: RsPostChangeListener,
    statsDataSource: StatsDataSource,
    commentCountFetcher: RsCommentCountFetcher,
    onEvent: PostEventSink,
    onSnackbar: PostSnackbarSink,
    onReveal: PostRevealSink
  ) {
    this.selectedSite = selectedSite;
    this.serviceProvider = serviceProvider;
    this.restClient = restClient;
    this.postStore = postStore;
    this.fluxCBridge = fluxCBridge;
    this.blazeFeatureUtils = blazeFeatureUtils;
    this.networkUtilsWrapper = networkUtilsWrapper;
    this.accountStore = accountStore;
    this.appPrefsWrapper = appPrefsWrapper;
    this.mainScheduler = mainScheduler;
    this.changeListener = changeListener;
    this.commentCountFetcher = commentCountFetcher;
    this.onEvent = onEvent;
    this.onSnackbar = onSnackbar;
    this.onReveal = onReveal;

    const acc = accountStore.getAccount();
    this.avatarUrl = acc !== null ? acc.avatarUrl : null;
    this.isAuthorFilterSupported = selectedSite !== null &&
      selectedSite.isUsingWpComRestApi &&
      selectedSite.hasCapabilityEditOthersPosts &&
      selectedSite.isSingleUserSite === false;
    this.canFetchViewCounts = selectedSite !== null &&
      selectedSite.siteId > 0 &&
      selectedSite.isUsingWpComRestApi &&
      selectedSite.hasCapabilityViewStats;
    this.density = densityOf(appPrefsWrapper.getIsContentListCondensed());
    this.authorFilter = this.isAuthorFilterSupported
      ? appPrefsWrapper.getPostListAuthorSelection()
      : AuthorFilterSelection.EVERYONE;

    this.viewCounts = new RsViewCounts<PostRsListTab>(
      this.collectionScope,
      statsDataSource,
      this.visiblePostIds,
      (tab: PostRsListTab, ids: number[]) => this.applyMetrics(tab, ids)
    );
    this.featuredImages = new RsFeaturedImages<PostRsListTab>(
      this.collectionScope,
      restClient,
      (tab: PostRsListTab, images: Map<number, FeaturedImageUrls>) => this.applyFeaturedImages(tab, images)
    );
    this.authorNames = new RsAuthorNames<PostRsListTab>(
      this.collectionScope,
      restClient,
      PostRsListViewModel.POST_TYPE,
      (tab: PostRsListTab, names: Map<number, string>) => this.applyAuthorNames(tab, names),
      () => this.authorFilter !== AuthorFilterSelection.ME
    );

    if (selectedSite === null) {
      onEvent(new PostRsListEvent('ShowToast', null, null, 0, 0, '', '', 'blog_not_found'));
      onEvent(new PostRsListEvent('Finish'));
    } else {
      changeListener.onChange = () => this.onRemoteChangeDetected();
      changeListener.onUpload = (upload: RsUploadedPost) => this.onPostUploaded(upload);
      changeListener.start(selectedSite, false);
    }
  }

  private requireSite(): SiteModel {
    if (this.selectedSite === null) {
      throw new Error('No selected site');
    }
    return this.selectedSite;
  }

  onScreenVisible(): void {
    this.isScreenVisible = true;
    if (this.hasDeferredChange) {
      this.onRemoteChangeDetected();
    }
    this.emitPendingReveal();
  }

  onScreenHidden(): void {
    this.isScreenVisible = false;
  }

  private onRemoteChangeDetected(): void {
    this.hasDeferredChange = true;
    if (!this.isScreenVisible || !this.networkUtilsWrapper.isNetworkAvailable()) {
      return;
    }
    this.hasDeferredChange = false;
    this.refreshAllTabs();
  }

  private onPostUploaded(upload: RsUploadedPost): void {
    const status = toRsPostStatus(upload.status);
    if (status === null) {
      return;
    }
    this.pendingReveal = new RsReveal<PostRsListTab>(this.tabForStatus(status), upload.remotePostId);
    this.emitPendingReveal();
  }

  private emitPendingReveal(): void {
    if (!this.isScreenVisible || this.pendingReveal === null) {
      return;
    }
    const reveal = this.pendingReveal;
    this.pendingReveal = null;
    this.onReveal(reveal);
  }

  openPost(remotePostId: number, tab: PostRsListTab): void {
    if (this.isOpeningPost) {
      return;
    }
    const tabState = this.tabStates.get(tab);
    const post = tabState !== undefined
      ? tabState.items.find((p: PostRsUiModel) => p.remoteId === remotePostId)
      : undefined;
    const isTrashed = post !== undefined ? post.isTrashed : tab === PostRsListTab.TRASHED;
    if (isTrashed) {
      this.pendingConfirmation = new PostRsConfirmation('MOVE_TO_DRAFT', remotePostId);
      return;
    }
    this.bridgeAndOpen(remotePostId, false);
  }

  refreshAllTabs(): void {
    this.restClient.clearCaches();
    const tabs = Array.from(this.collections.keys());
    if (!this.networkUtilsWrapper.isNetworkAvailable()) {
      const anyTabKeepsItsPosts = tabs.some((t: PostRsListTab) => this.getTabUiState(t).items.length > 0);
      for (let i = 0; i < tabs.length; i++) {
        this.onRefreshFailed(tabs[i], null, false);
      }
      if (anyTabKeepsItsPosts) {
        sendWithRetry(this.onSnackbar, this.friendlyErrorMessage(null), false, () => this.refreshAllTabs());
      }
      return;
    }
    for (let i = 0; i < tabs.length; i++) {
      this.refreshTab(tabs[i], false);
    }
  }

  onTabChanged(_tab: PostRsListTab): void {}

  createNewPost(): void {
    this.onEvent(new PostRsListEvent('CreatePost', this.requireSite()));
  }

  onSearchOpen(): void {
    this.isSearchActive = true;
    this.clearCollections();
  }

  onSearchQueryChanged(query: string, activeTab: PostRsListTab): void {
    this.activeSearchTab = activeTab;
    this.searchQuery = query;
    if (this.searchDebounceJob !== null) {
      this.searchDebounceJob.cancel();
      this.searchDebounceJob = null;
    }
    if (query.trim().length === 0) {
      this.clearCollections();
      return;
    }
    this.searchDebounceJob = this.mainScheduler.postDelayed(SEARCH_DEBOUNCE_MS, () => {
      this.searchDebounceJob = null;
      if (this.searchQuery.length >= MIN_SEARCH_QUERY_LENGTH) {
        this.clearCollections();
        const nextMap = new Map<PostRsListTab, RsTabUiState<PostRsUiModel>>();
        for (let i = 0; i < ALL_POST_RS_TABS.length; i++) {
          const s = new RsTabUiState<PostRsUiModel>();
          s.isLoading = true;
          nextMap.set(ALL_POST_RS_TABS[i], s);
        }
        this.tabStates = nextMap;
        this.initTab(this.activeSearchTab);
      }
    });
  }

  onSearchClose(activeTab: PostRsListTab): void {
    if (this.searchDebounceJob !== null) {
      this.searchDebounceJob.cancel();
      this.searchDebounceJob = null;
    }
    this.isSearchActive = false;
    this.searchQuery = '';
    this.clearCollections();
    this.initTab(activeTab);
  }

  onAuthorFilterChanged(selection: AuthorFilterSelection, activeTab: PostRsListTab): void {
    if (selection === this.authorFilter) {
      return;
    }
    this.appPrefsWrapper.setPostListAuthorSelection(selection);
    this.authorFilter = selection;
    this.clearCollections();
    this.initTab(activeTab);
  }

  onPostMenuAction(remotePostId: number, action: PostRsMenuAction): void {
    const site = this.requireSite();
    const post = this.findPost(remotePostId);
    const postsEp = this.serviceProvider.getService(site).posts();
    const name = action.getName();
    switch (name) {
      case 'SETTINGS':
        this.onEvent(new PostRsListEvent('OpenPostSettings', null, null, remotePostId));
        break;
      case 'VIEW':
        if (post !== null) {
          this.onEvent(new PostRsListEvent('ViewPost', null, null, 0, 0, post.link));
        }
        break;
      case 'READ':
        this.onEvent(new PostRsListEvent('ReadPost', null, null, remotePostId, site.siteId));
        break;
      case 'SHARE':
        if (post !== null) {
          this.onEvent(new PostRsListEvent('SharePost', null, null, 0, 0, post.link, post.title));
        }
        break;
      case 'BLAZE':
        this.bridgeAndOpen(remotePostId, true);
        break;
      case 'STATS':
        this.onEvent(new PostRsListEvent('ViewStats', site, null, remotePostId, site.siteId, post !== null ? post.link : '', post !== null ? post.title : ''));
        break;
      case 'COMMENTS':
        this.onEvent(new PostRsListEvent('ViewComments', null, null, remotePostId, site.siteId));
        break;
      case 'TRASH':
        this.pendingConfirmation = new PostRsConfirmation('TRASH', remotePostId);
        break;
      case 'DELETE_PERMANENTLY':
        this.pendingConfirmation = new PostRsConfirmation('DELETE', remotePostId);
        break;
      case 'PUBLISH':
        if (this.checkNetwork()) {
          postsEp.updatePost(PostEndpointType.POSTS, remotePostId, RsPostStatus.PUBLISH, (res: WpRequestResult<boolean>) => {
            this.onMutationResult(res, 'post_rs_published', 'post_rs_error_update_status');
          });
        }
        break;
      case 'MOVE_TO_DRAFT':
        if (this.checkNetwork()) {
          postsEp.updatePost(PostEndpointType.POSTS, remotePostId, RsPostStatus.DRAFT, (res: WpRequestResult<boolean>) => {
            this.onMutationResult(res, 'post_rs_moved_to_draft', 'post_rs_error_update_status');
          });
        }
        break;
      case 'DUPLICATE':
        this.duplicatePost(remotePostId);
        break;
    }
  }

  onConfirmPendingAction(): void {
    const confirmation = this.pendingConfirmation;
    this.pendingConfirmation = null;
    if (confirmation === null) {
      return;
    }
    const site = this.requireSite();
    const postsEp = this.serviceProvider.getService(site).posts();
    if (confirmation.type === 'TRASH') {
      if (this.checkNetwork()) {
        postsEp.trashPost(PostEndpointType.POSTS, confirmation.postId, (res: WpRequestResult<boolean>) => {
          this.onMutationResult(res, 'post_rs_trashed', 'post_rs_error_trash');
        });
      }
    } else if (confirmation.type === 'DELETE') {
      if (this.checkNetwork()) {
        postsEp.deletePostPermanently(PostEndpointType.POSTS, confirmation.postId, (res: WpRequestResult<boolean>) => {
          this.onMutationResult(res, 'post_rs_deleted', 'post_rs_error_delete');
        });
      }
    } else if (confirmation.type === 'MOVE_TO_DRAFT') {
      this.moveToDraftAndEdit(confirmation.postId);
    }
  }

  onDismissPendingAction(): void {
    this.pendingConfirmation = null;
  }

  private onMutationResult(res: WpRequestResult<boolean>, successKey: string, errorKey: string): void {
    if (res.isSuccess) {
      this.onSnackbar(new SnackbarMessage(successKey));
    } else {
      this.onSnackbar(new SnackbarMessage(this.friendlyErrorMessage(toRsException(res), errorKey)));
    }
  }

  private moveToDraftAndEdit(postId: number): void {
    if (!this.checkNetwork()) {
      return;
    }
    const site = this.requireSite();
    this.updateTabUiState(PostRsListTab.TRASHED, (s: RsTabUiState<PostRsUiModel>) => {
      s.isRefreshing = true;
    });
    this.serviceProvider.getService(site).posts().updatePost(PostEndpointType.POSTS, postId, RsPostStatus.DRAFT,
      (res: WpRequestResult<boolean>) => {
        if (res.isSuccess) {
          const existing = this.findPost(postId);
          this.fluxCBridge.fetchAndBridgePost(postId, site, existing !== null ? existing.lastModified : null,
            (post: PostModel | null) => {
              this.updateTabUiState(PostRsListTab.TRASHED, (s: RsTabUiState<PostRsUiModel>) => {
                s.isRefreshing = false;
              });
              if (post !== null) {
                this.onEvent(new PostRsListEvent('EditPost', site, post));
              } else {
                this.onEvent(new PostRsListEvent('ShowToast', null, null, 0, 0, '', '', 'post_rs_moved_to_draft'));
              }
            });
        } else {
          this.updateTabUiState(PostRsListTab.TRASHED, (s: RsTabUiState<PostRsUiModel>) => {
            s.isRefreshing = false;
          });
          this.onSnackbar(new SnackbarMessage(this.friendlyErrorMessage(toRsException(res), 'post_rs_error_update_status')));
        }
      });
  }

  private duplicatePost(remotePostId: number): void {
    if (!this.checkNetwork()) {
      return;
    }
    const site = this.requireSite();
    this.isOpeningPost = true;
    const existing = this.findPost(remotePostId);
    let completed = false;
    const handle = this.fluxCBridge.fetchAndBridgePost(remotePostId, site, existing !== null ? existing.lastModified : null,
      (postToCopy: PostModel | null, error: RsApiException | null) => {
        completed = true;
        this.openingJob = null;
        this.isOpeningPost = false;
        if (postToCopy !== null) {
          const newPost = this.postStore.instantiatePostModel(site, false, postToCopy.title, postToCopy.content,
            'draft', postToCopy.categoryIdList, postToCopy.postFormat, true);
          this.onEvent(new PostRsListEvent('EditPost', site, newPost));
        } else {
          this.onSnackbar(new SnackbarMessage(this.friendlyErrorMessage(error, 'post_not_found')));
        }
      });
    if (!completed) {
      this.openingJob = handle;
    }
  }

  private bridgeAndOpen(remotePostId: number, blaze: boolean): void {
    if (!this.checkNetwork()) {
      return;
    }
    const site = this.requireSite();
    this.isOpeningPost = true;
    const existing = this.findPost(remotePostId);
    let completed = false;
    const handle = this.fluxCBridge.fetchAndBridgePost(remotePostId, site, existing !== null ? existing.lastModified : null,
      (post: PostModel | null, error: RsApiException | null) => {
        completed = true;
        this.openingJob = null;
        this.isOpeningPost = false;
        if (post !== null) {
          this.onEvent(new PostRsListEvent(blaze ? 'PromoteWithBlaze' : 'EditPost', site, post));
        } else {
          this.onSnackbar(new SnackbarMessage(this.friendlyErrorMessage(error, 'post_not_found')));
        }
      });
    if (!completed) {
      this.openingJob = handle;
    }
  }

  cancelOpeningPost(): void {
    if (this.openingJob !== null) {
      this.openingJob.cancel();
      this.openingJob = null;
    }
    this.isOpeningPost = false;
  }

  private checkNetwork(): boolean {
    return checkNetworkAndNotify(this.onSnackbar, this.networkUtilsWrapper);
  }

  private friendlyErrorMessage(e: RsApiException | null = null, defaultKey: string | null = null): string {
    return RsErrorUtils.friendlyErrorMessage(e, defaultKey, this.networkUtilsWrapper);
  }

  private findPost(remotePostId: number): PostRsUiModel | null {
    const states = Array.from(this.tabStates.values());
    for (let i = 0; i < states.length; i++) {
      const items = states[i].items;
      for (let j = 0; j < items.length; j++) {
        if (items[j].remoteId === remotePostId) {
          return items[j];
        }
      }
    }
    return null;
  }

  private getMenuActions(tab: PostRsListTab, hasPassword: boolean, commentsOpen: boolean): PostRsMenuAction[] {
    const site = this.requireSite();
    const out: PostRsMenuAction[] = [];
    if (tab === PostRsListTab.PUBLISHED) {
      out.push(PostRsMenuAction.SETTINGS, PostRsMenuAction.VIEW, PostRsMenuAction.READ, PostRsMenuAction.MOVE_TO_DRAFT,
        PostRsMenuAction.DUPLICATE, PostRsMenuAction.SHARE);
      if (!hasPassword && this.blazeFeatureUtils.isSiteBlazeEligible(site)) {
        out.push(PostRsMenuAction.BLAZE);
      }
      if (site.isUsingWpComRestApi && site.hasCapabilityViewStats) {
        out.push(PostRsMenuAction.STATS);
      }
      if (commentsOpen) {
        out.push(PostRsMenuAction.COMMENTS);
      }
      out.push(PostRsMenuAction.TRASH);
    } else if (tab === PostRsListTab.DRAFTS) {
      out.push(PostRsMenuAction.SETTINGS, PostRsMenuAction.VIEW, PostRsMenuAction.READ);
      if (site.hasCapabilityPublishPosts) {
        out.push(PostRsMenuAction.PUBLISH);
      }
      out.push(PostRsMenuAction.DUPLICATE, PostRsMenuAction.SHARE, PostRsMenuAction.TRASH);
    } else if (tab === PostRsListTab.SCHEDULED) {
      out.push(PostRsMenuAction.SETTINGS, PostRsMenuAction.VIEW, PostRsMenuAction.READ, PostRsMenuAction.SHARE,
        PostRsMenuAction.TRASH);
    } else {
      out.push(PostRsMenuAction.MOVE_TO_DRAFT, PostRsMenuAction.DELETE_PERMANENTLY);
    }
    return out;
  }

  private tabForStatus(status: RsPostStatus | null): PostRsListTab {
    if (status === null) {
      return PostRsListTab.PUBLISHED;
    }
    for (let i = 0; i < ALL_POST_RS_TABS.length; i++) {
      const tab = ALL_POST_RS_TABS[i];
      const statuses = tabStatuses(tab);
      if (statuses.some((s: RsPostStatus) => s.value === status.value)) {
        return tab;
      }
    }
    return PostRsListTab.PUBLISHED;
  }

  private clearCollections(): void {
    this.collectionScope.reset();
    this.collections.forEach((col: ObservablePostCollection) => col.close());
    this.collections.clear();
    this.initializingTabs = [];
    this.userRefreshingTabs = [];
    this.refreshJobs.clear();
    this.fetchedTabs = [];
    this.authorNames.clear();
    this.visiblePostIds.clear();
    this.viewCounts.clear();
    this.commentCountCache.clear();
    this.featuredImages.clear();
    this.inFlightCommentCounts = [];
    this.tabStates = new Map<PostRsListTab, RsTabUiState<PostRsUiModel>>();
  }

  initTab(tab: PostRsListTab): void {
    if (this.collections.has(tab) || this.initializingTabs.includes(tab) || this.isOutsideSearch(tab)) {
      return;
    }
    this.initializingTabs.push(tab);
    this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
      s.items = [];
      s.isLoading = true;
      s.isRefreshing = false;
      s.isLoadingMore = false;
      s.canLoadMore = false;
      s.error = null;
      s.isAuthError = false;
    });

    const site = this.requireSite();
    const query = this.searchQuery;
    const acc = this.accountStore.getAccount();
    const authorIds: number[] = this.authorFilter === AuthorFilterSelection.ME && acc !== null && acc.userId !== 0
      ? [acc.userId]
      : [];
    const filter = new PostListFilter(
      query.trim().length > 0 ? allPostStatuses() : tabStatuses(tab),
      tabOrder(tab),
      query.trim().length > 0 ? query : null,
      authorIds
    );
    const collection = this.serviceProvider.getService(site).posts().getObservablePostMetadataCollectionWithEditContext(
      PostEndpointType.POSTS,
      filter,
      PostRsListViewModel.PAGE_SIZE
    );
    this.collections.set(tab, collection);
    this.initializingTabs = this.initializingTabs.filter((t: PostRsListTab) => t !== tab);
    collection.addDataObserver(() => this.loadItemsForTab(tab));
    collection.addListInfoObserver(() => this.updateListInfoForTab(tab));
    this.loadItemsForTab(tab);
    this.refreshTab(tab, false);
  }

  private isOutsideSearch(tab: PostRsListTab): boolean {
    return this.isSearchActive && (tab !== this.activeSearchTab || this.searchQuery.length < MIN_SEARCH_QUERY_LENGTH);
  }

  refreshTab(tab: PostRsListTab, isUserRefresh: boolean = false): void {
    const collection = this.collections.get(tab);
    if (collection === undefined) {
      this.initTab(tab);
      return;
    }
    if (isUserRefresh) {
      this.restClient.clearCaches();
      if (!this.userRefreshingTabs.includes(tab)) {
        this.userRefreshingTabs.push(tab);
      }
      this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
        s.isRefreshing = true;
        s.error = null;
      });
    } else {
      this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
        s.isLoading = RsTabLoading.onRefreshStarted(s.items.length > 0, this.fetchedTabs.includes(tab));
        s.error = null;
      });
    }
    if (!this.networkUtilsWrapper.isNetworkAvailable()) {
      this.onRefreshFailed(tab, null, isUserRefresh);
    } else if (!this.refreshJobs.deferIfRunning(tab, isUserRefresh)) {
      this.startRefresh(tab, collection, isUserRefresh);
    }
  }

  private startRefresh(tab: PostRsListTab, collection: ObservablePostCollection, isUserRefresh: boolean): void {
    const handle = new RefreshHandle();
    this.refreshJobs.onStarted(tab, handle);
    const genAtStart = this.collectionScope.generation;
    this.viewCounts.invalidateUnresolved();
    const toRemove: number[] = [];
    this.commentCountCache.forEach((v: number | null, k: number) => {
      if (v === null) {
        toRemove.push(k);
      }
    });
    for (let i = 0; i < toRemove.length; i++) {
      this.commentCountCache.delete(toRemove[i]);
    }
    this.featuredImages.invalidateUnresolved();
    this.authorNames.invalidateUnresolved();
    let completed = false;
    let reqHandle: Cancellable | null = null;
    const raw = collection.refresh((res: WpRequestResult<boolean>) => {
      completed = true;
      if (reqHandle !== null) {
        this.collectionScope.untrack(reqHandle);
      }
      if (this.collectionScope.generation !== genAtStart) {
        return;
      }
      if (res.isSuccess) {
        if (!this.fetchedTabs.includes(tab)) {
          this.fetchedTabs.push(tab);
        }
        this.userRefreshingTabs = this.userRefreshingTabs.filter((t: PostRsListTab) => t !== tab);
        this.loadItemsForTab(tab);
        this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
          s.isLoading = false;
          s.isRefreshing = false;
        });
        this.retryMetricsForVisibleRows(tab);
      } else {
        this.onRefreshFailed(tab, toRsException(res), isUserRefresh);
      }
      const replayAsUser = this.refreshJobs.onFinished(tab);
      if (replayAsUser !== null) {
        this.refreshTab(tab, replayAsUser);
      }
    });
    if (!completed) {
      reqHandle = this.collectionScope.track(raw);
    }
  }

  private onRefreshFailed(tab: PostRsListTab, e: RsApiException | null, showSnackbar: boolean = true): void {
    this.userRefreshingTabs = this.userRefreshingTabs.filter((t: PostRsListTab) => t !== tab);
    const message = this.friendlyErrorMessage(e);
    const authError = RsErrorUtils.isAuthError(e);
    if (this.getTabUiState(tab).items.length > 0) {
      this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
        s.isLoading = false;
        s.isRefreshing = false;
        s.error = null;
      });
      if (showSnackbar) {
        sendWithRetry(this.onSnackbar, message, authError, () => this.refreshTab(tab, true));
      }
    } else {
      this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
        s.isLoading = false;
        s.isRefreshing = false;
        s.error = message;
        s.isAuthError = authError;
      });
    }
  }

  loadMorePosts(tab: PostRsListTab): void {
    const collection = this.collections.get(tab);
    if (collection === undefined) {
      return;
    }
    const current = this.getTabUiState(tab);
    if (current.isLoadingMore || current.isRefreshing || !current.canLoadMore) {
      return;
    }
    this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
      s.isLoadingMore = true;
    });
    const genAtStart = this.collectionScope.generation;
    let completed = false;
    let reqHandle: Cancellable | null = null;
    const raw = collection.loadNextPage((res: WpRequestResult<boolean>) => {
      completed = true;
      if (reqHandle !== null) {
        this.collectionScope.untrack(reqHandle);
      }
      if (this.collectionScope.generation !== genAtStart) {
        return;
      }
      if (!res.isSuccess) {
        const e = toRsException(res);
        if (RsErrorUtils.isPastLastPage(e)) {
          this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
            s.isLoadingMore = false;
            s.canLoadMore = false;
          });
        } else {
          this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
            s.isLoadingMore = false;
          });
          this.onSnackbar(new SnackbarMessage(this.friendlyErrorMessage(e)));
        }
      }
    });
    if (!completed) {
      reqHandle = this.collectionScope.track(raw);
    }
  }

  private loadItemsForTab(tab: PostRsListTab): void {
    const collection = this.collections.get(tab);
    if (collection === undefined) {
      return;
    }
    const isSearch = this.isSearching;
    const nowMs = this.mainScheduler.currentTimeMillis();
    const rawItems = collection.loadItems();
    const existingPosts = this.getTabUiState(tab).items;
    const uiModels: PostRsUiModel[] = [];
    for (let i = 0; i < rawItems.length; i++) {
      const item = rawItems[i];
      const baseModel = postItemStateToContentItem<PostRsMenuAction>(item.state, item.id, nowMs, PostRsListViewModel.NOW_LABEL, isSearch);
      const effectiveTab = isSearch ? this.tabForStatus(baseModel.status) : tab;
      const existing = existingPosts.find((p: PostRsUiModel) => p.remoteId === baseModel.remoteId);
      const model = this.featuredImages.carryOver(baseModel, existing);
      model.actions = this.getMenuActions(effectiveTab, model.hasPassword, model.commentsOpen);
      model.authorDisplayName = (model.authorId !== 0 && existing !== undefined && model.authorId === existing.authorId)
        ? existing.authorDisplayName : null;
      model.viewCount = this.viewCounts.countFor(model.remoteId);
      const cc = this.commentCountCache.get(model.remoteId);
      model.commentCount = cc !== undefined ? cc : null;
      model.areMetricsPending = this.expectsMetrics(tab) && !isSearch && this.isAnyMetricOutstanding(model.remoteId);
      uiModels.push(model);
    }
    this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
      s.items = uiModels;
      s.isLoading = RsTabLoading.onItemsLoaded(s.isLoading, uiModels.length > 0);
      s.error = null;
    });
    const site = this.requireSite();
    this.featuredImages.resolve(tab, site, uiModels);
    this.authorNames.resolve(tab, site, uiModels);
  }

  private applyFeaturedImages(tab: PostRsListTab, images: Map<number, FeaturedImageUrls>): void {
    this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
      s.items = s.items.map((post: PostRsUiModel) => this.featuredImages.withImage(post, images));
    });
  }

  private applyAuthorNames(tab: PostRsListTab, names: Map<number, string>): void {
    this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
      s.items = s.items.map((post: PostRsUiModel) => {
        const n = names.get(post.authorId);
        if (n !== undefined) {
          const copy = post.copy();
          copy.authorDisplayName = n;
          return copy;
        }
        return post;
      });
    });
  }

  onDensityToggled(tab: PostRsListTab): void {
    const next = densityOf(!isDensityCondensed(this.density));
    this.density = next;
    this.appPrefsWrapper.setIsContentListCondensed(isDensityCondensed(next));
    this.loadItemsForTab(tab);
    if (!isDensityCondensed(next)) {
      this.retryMetricsForVisibleRows(tab);
    }
  }

  private expectsMetrics(tab: PostRsListTab): boolean {
    return tab === PostRsListTab.PUBLISHED && !isDensityCondensed(this.density);
  }

  private get isSearching(): boolean {
    return this.searchQuery.trim().length > 0;
  }

  private isAnyMetricOutstanding(postId: number): boolean {
    return !this.commentCountCache.has(postId) || (this.canFetchViewCounts && this.viewCounts.isOutstanding(postId));
  }

  onRowsVisible(tab: PostRsListTab, postIds: number[]): void {
    this.visiblePostIds.record(tab, postIds);
    if (!this.expectsMetrics(tab) || this.isSearching) {
      return;
    }
    this.fetchCommentCounts(tab, postIds);
    this.fetchViewCounts(tab, postIds);
  }

  private fetchViewCounts(tab: PostRsListTab, postIds: number[]): void {
    const acc = this.accountStore.getAccount();
    const hasAccessToken = acc !== null && acc.accessToken !== null && acc.accessToken.length > 0;
    if (!this.canFetchViewCounts || !hasAccessToken) {
      return;
    }
    this.viewCounts.fetch(tab, this.requireSite().siteId, postIds);
  }

  private fetchCommentCounts(tab: PostRsListTab, postIds: number[]): void {
    const wanted: number[] = [];
    for (let i = 0; i < postIds.length; i++) {
      const id = postIds[i];
      if (!this.commentCountCache.has(id) && !this.inFlightCommentCounts.includes(id) && !wanted.includes(id)) {
        wanted.push(id);
        this.inFlightCommentCounts.push(id);
      }
    }
    if (wanted.length === 0) {
      return;
    }
    const genAtStart = this.collectionScope.generation;
    let completed = false;
    let handle: Cancellable | null = null;
    const raw = this.commentCountFetcher.fetchCommentCounts(this.requireSite(), wanted,
      (counts: Map<number, number>) => {
        completed = true;
        if (handle !== null) {
          this.collectionScope.untrack(handle);
        }
        this.inFlightCommentCounts = this.inFlightCommentCounts.filter((id: number) => !wanted.includes(id));
        if (this.collectionScope.generation !== genAtStart) {
          return;
        }
        for (let i = 0; i < wanted.length; i++) {
          const id = wanted[i];
          const c = counts.get(id);
          this.commentCountCache.set(id, c !== undefined ? c : null);
        }
        this.applyMetrics(tab, wanted);
      });
    if (!completed) {
      handle = this.collectionScope.track(raw);
    }
  }

  private retryMetricsForVisibleRows(tab: PostRsListTab): void {
    const visible = this.visiblePostIds.visible(tab);
    if (visible.length === 0) {
      return;
    }
    this.onRowsVisible(tab, visible.slice());
  }

  private applyMetrics(tab: PostRsListTab, postIds: number[]): void {
    this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
      s.items = s.items.map((post: PostRsUiModel) => {
        if (postIds.includes(post.remoteId)) {
          const copy = post.copy();
          copy.viewCount = this.viewCounts.countFor(post.remoteId);
          const cc = this.commentCountCache.get(post.remoteId);
          copy.commentCount = cc !== undefined ? cc : null;
          copy.areMetricsPending = !this.isSearching && this.isAnyMetricOutstanding(post.remoteId);
          return copy;
        }
        return post;
      });
    });
  }

  private updateListInfoForTab(tab: PostRsListTab): void {
    const collection = this.collections.get(tab);
    if (collection === undefined) {
      return;
    }
    const listInfo = collection.listInfo();
    const morePages = listInfo !== null ? listInfo.hasMorePages : false;
    const fetchingFirstPage = listInfo !== null && listInfo.state === CollectionListState.FETCHING_FIRST_PAGE;
    const isUserRefresh = this.userRefreshingTabs.includes(tab);
    if (!fetchingFirstPage) {
      this.userRefreshingTabs = this.userRefreshingTabs.filter((t: PostRsListTab) => t !== tab);
    }
    const isError = listInfo !== null && listInfo.state === CollectionListState.ERROR;
    const hasPosts = this.getTabUiState(tab).items.length > 0;
    const errorMessage = isError ? this.friendlyErrorMessage() : null;

    if (isError && hasPosts) {
      this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
        s.isLoading = false;
        s.isRefreshing = false;
        s.isLoadingMore = false;
        s.canLoadMore = morePages;
        s.error = null;
      });
    } else {
      this.updateTabUiState(tab, (s: RsTabUiState<PostRsUiModel>) => {
        s.isLoading = RsTabLoading.onListInfoChanged(s.isLoading, fetchingFirstPage, s.items.length > 0, this.fetchedTabs.includes(tab));
        s.isRefreshing = isUserRefresh && fetchingFirstPage;
        s.isLoadingMore = listInfo !== null && listInfo.state === CollectionListState.FETCHING_NEXT_PAGE;
        s.canLoadMore = morePages;
        s.error = errorMessage;
      });
    }
  }

  showDateGroupsFor(tab: PostRsListTab): boolean {
    return tab !== PostRsListTab.SCHEDULED && !this.isSearching;
  }

  rowActionsFor(post: PostRsUiModel): ContentListRowActions<PostRsMenuAction> {
    return toContentListRowActions<PostRsMenuAction>(
      post.actions,
      post.isTrashed ? null : () => {},
      !isDensityCondensed(this.density),
      (_a: PostRsMenuAction) => {}
    );
  }

  private getTabUiState(tab: PostRsListTab): RsTabUiState<PostRsUiModel> {
    const existing = this.tabStates.get(tab);
    if (existing !== undefined) {
      return existing;
    }
    const def = new RsTabUiState<PostRsUiModel>();
    def.isLoading = true;
    return def;
  }

  private updateTabUiState(tab: PostRsListTab, mutator: TabMutator): void {
    const next = this.getTabUiState(tab).copy();
    mutator(next);
    const map = new Map<PostRsListTab, RsTabUiState<PostRsUiModel>>(this.tabStates);
    map.set(tab, next);
    this.tabStates = map;
  }
}
