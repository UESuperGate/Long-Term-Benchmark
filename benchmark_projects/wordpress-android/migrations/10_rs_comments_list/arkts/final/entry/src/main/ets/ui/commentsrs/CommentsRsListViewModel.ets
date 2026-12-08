/*
 * ArkTS port of ui/commentsrs/CommentsRsListViewModel.kt (WordPress Android 27.0). Coroutine jobs are replaced by the
 * cancellable requests of the data source and the search debounce by the main-thread scheduler; post title resolution
 * and analytics are out of scope.
 */
import {
  Cancellable, CommentListParams, CommentStatus, MainScheduler, NetworkUtilsWrapper, SiteModel, SnackbarMessage
} from '../../sdk/Sdk';
import { CommentsRsDataSource, RsComment, RsCommentsPageResult, RsResult } from '../comments/unified/CommentsRsDataSource';
import {
  batchActions, CommentBrowsingSession, CommentRsUiModel, CommentsRsBatchAction, CommentsRsListTab, CommentsTabUiState,
  isEnabledFor, needsConfirmation, PendingConfirmation, queryStatus, targetStatus
} from './CommentsRsListUiState';

export type OpenCommentDetail = (site: SiteModel, remoteCommentId: number) => void;
export type SnackbarSink = (message: SnackbarMessage) => void;
type TabUpdate = (state: CommentsTabUiState) => void;

/** A request handle, registered as in flight only if its response did not arrive synchronously. */
class InFlight {
  request: Cancellable | null = null;
  completed: boolean = false;
}

export class SelectionActionState {
  action: CommentsRsBatchAction;
  enabled: boolean;

  constructor(action: CommentsRsBatchAction, enabled: boolean) {
    this.action = action;
    this.enabled = enabled;
  }
}

export class CommentsRsListViewModel {
  static readonly SEARCH_DEBOUNCE_MS: number = 250;
  static readonly MIN_SEARCH_QUERY_LENGTH: number = 3;
  tabStates: Map<CommentsRsListTab, CommentsTabUiState> = new Map<CommentsRsListTab, CommentsTabUiState>();
  isSearchActive: boolean = false;
  searchQuery: string = '';
  // Selection mode is active while this is non-empty.
  selectedIds: number[] = [];
  pendingConfirmation: PendingConfirmation | null = null;
  // The tab the pager last settled on.
  currentTab: CommentsRsListTab | null = null;
  private site: SiteModel;
  private commentsRsDataSource: CommentsRsDataSource;
  private networkUtilsWrapper: NetworkUtilsWrapper;
  private mainScheduler: MainScheduler;
  private commentBrowsingSession: CommentBrowsingSession;
  private onOpenCommentDetail: OpenCommentDetail;
  private onSnackbar: SnackbarSink;
  // Pagination cursors: the next-page params returned with each fetched page, per tab.
  private nextPageParams: Map<CommentsRsListTab, CommentListParams | null> = new Map<CommentsRsListTab, CommentListParams | null>();
  // Bumped whenever a first page is applied; a load-more result started before the bump is stale and discarded.
  private pageGenerations: Map<CommentsRsListTab, number> = new Map<CommentsRsListTab, number>();
  // The in-flight first-page fetch per tab, so overlapping refreshes don't duplicate it.
  private firstPageJobs: Map<CommentsRsListTab, Cancellable> = new Map<CommentsRsListTab, Cancellable>();
  // The in-flight load-more fetch per tab, so clearTabs() can cancel it.
  private loadMoreJobs: Map<CommentsRsListTab, Cancellable> = new Map<CommentsRsListTab, Cancellable>();
  private lastTrackedTab: CommentsRsListTab | null = null;
  // Bumped by clearTabs(): batch moderation skips its completion-time state writes when it moved.
  private clearGeneration: number = 0;
  // The search query pipeline: trim + distinctUntilChanged, immediate clear, then a debounced fetch.
  private lastNormalizedQuery: string = '';
  private debounceJob: Cancellable | null = null;

  constructor(site: SiteModel, commentsRsDataSource: CommentsRsDataSource, networkUtilsWrapper: NetworkUtilsWrapper,
    mainScheduler: MainScheduler, commentBrowsingSession: CommentBrowsingSession, onOpenCommentDetail: OpenCommentDetail,
    onSnackbar: SnackbarSink) {
    this.site = site;
    this.commentsRsDataSource = commentsRsDataSource;
    this.networkUtilsWrapper = networkUtilsWrapper;
    this.mainScheduler = mainScheduler;
    this.commentBrowsingSession = commentBrowsingSession;
    this.onOpenCommentDetail = onOpenCommentDetail;
    this.onSnackbar = onSnackbar;
  }

  onSearchOpen(): void {
    this.onClearSelection();
    this.isSearchActive = true;
    this.clearTabs();
  }

  onSearchQueryChanged(query: string): void {
    this.searchQuery = query;
    this.onQueryEmitted(query);
  }

  private onQueryEmitted(query: string): void {
    // Trim + dedupe so whitespace-only edits neither clear nor refetch.
    const normalized = query.trim();
    if (normalized === this.lastNormalizedQuery) {
      return;
    }
    this.lastNormalizedQuery = normalized;
    // Clear immediately on any change: displayed rows always belong to the last executed search.
    if (this.isSearchActive) {
      this.clearTabs();
    }
    if (this.debounceJob !== null) {
      this.debounceJob.cancel();
    }
    this.debounceJob = this.mainScheduler.postDelayed(CommentsRsListViewModel.SEARCH_DEBOUNCE_MS, () => {
      this.debounceJob = null;
      if (this.isSearchable(normalized)) {
        this.initTab(this.currentTab ?? CommentsRsListTab.ALL);
      }
    });
  }

  /** Closes search mode: clears the query and immediately re-initializes [activeTab] without debounce delay. */
  onSearchClose(activeTab: CommentsRsListTab): void {
    this.onClearSelection();
    this.isSearchActive = false;
    this.searchQuery = '';
    this.onQueryEmitted('');
    this.clearTabs();
    this.initTab(activeTab);
  }

  /** Drops every tab's rows and pagination bookkeeping, cancelling every in-flight fetch. */
  private clearTabs(): void {
    this.clearGeneration++;
    this.firstPageJobs.forEach((job: Cancellable) => job.cancel());
    this.firstPageJobs.clear();
    this.loadMoreJobs.forEach((job: Cancellable) => job.cancel());
    this.loadMoreJobs.clear();
    this.nextPageParams.clear();
    this.pageGenerations.clear();
    this.tabStates = new Map<CommentsRsListTab, CommentsTabUiState>();
  }

  /** Loads the first page for [tab] unless it's already initialized. */
  initTab(tab: CommentsRsListTab): void {
    if (this.tabStates.has(tab)) {
      return;
    }
    // While a search is open with a below-minimum query, the screen shows the idle state.
    if (this.isSearchActive && !this.isSearchable(this.searchQuery)) {
      return;
    }
    this.updateTabUiState(tab, (state: CommentsTabUiState) => {
      state.isLoading = true;
    });
    this.fetchFirstPage(tab, true);
  }

  /** Re-fetches the first page for [tab]; only a user-initiated refresh shows the refresh indicator. */
  refreshTab(tab: CommentsRsListTab, isUserRefresh: boolean = false): void {
    if (!this.tabStates.has(tab)) {
      return;
    }
    // A first page is already on its way; a second fetch would only duplicate the request.
    if (this.firstPageJobs.has(tab)) {
      return;
    }
    if (isUserRefresh) {
      this.onClearSelection();
    }
    this.updateTabUiState(tab, (state: CommentsTabUiState) => {
      state.isRefreshing = isUserRefresh;
      state.error = null;
    });
    this.fetchFirstPage(tab, isUserRefresh);
  }

  /** Refreshes every initialized tab; comments move between tabs when moderated. */
  refreshAllTabs(): void {
    for (const tab of Array.from(this.tabStates.keys())) {
      this.refreshTab(tab);
    }
  }

  /** Loads the next page for [tab] if there is one and nothing else is in flight. */
  loadMore(tab: CommentsRsListTab): void {
    this.loadMoreInternal(tab, 0);
  }

  private loadMoreInternal(tab: CommentsRsListTab, autoAdvanceDepth: number): void {
    const current = this.getTabUiState(tab);
    const params = this.nextPageParams.get(tab) ?? null;
    const isBusy = current.isLoading || current.isRefreshing || current.isLoadingMore;
    if (params === null || isBusy) {
      return;
    }
    this.updateTabUiState(tab, (state: CommentsTabUiState) => {
      state.isLoadingMore = true;
    });
    const generation = this.pageGenerations.get(tab);
    const job = new InFlight();
    job.request = this.commentsRsDataSource.fetchCommentsPage(this.site, params, (result: RsCommentsPageResult) => {
      job.completed = true;
      if (this.loadMoreJobs.get(tab) === job.request) {
        this.loadMoreJobs.delete(tab);
      }
      if (this.pageGenerations.get(tab) !== generation) {
        // A refresh replaced the list while this page was in flight, so its cursor is stale.
        if (this.tabStates.has(tab)) {
          this.updateTabUiState(tab, (state: CommentsTabUiState) => {
            state.isLoadingMore = false;
          });
        }
        return;
      }
      if (result.isSuccess) {
        const sizeBefore = this.getTabUiState(tab).comments.length;
        this.applyPage(tab, result, true);
        // When a page adds no rows the load-more trigger won't re-fire; advance to the next page directly.
        if (this.getTabUiState(tab).comments.length === sizeBefore && (this.nextPageParams.get(tab) ?? null) !== null &&
          autoAdvanceDepth < CommentBrowsingSession.MAX_AUTO_ADVANCE_PAGES) {
          this.loadMoreInternal(tab, autoAdvanceDepth + 1);
        }
      } else {
        this.updateTabUiState(tab, (state: CommentsTabUiState) => {
          state.isLoadingMore = false;
        });
        this.onSnackbar(new SnackbarMessage(this.errorMessage(result.message), [], 'retry', () => this.loadMore(tab)));
      }
    });
    if (!job.completed && job.request !== null) {
      this.loadMoreJobs.set(tab, job.request);
    }
  }

  /** Opens the rs comment detail for the tapped row, or toggles it while selecting. */
  onCommentClick(remoteCommentId: number): void {
    if (this.selectedIds.length > 0) {
      this.toggleSelection(remoteCommentId);
      return;
    }
    // Seed the detail's swipe pager with the current tab's comments and paging cursor.
    const tab = this.currentTab ?? CommentsRsListTab.ALL;
    const state = this.tabStates.get(tab);
    const ids = state !== undefined ? state.comments.map((comment: CommentRsUiModel) => comment.remoteCommentId) : [remoteCommentId];
    this.commentBrowsingSession.start(this.site, ids, this.nextPageParams.get(tab) ?? null);
    this.onOpenCommentDetail(this.site, remoteCommentId);
  }

  /** Enters selection mode with the long-pressed row selected. */
  onCommentLongClick(remoteCommentId: number): void {
    this.toggleSelection(remoteCommentId);
  }

  onClearSelection(): void {
    this.selectedIds = [];
  }

  /** Runs [action] on the selected comments, first asking for confirmation for the destructive ones. */
  onBatchAction(action: CommentsRsBatchAction, tab: CommentsRsListTab): void {
    const ids = this.selectedIds.slice();
    if (ids.length === 0) {
      return;
    }
    if (needsConfirmation(action)) {
      this.pendingConfirmation = new PendingConfirmation(action, ids);
    } else {
      this.performBatchModeration(ids, targetStatus(action), tab);
    }
  }

  onConfirmPendingAction(tab: CommentsRsListTab): void {
    const pending = this.pendingConfirmation;
    if (pending !== null) {
      this.performBatchModeration(pending.commentIds, targetStatus(pending.action), tab);
    }
    this.pendingConfirmation = null;
  }

  onDismissPendingAction(): void {
    this.pendingConfirmation = null;
  }

  /** The batch actions of the current selection, with whether each is enabled. */
  selectionActions(tab: CommentsRsListTab): SelectionActionState[] {
    if (this.selectedIds.length === 0) {
      return [];
    }
    const state = this.tabStates.get(tab);
    const statuses = (state !== undefined ? state.comments : [])
      .filter((comment: CommentRsUiModel) => this.selectedIds.includes(comment.remoteCommentId))
      .map((comment: CommentRsUiModel) => comment.status);
    return batchActions(tab).map((action: CommentsRsBatchAction) => new SelectionActionState(action, isEnabledFor(action, statuses)));
  }

  private toggleSelection(remoteCommentId: number): void {
    this.selectedIds = this.selectedIds.includes(remoteCommentId)
      ? this.selectedIds.filter((id: number) => id !== remoteCommentId)
      : this.selectedIds.concat([remoteCommentId]);
  }

  /** Applies [newStatus] to every comment in [ids] in parallel, then refreshes all initialized tabs. */
  private performBatchModeration(ids: number[], newStatus: CommentStatus, tab: CommentsRsListTab): void {
    if (!this.checkNetwork()) {
      return;
    }
    this.onClearSelection();
    this.updateTabUiState(tab, (state: CommentsTabUiState) => {
      state.isRefreshing = true;
    });
    const generationAtStart = this.clearGeneration;
    const results: (RsResult | null)[] = ids.map((_id: number) => null);
    let remaining = ids.length;
    ids.forEach((commentId: number, index: number) => {
      const onResult = (result: RsResult): void => {
        results[index] = result;
        remaining--;
        if (remaining === 0) {
          this.onBatchModerationDone(ids, results, generationAtStart);
        }
      };
      if (newStatus === CommentStatus.DELETED) {
        this.commentsRsDataSource.delete(this.site, commentId, onResult);
      } else {
        this.commentsRsDataSource.updateStatus(this.site, commentId, newStatus, onResult);
      }
    });
  }

  private onBatchModerationDone(ids: number[], results: (RsResult | null)[], generationAtStart: number): void {
    const failedIds = ids.filter((_id: number, index: number) => {
      const result = results[index];
      return result === null || !result.isSuccess;
    });
    if (failedIds.length > 0) {
      const message = ids.length === 1
        ? new SnackbarMessage('comments_rs_moderation_failed_single')
        : new SnackbarMessage('comments_rs_moderation_failed_multiple', [failedIds.length, ids.length]);
      this.onSnackbar(message);
      // Failed comments kept their status and place, so re-selecting them lets the user retry — unless clearTabs() ran.
      if (this.clearGeneration === generationAtStart) {
        this.selectedIds = failedIds;
      }
    }
    this.refreshAllTabs();
  }

  private checkNetwork(): boolean {
    if (!this.networkUtilsWrapper.isNetworkAvailable()) {
      this.onSnackbar(new SnackbarMessage('no_network_message'));
      return false;
    }
    return true;
  }

  /** The pager settled on a new tab: clears any active selection, like the legacy action mode. */
  onTabChanged(tab: CommentsRsListTab): void {
    this.currentTab = tab;
    // A re-emission of the same tab is not a tab change.
    if (tab === this.lastTrackedTab) {
      return;
    }
    this.onClearSelection();
    this.lastTrackedTab = tab;
  }

  private fetchFirstPage(tab: CommentsRsListTab, showErrorSnackbar: boolean): void {
    const query = this.searchQuery.trim();
    const params = this.commentsRsDataSource.firstPageParams(queryStatus(tab), query.length > 0 ? query : null);
    const job = new InFlight();
    job.request = this.commentsRsDataSource.fetchCommentsPage(this.site, params, (result: RsCommentsPageResult) => {
      job.completed = true;
      if (this.firstPageJobs.get(tab) === job.request) {
        this.firstPageJobs.delete(tab);
      }
      if (result.isSuccess) {
        this.applyPage(tab, result, false);
      } else {
        this.onFirstPageError(tab, result.message, showErrorSnackbar);
      }
    });
    if (!job.completed && job.request !== null) {
      this.firstPageJobs.set(tab, job.request);
    }
  }

  /** A fetched page: stores the next-page cursor and applies the rows to the tab state. */
  private applyPage(tab: CommentsRsListTab, result: RsCommentsPageResult, append: boolean): void {
    if (!append) {
      this.pageGenerations.set(tab, (this.pageGenerations.get(tab) ?? 0) + 1);
    }
    this.nextPageParams.set(tab, result.nextPageParams);
    const newRows = result.comments.map((comment: RsComment) => new CommentRsUiModel(comment.remoteCommentId,
      comment.authorName.trim().length > 0 ? comment.authorName : 'anonymous', comment.contentHtml.replace(/<[^>]*>/g, '').trim(),
      comment.status, comment.postId));
    this.updateTabUiState(tab, (state: CommentsTabUiState) => {
      if (append) {
        // A comment can shift pages if the list changed server-side between requests, so dedupe on append.
        const merged: CommentRsUiModel[] = state.comments.slice();
        for (const row of newRows) {
          if (!merged.some((existing: CommentRsUiModel) => existing.remoteCommentId === row.remoteCommentId)) {
            merged.push(row);
          }
        }
        state.comments = merged;
      } else {
        state.comments = newRows;
      }
      state.isLoading = false;
      state.isRefreshing = false;
      state.isLoadingMore = false;
      state.canLoadMore = result.nextPageParams !== null;
      state.error = null;
    });
  }

  /** First-page failure: keep the rows and offer a retry snackbar, or show the full-screen error when the tab is empty. */
  private onFirstPageError(tab: CommentsRsListTab, message: string | null, showErrorSnackbar: boolean): void {
    const friendly = this.errorMessage(message);
    if (this.getTabUiState(tab).comments.length > 0) {
      this.updateTabUiState(tab, (state: CommentsTabUiState) => {
        state.isLoading = false;
        state.isRefreshing = false;
        state.error = null;
      });
      if (showErrorSnackbar) {
        this.onSnackbar(new SnackbarMessage(friendly, [], 'retry', () => this.refreshTab(tab, true)));
      }
    } else {
      this.updateTabUiState(tab, (state: CommentsTabUiState) => {
        state.comments = [];
        state.isLoading = false;
        state.isRefreshing = false;
        state.error = friendly;
      });
    }
  }

  /** The server message when it sent one, otherwise a friendly offline/generic message. */
  private errorMessage(serverMessage: string | null): string {
    if (serverMessage !== null && serverMessage.trim().length > 0) {
      return serverMessage;
    }
    return this.networkUtilsWrapper.isNetworkAvailable() ? 'error_generic' : 'no_network_message';
  }

  private isSearchable(query: string): boolean {
    return query.trim().length >= CommentsRsListViewModel.MIN_SEARCH_QUERY_LENGTH;
  }

  private getTabUiState(tab: CommentsRsListTab): CommentsTabUiState {
    const state = this.tabStates.get(tab);
    if (state !== undefined) {
      return state;
    }
    const loading = new CommentsTabUiState();
    loading.isLoading = true;
    return loading;
  }

  private updateTabUiState(tab: CommentsRsListTab, update: TabUpdate): void {
    const next = this.getTabUiState(tab).copy();
    update(next);
    this.tabStates.set(tab, next);
  }
}
