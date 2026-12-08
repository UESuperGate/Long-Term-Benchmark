/*
 * Focused port of ui/commentsrs/CommentsRsListViewModel.kt (WordPress Android 27.0). Coroutine jobs are replaced by
 * the cancellable requests of the data source and the search debounce by the main-thread scheduler; post title
 * resolution and analytics are out of scope.
 */
package org.wordpress.android.ui.commentsrs

import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.CommentListParams
import org.wordpress.android.sdk.CommentStatus
import org.wordpress.android.sdk.MainScheduler
import org.wordpress.android.sdk.NetworkUtilsWrapper
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.SnackbarMessage
import org.wordpress.android.ui.comments.unified.CommentsRsDataSource
import org.wordpress.android.ui.comments.unified.CommentsRsDataSource.RsCommentsPageResult
import org.wordpress.android.ui.comments.unified.CommentsRsDataSource.RsResult

class CommentsRsListViewModel(
    private val site: SiteModel,
    private val commentsRsDataSource: CommentsRsDataSource,
    private val networkUtilsWrapper: NetworkUtilsWrapper,
    private val mainScheduler: MainScheduler,
    private val commentBrowsingSession: CommentBrowsingSession,
    private val onEvent: (CommentsRsListEvent) -> Unit,
    private val onSnackbar: (SnackbarMessage) -> Unit,
) {
    var tabStates: Map<CommentsRsListTab, CommentsTabUiState> = emptyMap()
        private set
    var isSearchActive = false
        private set
    var searchQuery = ""
        private set

    /** Whether the current query is long enough to search. */
    val isQuerySearchable: Boolean get() = isSearchable(searchQuery)

    // Selection mode is active while this is non-empty.
    var selectedIds: Set<Long> = emptySet()
        private set
    var pendingConfirmation: PendingConfirmation? = null
        private set

    // Pagination cursors: the next-page params returned with each fetched page, per tab.
    private val nextPageParams = mutableMapOf<CommentsRsListTab, CommentListParams?>()

    // Bumped whenever a first page is applied. A load-more result whose fetch started before the bump paged from a
    // cursor that predates the new page 1, so it's stale and gets discarded.
    private val pageGenerations = mutableMapOf<CommentsRsListTab, Int>()

    // The in-flight first-page fetch per tab, so overlapping refreshes don't duplicate it.
    private val firstPageJobs = mutableMapOf<CommentsRsListTab, Cancellable>()

    // The in-flight load-more fetch per tab, so clearTabs() can cancel it.
    private val loadMoreJobs = mutableMapOf<CommentsRsListTab, Cancellable>()

    // The tab the pager last settled on.
    var currentTab: CommentsRsListTab? = null
        private set
    private var lastTrackedTab: CommentsRsListTab? = null

    // Bumped by clearTabs(). Long-lived jobs (batch moderation) capture it at launch and skip their completion-time
    // state writes when it moved: the rows they refer to are gone.
    private var clearGeneration = 0

    // The search query pipeline: trim + distinctUntilChanged, immediate clear, then a debounced fetch.
    private var lastNormalizedQuery = ""
    private var debounceJob: Cancellable? = null

    fun onSearchOpen() {
        onClearSelection()
        isSearchActive = true
        clearTabs()
    }

    fun onSearchQueryChanged(query: String) {
        searchQuery = query
        onQueryEmitted(query)
    }

    private fun onQueryEmitted(query: String) {
        // One shared normalization decides both halves of the search policy: trim + dedupe so whitespace-only edits
        // neither clear nor refetch, and so a whitespace-only query can't pass the length filter.
        val normalized = query.trim()
        if (normalized == lastNormalizedQuery) return
        lastNormalizedQuery = normalized
        // Clear immediately on any change: displayed rows always belong to the last executed search.
        if (isSearchActive) clearTabs()
        debounceJob?.cancel()
        debounceJob = mainScheduler.postDelayed(SEARCH_DEBOUNCE_MS) {
            debounceJob = null
            if (isSearchable(normalized)) {
                initTab(currentTab ?: CommentsRsListTab.ALL)
            }
        }
    }

    /** Closes search mode: clears the query and immediately re-initializes [activeTab] without debounce delay. */
    fun onSearchClose(activeTab: CommentsRsListTab) {
        onClearSelection()
        isSearchActive = false
        searchQuery = ""
        onQueryEmitted("")
        clearTabs()
        initTab(activeTab)
    }

    /** Drops every tab's rows and pagination bookkeeping, cancelling every in-flight fetch. */
    private fun clearTabs() {
        clearGeneration++
        firstPageJobs.values.forEach { it.cancel() }
        firstPageJobs.clear()
        loadMoreJobs.values.forEach { it.cancel() }
        loadMoreJobs.clear()
        nextPageParams.clear()
        pageGenerations.clear()
        tabStates = emptyMap()
    }

    /** Loads the first page for [tab] unless it's already initialized. */
    fun initTab(tab: CommentsRsListTab) {
        if (tabStates.containsKey(tab)) return
        // While a search is open with a below-minimum query, the screen shows the idle state.
        if (isSearchActive && !isSearchable(searchQuery)) return
        updateTabUiState(tab) { copy(isLoading = true) }
        fetchFirstPage(tab)
    }

    /**
     * Re-fetches the first page for [tab]. The pull-to-refresh indicator is only shown for a user-initiated refresh;
     * silent refreshes (after moderation) keep the current list on screen until the new page arrives.
     */
    fun refreshTab(tab: CommentsRsListTab, isUserRefresh: Boolean = false) {
        if (!tabStates.containsKey(tab)) return
        // A first page is already on its way; a second fetch would only duplicate the request.
        if (firstPageJobs.containsKey(tab)) return
        if (isUserRefresh) {
            // A refresh can remove selected comments from the list; ending selection mode keeps them in agreement.
            onClearSelection()
        }
        updateTabUiState(tab) { copy(isRefreshing = isUserRefresh, error = null) }
        fetchFirstPage(tab, showErrorSnackbar = isUserRefresh)
    }

    /** Refreshes every initialized tab; comments move between tabs when moderated. */
    fun refreshAllTabs() {
        tabStates.keys.toList().forEach { refreshTab(it) }
    }

    /** Loads the next page for [tab] if there is one and nothing else is in flight. */
    fun loadMore(tab: CommentsRsListTab) {
        loadMoreInternal(tab, autoAdvanceDepth = 0)
    }

    private fun loadMoreInternal(tab: CommentsRsListTab, autoAdvanceDepth: Int) {
        val current = getTabUiState(tab)
        val params = nextPageParams[tab]
        val isBusy = current.isLoading || current.isRefreshing || current.isLoadingMore
        if (params == null || isBusy) return

        updateTabUiState(tab) { copy(isLoadingMore = true) }
        val generation = pageGenerations[tab]
        val job = InFlight()
        job.request = commentsRsDataSource.fetchCommentsPage(site, params) { result ->
            job.completed = true
            if (loadMoreJobs[tab] === job.request) loadMoreJobs.remove(tab)
            if (pageGenerations[tab] != generation) {
                // A refresh replaced the list while this page was in flight, so its cursor is stale.
                if (tabStates.containsKey(tab)) updateTabUiState(tab) { copy(isLoadingMore = false) }
                return@fetchCommentsPage
            }
            when (result) {
                is RsCommentsPageResult.Success -> {
                    val sizeBefore = getTabUiState(tab).comments.size
                    applyPage(tab, result, append = true)
                    // When a page adds no rows the load-more trigger won't re-fire; advance to the next page directly,
                    // up to a depth cap.
                    if (getTabUiState(tab).comments.size == sizeBefore && nextPageParams[tab] != null &&
                        autoAdvanceDepth < CommentBrowsingSession.MAX_AUTO_ADVANCE_PAGES
                    ) {
                        loadMoreInternal(tab, autoAdvanceDepth + 1)
                    }
                }
                is RsCommentsPageResult.Error -> {
                    updateTabUiState(tab) { copy(isLoadingMore = false) }
                    onSnackbar(SnackbarMessage(errorMessage(result.message), actionLabel = "retry", onAction = { loadMore(tab) }))
                }
            }
        }
        if (!job.completed) loadMoreJobs[tab] = job.request!!
    }

    /** A request handle, registered as in flight only if its response did not arrive synchronously. */
    private class InFlight {
        var request: Cancellable? = null
        var completed = false
    }

    /** Opens the rs comment detail for the tapped row, or toggles it while selecting. */
    fun onCommentClick(remoteCommentId: Long) {
        if (selectedIds.isNotEmpty()) {
            toggleSelection(remoteCommentId)
        } else {
            // Seed the detail's swipe pager with the current tab's comments and paging cursor.
            val tab = currentTab ?: CommentsRsListTab.ALL
            val ids = tabStates[tab]?.comments?.map { it.remoteCommentId } ?: listOf(remoteCommentId)
            commentBrowsingSession.start(site, ids, nextPageParams[tab])
            onEvent(CommentsRsListEvent.OpenCommentDetail(site, remoteCommentId))
        }
    }

    /** Enters selection mode with the long-pressed row selected. */
    fun onCommentLongClick(remoteCommentId: Long) = toggleSelection(remoteCommentId)

    fun onClearSelection() {
        selectedIds = emptySet()
    }

    /** Runs [action] on the selected comments, first asking for confirmation for the destructive ones. */
    fun onBatchAction(action: CommentsRsBatchAction, tab: CommentsRsListTab) {
        val ids = selectedIds.toList()
        if (ids.isEmpty()) return
        if (action.needsConfirmation) {
            pendingConfirmation = PendingConfirmation(action, ids)
        } else {
            performBatchModeration(ids, action.targetStatus, tab)
        }
    }

    fun onConfirmPendingAction(tab: CommentsRsListTab) {
        pendingConfirmation?.let { performBatchModeration(it.commentIds, it.action.targetStatus, tab) }
        pendingConfirmation = null
    }

    fun onDismissPendingAction() {
        pendingConfirmation = null
    }

    /** The batch actions of the current selection, with whether each is enabled. */
    fun selectionActions(tab: CommentsRsListTab): List<Pair<CommentsRsBatchAction, Boolean>> {
        if (selectedIds.isEmpty()) return emptyList()
        val statuses = tabStates[tab]?.comments.orEmpty().filter { it.remoteCommentId in selectedIds }.map { it.status }.toSet()
        return tab.batchActions().map { it to it.isEnabledFor(statuses) }
    }

    private fun toggleSelection(remoteCommentId: Long) {
        selectedIds = if (remoteCommentId in selectedIds) selectedIds - remoteCommentId else selectedIds + remoteCommentId
    }

    /** Applies [newStatus] to every comment in [ids] in parallel, then refreshes all initialized tabs. */
    private fun performBatchModeration(ids: List<Long>, newStatus: CommentStatus, tab: CommentsRsListTab) {
        if (!checkNetwork()) return
        onClearSelection()
        updateTabUiState(tab) { copy(isRefreshing = true) }
        val generationAtStart = clearGeneration
        val results = arrayOfNulls<RsResult>(ids.size)
        var remaining = ids.size
        ids.forEachIndexed { index, commentId ->
            val onResult: (RsResult) -> Unit = { result ->
                results[index] = result
                remaining--
                if (remaining == 0) onBatchModerationDone(ids, results.map { it!! }, generationAtStart)
            }
            if (newStatus == CommentStatus.DELETED) {
                commentsRsDataSource.delete(site, commentId, onResult)
            } else {
                commentsRsDataSource.updateStatus(site, commentId, newStatus, onResult)
            }
        }
    }

    private fun onBatchModerationDone(ids: List<Long>, results: List<RsResult>, generationAtStart: Int) {
        val failedIds = ids.filterIndexed { index, _ -> results[index] is RsResult.Error }
        if (failedIds.isNotEmpty()) {
            val message = if (ids.size == 1) {
                SnackbarMessage("comments_rs_moderation_failed_single")
            } else {
                SnackbarMessage("comments_rs_moderation_failed_multiple", args = listOf(failedIds.size, ids.size))
            }
            onSnackbar(message)
            // Failed comments kept their status and place in the list, so re-selecting them lets the user retry —
            // unless clearTabs() ran while the batch was in flight.
            if (clearGeneration == generationAtStart) selectedIds = failedIds.toSet()
        }
        refreshAllTabs()
    }

    private fun checkNetwork(): Boolean {
        if (!networkUtilsWrapper.isNetworkAvailable()) {
            onSnackbar(SnackbarMessage("no_network_message"))
            return false
        }
        return true
    }

    /** The pager settled on a new tab: clears any active selection, like the legacy action mode. */
    fun onTabChanged(tab: CommentsRsListTab) {
        currentTab = tab
        // A re-emission of the same tab is not a tab change.
        if (tab == lastTrackedTab) return
        onClearSelection()
        lastTrackedTab = tab
    }

    private fun fetchFirstPage(tab: CommentsRsListTab, showErrorSnackbar: Boolean = true) {
        val params = commentsRsDataSource.firstPageParams(
            status = tab.queryStatus,
            search = searchQuery.trim().ifBlank { null },
        )
        val job = InFlight()
        job.request = commentsRsDataSource.fetchCommentsPage(site, params) { result ->
            job.completed = true
            if (firstPageJobs[tab] === job.request) firstPageJobs.remove(tab)
            when (result) {
                is RsCommentsPageResult.Success -> applyPage(tab, result, append = false)
                is RsCommentsPageResult.Error -> onFirstPageError(tab, result.message, showErrorSnackbar)
            }
        }
        if (!job.completed) firstPageJobs[tab] = job.request!!
    }

    /** A fetched page: stores the next-page cursor and applies the rows to the tab state. */
    private fun applyPage(tab: CommentsRsListTab, result: RsCommentsPageResult.Success, append: Boolean) {
        if (!append) pageGenerations[tab] = (pageGenerations[tab] ?: 0) + 1
        nextPageParams[tab] = result.nextPageParams
        val newRows = result.comments.map {
            CommentRsUiModel(
                remoteCommentId = it.remoteCommentId,
                authorName = it.authorName.ifBlank { "anonymous" },
                snippet = it.contentHtml.replace(Regex("<[^>]*>"), "").trim(),
                status = it.status,
                postId = it.postId,
            )
        }
        updateTabUiState(tab) {
            copy(
                // A comment can shift pages if the list changed server-side between requests, so dedupe on append.
                comments = if (append) (comments + newRows).distinctBy { it.remoteCommentId } else newRows,
                isLoading = false,
                isRefreshing = false,
                isLoadingMore = false,
                canLoadMore = result.nextPageParams != null,
                error = null,
            )
        }
    }

    /**
     * First-page failure: when the tab already shows comments keep them and offer a retry snackbar; when it's empty,
     * show the full-screen error state. Silent refreshes skip the snackbar.
     */
    private fun onFirstPageError(tab: CommentsRsListTab, message: String?, showErrorSnackbar: Boolean) {
        val friendly = errorMessage(message)
        if (getTabUiState(tab).comments.isNotEmpty()) {
            updateTabUiState(tab) { copy(isLoading = false, isRefreshing = false, error = null) }
            if (showErrorSnackbar) {
                onSnackbar(SnackbarMessage(friendly, actionLabel = "retry", onAction = { refreshTab(tab, isUserRefresh = true) }))
            }
        } else {
            updateTabUiState(tab) { copy(comments = emptyList(), isLoading = false, isRefreshing = false, error = friendly) }
        }
    }

    /** The server message when it sent one, otherwise a friendly offline/generic message. */
    private fun errorMessage(serverMessage: String?): String =
        serverMessage?.takeIf { it.isNotBlank() }
            ?: if (networkUtilsWrapper.isNetworkAvailable()) "error_generic" else "no_network_message"

    private fun isSearchable(query: String) = query.trim().length >= MIN_SEARCH_QUERY_LENGTH

    private fun getTabUiState(tab: CommentsRsListTab): CommentsTabUiState = tabStates[tab] ?: CommentsTabUiState(isLoading = true)

    private fun updateTabUiState(tab: CommentsRsListTab, update: CommentsTabUiState.() -> CommentsTabUiState) {
        tabStates = tabStates + (tab to getTabUiState(tab).update())
    }

    companion object {
        const val SEARCH_DEBOUNCE_MS = 250L
        const val MIN_SEARCH_QUERY_LENGTH = 3
    }
}
