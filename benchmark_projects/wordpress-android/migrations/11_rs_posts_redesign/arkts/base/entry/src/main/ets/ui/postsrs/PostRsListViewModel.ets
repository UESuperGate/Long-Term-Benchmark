/*
 * ArkTS port of ui/postsrs/PostRsListViewModel.kt (WordPress Android 27.0): pre-redesign posts list
 * with tabs, paging, debounced search, author filter, post actions, and FluxC editor bridge.
 */
import {
  AccountStore, AppPrefsWrapper, AuthorFilterSelection, BlazeFeatureUtils, Cancellable, CollectionListState,
  MainScheduler, NetworkUtilsWrapper, ObservablePostCollection, PostEndpointType, PostListFilter, PostModel,
  PostStore, RsApiException, RsPostStatus, SiteModel, SnackbarMessage, WpRequestResult, WpServiceProvider
} from '../../sdk/Sdk';
import { PostRsRestClient } from './data/PostRsRestClient';
import { PostRsErrorUtils, PostRsFluxCBridge, PostRsListEvent, toRsException } from './PostRsHelpers';
import { ALL_POST_RS_TABS, allPostStatuses, PostRsListTab, tabOrder, tabStatuses } from './PostRsListTab';
import {
  PendingConfirmation, postItemStateToUiModel, PostRsMenuAction, PostRsUiModel, PostTabUiState
} from './PostRsListUiState';

export type PostEventSink = (event: PostRsListEvent) => void;
export type PostSnackbarSink = (message: SnackbarMessage) => void;
type TabMutator = (state: PostTabUiState) => void;

export class PostRsListViewModel {
  private static readonly PAGE_SIZE: number = 20;
  private static readonly SEARCH_DEBOUNCE_MS: number = 250;
  private static readonly MIN_SEARCH_QUERY_LENGTH: number = 3;
  private static readonly THUMBNAIL_SIZE_DP: number = 64;

  tabStates: Map<PostRsListTab, PostTabUiState> = new Map<PostRsListTab, PostTabUiState>();
  isOpeningPost: boolean = false;
  isSearchActive: boolean = false;
  searchQuery: string = '';
  pendingConfirmation: PendingConfirmation | null = null;
  avatarUrl: string | null;
  isAuthorFilterSupported: boolean;
  authorFilter: AuthorFilterSelection;

  private selectedSite: SiteModel | null;
  private serviceProvider: WpServiceProvider;
  private restClient: PostRsRestClient;
  private postStore: PostStore;
  private fluxCBridge: PostRsFluxCBridge;
  private blazeFeatureUtils: BlazeFeatureUtils;
  private networkUtilsWrapper: NetworkUtilsWrapper;
  private accountStore: AccountStore;
  private appPrefsWrapper: AppPrefsWrapper;
  private mainScheduler: MainScheduler;
  private onEvent: PostEventSink;
  private onSnackbar: PostSnackbarSink;

  private activeSearchTab: PostRsListTab = PostRsListTab.PUBLISHED;
  private collections: Map<PostRsListTab, ObservablePostCollection> = new Map<PostRsListTab, ObservablePostCollection>();
  private initializingTabs: PostRsListTab[] = [];
  private userRefreshingTabs: PostRsListTab[] = [];
  private resolveImageJobs: Map<PostRsListTab, Cancellable> = new Map<PostRsListTab, Cancellable>();
  private resolveAuthorJobs: Map<PostRsListTab, Cancellable> = new Map<PostRsListTab, Cancellable>();
  private searchDebounceJob: Cancellable | null = null;

  constructor(
    selectedSite: SiteModel | null,
    serviceProvider: WpServiceProvider,
    restClient: PostRsRestClient,
    postStore: PostStore,
    fluxCBridge: PostRsFluxCBridge,
    blazeFeatureUtils: BlazeFeatureUtils,
    networkUtilsWrapper: NetworkUtilsWrapper,
    accountStore: AccountStore,
    appPrefsWrapper: AppPrefsWrapper,
    mainScheduler: MainScheduler,
    onEvent: PostEventSink,
    onSnackbar: PostSnackbarSink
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
    this.onEvent = onEvent;
    this.onSnackbar = onSnackbar;

    const acc = accountStore.getAccount();
    this.avatarUrl = acc !== null ? acc.avatarUrl : null;
    this.isAuthorFilterSupported = selectedSite !== null &&
      selectedSite.isUsingWpComRestApi &&
      selectedSite.hasCapabilityEditOthersPosts &&
      selectedSite.isSingleUserSite === false;
    this.authorFilter = this.isAuthorFilterSupported
      ? appPrefsWrapper.getPostListAuthorSelection()
      : AuthorFilterSelection.EVERYONE;

    if (selectedSite === null) {
      onEvent(new PostRsListEvent('ShowToast', null, null, 0, 0, '', '', 'blog_not_found'));
      onEvent(new PostRsListEvent('Finish'));
    }
  }

  private requireSite(): SiteModel {
    if (this.selectedSite === null) {
      throw new Error('No selected site');
    }
    return this.selectedSite;
  }

  openPost(remotePostId: number, tab: PostRsListTab): void {
    if (this.isOpeningPost) {
      return;
    }
    if (tab === PostRsListTab.TRASHED) {
      this.pendingConfirmation = new PendingConfirmation('MOVE_TO_DRAFT', remotePostId);
      return;
    }
    this.bridgeAndOpen(remotePostId, false);
  }

  refreshAllTabs(): void {
    this.restClient.clearCaches();
    const tabs = Array.from(this.collections.keys());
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
    this.searchDebounceJob = this.mainScheduler.postDelayed(PostRsListViewModel.SEARCH_DEBOUNCE_MS, () => {
      this.searchDebounceJob = null;
      if (this.searchQuery.length >= PostRsListViewModel.MIN_SEARCH_QUERY_LENGTH) {
        this.clearCollections();
        const nextMap = new Map<PostRsListTab, PostTabUiState>();
        for (let i = 0; i < ALL_POST_RS_TABS.length; i++) {
          const s = new PostTabUiState();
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
    switch (action) {
      case PostRsMenuAction.SETTINGS:
        this.onEvent(new PostRsListEvent('OpenPostSettings', null, null, remotePostId));
        break;
      case PostRsMenuAction.VIEW:
        if (post !== null) {
          this.onEvent(new PostRsListEvent('ViewPost', null, null, 0, 0, post.link));
        }
        break;
      case PostRsMenuAction.READ:
        this.onEvent(new PostRsListEvent('ReadPost', null, null, remotePostId, site.siteId));
        break;
      case PostRsMenuAction.SHARE:
        if (post !== null) {
          this.onEvent(new PostRsListEvent('SharePost', null, null, 0, 0, post.link, post.title));
        }
        break;
      case PostRsMenuAction.BLAZE:
        this.bridgeAndOpen(remotePostId, true);
        break;
      case PostRsMenuAction.STATS:
        this.onEvent(new PostRsListEvent('ViewStats', site, null, remotePostId, site.siteId, post !== null ? post.link : '', post !== null ? post.title : ''));
        break;
      case PostRsMenuAction.COMMENTS:
        this.onEvent(new PostRsListEvent('ViewComments', null, null, remotePostId, site.siteId));
        break;
      case PostRsMenuAction.TRASH:
        this.pendingConfirmation = new PendingConfirmation('TRASH', remotePostId);
        break;
      case PostRsMenuAction.DELETE_PERMANENTLY:
        this.pendingConfirmation = new PendingConfirmation('DELETE', remotePostId);
        break;
      case PostRsMenuAction.PUBLISH:
        if (this.checkNetwork()) {
          postsEp.updatePost(PostEndpointType.POSTS, remotePostId, RsPostStatus.PUBLISH, (res: WpRequestResult<boolean>) => {
            this.onMutationResult(res, 'post_rs_published', 'post_rs_error_update_status');
          });
        }
        break;
      case PostRsMenuAction.MOVE_TO_DRAFT:
        if (this.checkNetwork()) {
          postsEp.updatePost(PostEndpointType.POSTS, remotePostId, RsPostStatus.DRAFT, (res: WpRequestResult<boolean>) => {
            this.onMutationResult(res, 'post_rs_moved_to_draft', 'post_rs_error_update_status');
          });
        }
        break;
      case PostRsMenuAction.DUPLICATE:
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
    this.updateTabUiState(PostRsListTab.TRASHED, (s: PostTabUiState) => {
      s.isRefreshing = true;
    });
    this.serviceProvider.getService(site).posts().updatePost(PostEndpointType.POSTS, postId, RsPostStatus.DRAFT,
      (res: WpRequestResult<boolean>) => {
        if (res.isSuccess) {
          const existing = this.findPost(postId);
          this.fluxCBridge.fetchAndBridge(postId, site, existing !== null ? existing.lastModified : null,
            (post: PostModel | null) => {
              this.updateTabUiState(PostRsListTab.TRASHED, (s: PostTabUiState) => {
                s.isRefreshing = false;
              });
              if (post !== null) {
                this.onEvent(new PostRsListEvent('EditPost', site, post));
              } else {
                this.onEvent(new PostRsListEvent('ShowToast', null, null, 0, 0, '', '', 'post_rs_moved_to_draft'));
              }
            });
        } else {
          this.updateTabUiState(PostRsListTab.TRASHED, (s: PostTabUiState) => {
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
    this.fluxCBridge.fetchAndBridge(remotePostId, site, existing !== null ? existing.lastModified : null,
      (postToCopy: PostModel | null, error: RsApiException | null) => {
        this.isOpeningPost = false;
        if (postToCopy !== null) {
          const newPost = this.postStore.instantiatePostModel(site, false, postToCopy.title, postToCopy.content,
            'draft', postToCopy.categoryIdList, postToCopy.postFormat, true);
          this.onEvent(new PostRsListEvent('EditPost', site, newPost));
        } else {
          this.onSnackbar(new SnackbarMessage(this.friendlyErrorMessage(error, 'post_not_found')));
        }
      });
  }

  private bridgeAndOpen(remotePostId: number, blaze: boolean): void {
    if (!this.checkNetwork()) {
      return;
    }
    const site = this.requireSite();
    this.isOpeningPost = true;
    const existing = this.findPost(remotePostId);
    this.fluxCBridge.fetchAndBridge(remotePostId, site, existing !== null ? existing.lastModified : null,
      (post: PostModel | null, error: RsApiException | null) => {
        this.isOpeningPost = false;
        if (post !== null) {
          this.onEvent(new PostRsListEvent(blaze ? 'PromoteWithBlaze' : 'EditPost', site, post));
        } else {
          this.onSnackbar(new SnackbarMessage(this.friendlyErrorMessage(error, 'post_not_found')));
        }
      });
  }

  private checkNetwork(): boolean {
    if (!this.networkUtilsWrapper.isNetworkAvailable()) {
      this.onSnackbar(new SnackbarMessage('no_network_message'));
      return false;
    }
    return true;
  }

  private friendlyErrorMessage(e: RsApiException | null = null, defaultKey: string | null = null): string {
    return PostRsErrorUtils.friendlyErrorMessage(e, defaultKey, this.networkUtilsWrapper);
  }

  private findPost(remotePostId: number): PostRsUiModel | null {
    const states = Array.from(this.tabStates.values());
    for (let i = 0; i < states.length; i++) {
      const posts = states[i].posts;
      for (let j = 0; j < posts.length; j++) {
        if (posts[j].remotePostId === remotePostId) {
          return posts[j];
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
    this.collections.forEach((col: ObservablePostCollection) => col.close());
    this.collections.clear();
    this.initializingTabs = [];
    this.userRefreshingTabs = [];
    this.resolveImageJobs.forEach((job: Cancellable) => job.cancel());
    this.resolveImageJobs.clear();
    this.resolveAuthorJobs.forEach((job: Cancellable) => job.cancel());
    this.resolveAuthorJobs.clear();
    this.tabStates = new Map<PostRsListTab, PostTabUiState>();
  }

  initTab(tab: PostRsListTab): void {
    if (this.collections.has(tab) || this.initializingTabs.includes(tab)) {
      return;
    }
    this.initializingTabs.push(tab);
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

  refreshTab(tab: PostRsListTab, isUserRefresh: boolean = false): void {
    const collection = this.collections.get(tab);
    if (collection === undefined) {
      return;
    }
    if (isUserRefresh) {
      this.restClient.clearCaches();
      if (!this.userRefreshingTabs.includes(tab)) {
        this.userRefreshingTabs.push(tab);
      }
      this.updateTabUiState(tab, (s: PostTabUiState) => {
        s.isRefreshing = true;
        s.error = null;
      });
    } else {
      this.updateTabUiState(tab, (s: PostTabUiState) => {
        s.error = null;
      });
    }
    collection.refresh((res: WpRequestResult<boolean>) => {
      if (!res.isSuccess) {
        const e = toRsException(res);
        this.userRefreshingTabs = this.userRefreshingTabs.filter((t: PostRsListTab) => t !== tab);
        const message = this.friendlyErrorMessage(e);
        if (this.getTabUiState(tab).posts.length > 0) {
          this.updateTabUiState(tab, (s: PostTabUiState) => {
            s.isLoading = false;
            s.isRefreshing = false;
            s.error = null;
          });
          const authError = PostRsErrorUtils.isAuthError(e);
          this.onSnackbar(new SnackbarMessage(message, [], authError ? null : 'retry',
            authError ? null : () => this.refreshTab(tab, false)));
        } else {
          this.updateTabUiState(tab, (s: PostTabUiState) => {
            s.isLoading = false;
            s.isRefreshing = false;
            s.error = message;
            s.isAuthError = PostRsErrorUtils.isAuthError(e);
          });
        }
      }
    });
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
    this.updateTabUiState(tab, (s: PostTabUiState) => {
      s.isLoadingMore = true;
    });
    collection.loadNextPage((res: WpRequestResult<boolean>) => {
      if (!res.isSuccess) {
        const e = toRsException(res);
        this.updateTabUiState(tab, (s: PostTabUiState) => {
          s.isLoadingMore = false;
        });
        this.onSnackbar(new SnackbarMessage(this.friendlyErrorMessage(e)));
      }
    });
  }

  private loadItemsForTab(tab: PostRsListTab): void {
    const collection = this.collections.get(tab);
    if (collection === undefined) {
      return;
    }
    const isSearch = this.searchQuery.trim().length > 0;
    const nowMs = this.mainScheduler.currentTimeMillis();
    const rawItems = collection.loadItems();
    const existingPosts = this.getTabUiState(tab).posts;
    const uiModels: PostRsUiModel[] = [];
    for (let i = 0; i < rawItems.length; i++) {
      const item = rawItems[i];
      const model = postItemStateToUiModel(item.state, item.id, nowMs, isSearch);
      const effectiveTab = isSearch ? this.tabForStatus(model.status) : tab;
      const existing = existingPosts.find((p: PostRsUiModel) => p.remotePostId === model.remotePostId);
      model.actions = this.getMenuActions(effectiveTab, model.hasPassword, model.commentsOpen);
      model.featuredImageUrl = (model.featuredImageId !== 0 && existing !== undefined && model.featuredImageId === existing.featuredImageId)
        ? existing.featuredImageUrl : null;
      model.authorDisplayName = (model.authorId !== 0 && existing !== undefined && model.authorId === existing.authorId)
        ? existing.authorDisplayName : null;
      uiModels.push(model);
    }
    this.updateTabUiState(tab, (s: PostTabUiState) => {
      s.posts = uiModels;
      s.isLoading = false;
      s.error = null;
    });
    this.resolveFeaturedImages(tab, uiModels);
    this.resolveAuthorNames(tab, uiModels);
  }

  private resolveFeaturedImages(tab: PostRsListTab, posts: PostRsUiModel[]): void {
    const unresolvedIds: number[] = [];
    for (let i = 0; i < posts.length; i++) {
      if (posts[i].featuredImageId !== 0 && posts[i].featuredImageUrl === null) {
        unresolvedIds.push(posts[i].featuredImageId);
      }
    }
    if (unresolvedIds.length === 0) {
      return;
    }
    const prev = this.resolveImageJobs.get(tab);
    if (prev !== undefined) {
      prev.cancel();
    }
    const handle = this.restClient.fetchMediaUrls(this.requireSite(), unresolvedIds, PostRsListViewModel.THUMBNAIL_SIZE_DP,
      (urls: Map<number, string>) => {
        if (urls.size === 0) {
          return;
        }
        this.updateTabUiState(tab, (s: PostTabUiState) => {
          s.posts = s.posts.map((post: PostRsUiModel) => {
            const u = urls.get(post.featuredImageId);
            if (u !== undefined) {
              const copy = post.copy();
              copy.featuredImageUrl = u;
              return copy;
            }
            return post;
          });
        });
      });
    this.resolveImageJobs.set(tab, handle);
  }

  private resolveAuthorNames(tab: PostRsListTab, posts: PostRsUiModel[]): void {
    if (!this.isAuthorFilterSupported || this.authorFilter === AuthorFilterSelection.ME) {
      return;
    }
    const unresolvedIds: number[] = [];
    for (let i = 0; i < posts.length; i++) {
      const aid = posts[i].authorId;
      if (aid !== 0 && posts[i].authorDisplayName === null && !unresolvedIds.includes(aid)) {
        unresolvedIds.push(aid);
      }
    }
    if (unresolvedIds.length === 0) {
      return;
    }
    const prev = this.resolveAuthorJobs.get(tab);
    if (prev !== undefined) {
      prev.cancel();
    }
    const handle = this.restClient.fetchUserDisplayNames(this.requireSite(), unresolvedIds,
      (names: Map<number, string>) => {
        if (names.size === 0) {
          return;
        }
        this.updateTabUiState(tab, (s: PostTabUiState) => {
          s.posts = s.posts.map((post: PostRsUiModel) => {
            const n = names.get(post.authorId);
            if (n !== undefined) {
              const copy = post.copy();
              copy.authorDisplayName = n;
              return copy;
            }
            return post;
          });
        });
      });
    this.resolveAuthorJobs.set(tab, handle);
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
    const hasPosts = this.getTabUiState(tab).posts.length > 0;
    const errorMessage = isError ? this.friendlyErrorMessage() : null;

    if (isError && hasPosts) {
      const authError = this.getTabUiState(tab).isAuthError;
      this.updateTabUiState(tab, (s: PostTabUiState) => {
        s.isLoading = false;
        s.isRefreshing = false;
        s.isLoadingMore = false;
        s.canLoadMore = morePages;
        s.error = null;
      });
      this.onSnackbar(new SnackbarMessage(errorMessage ?? '', [], authError ? null : 'retry',
        authError ? null : () => this.refreshTab(tab, false)));
    } else {
      this.updateTabUiState(tab, (s: PostTabUiState) => {
        s.isLoading = s.isLoading && fetchingFirstPage;
        s.isRefreshing = isUserRefresh && fetchingFirstPage;
        s.isLoadingMore = listInfo !== null && listInfo.state === CollectionListState.FETCHING_NEXT_PAGE;
        s.canLoadMore = morePages;
        s.error = errorMessage;
      });
    }
  }

  private getTabUiState(tab: PostRsListTab): PostTabUiState {
    const existing = this.tabStates.get(tab);
    if (existing !== undefined) {
      return existing;
    }
    const def = new PostTabUiState();
    def.isLoading = true;
    return def;
  }

  private updateTabUiState(tab: PostRsListTab, mutator: TabMutator): void {
    const next = this.getTabUiState(tab).copy();
    mutator(next);
    const map = new Map<PostRsListTab, PostTabUiState>(this.tabStates);
    map.set(tab, next);
    this.tabStates = map;
  }
}
