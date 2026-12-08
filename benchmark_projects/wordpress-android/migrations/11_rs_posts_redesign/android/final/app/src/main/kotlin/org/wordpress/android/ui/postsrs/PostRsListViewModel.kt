/*
 * Focused port of ui/postsrs/PostRsListViewModel.kt (WordPress Android 27.7): redesigned posts list
 * with shared ui/rs loading, refresh coordination, error utils, density toggle, view & comment counts,
 * multi-author names, hero/thumbnail featured images, FluxC change listener, and reveal requests.
 */
package org.wordpress.android.ui.postsrs

import org.wordpress.android.sdk.AccountStore
import org.wordpress.android.sdk.AppPrefsWrapper
import org.wordpress.android.sdk.AuthorFilterSelection
import org.wordpress.android.sdk.BlazeFeatureUtils
import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.CollectionListState
import org.wordpress.android.sdk.MainScheduler
import org.wordpress.android.sdk.NetworkUtilsWrapper
import org.wordpress.android.sdk.ObservablePostCollection
import org.wordpress.android.sdk.PostEndpointType
import org.wordpress.android.sdk.PostListFilter
import org.wordpress.android.sdk.PostStore
import org.wordpress.android.sdk.RsPostStatus
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.SnackbarMessage
import org.wordpress.android.sdk.StatsDataSource
import org.wordpress.android.sdk.WpRequestResult
import org.wordpress.android.sdk.WpServiceProvider
import org.wordpress.android.ui.rs.RefreshHandle
import org.wordpress.android.ui.rs.RsAuthorNames
import org.wordpress.android.ui.rs.RsCollectionScope
import org.wordpress.android.ui.rs.RsCommentCountFetcher
import org.wordpress.android.ui.rs.RsErrorUtils
import org.wordpress.android.ui.rs.RsFeaturedImages
import org.wordpress.android.ui.rs.RsFluxCBridge
import org.wordpress.android.ui.rs.RsPostChangeListener
import org.wordpress.android.ui.rs.RsReveal
import org.wordpress.android.ui.rs.RsTabLoading
import org.wordpress.android.ui.rs.RsTabRefreshJobs
import org.wordpress.android.ui.rs.RsTabUiState
import org.wordpress.android.ui.rs.RsUploadedPost
import org.wordpress.android.ui.rs.RsViewCounts
import org.wordpress.android.ui.rs.RsVisibleRows
import org.wordpress.android.ui.rs.checkNetworkAndNotify
import org.wordpress.android.ui.rs.contentlist.ContentListDefaults.MIN_SEARCH_QUERY_LENGTH
import org.wordpress.android.ui.rs.contentlist.ContentListDefaults.SEARCH_DEBOUNCE_MS
import org.wordpress.android.ui.rs.contentlist.ContentListDensity
import org.wordpress.android.ui.rs.contentlist.ContentListRowActions
import org.wordpress.android.ui.rs.contentlist.toContentItemUiModel
import org.wordpress.android.ui.rs.contentlist.toContentListRowActions
import org.wordpress.android.ui.rs.data.FeaturedImageUrls
import org.wordpress.android.ui.rs.data.RsSiteRestClient
import org.wordpress.android.ui.rs.sendWithRetry
import org.wordpress.android.ui.rs.toRsException
import org.wordpress.android.ui.rs.toRsPostStatus

class PostRsListViewModel(
    private val selectedSite: SiteModel?,
    private val serviceProvider: WpServiceProvider,
    private val restClient: RsSiteRestClient,
    private val postStore: PostStore,
    private val fluxCBridge: RsFluxCBridge,
    private val blazeFeatureUtils: BlazeFeatureUtils,
    private val networkUtilsWrapper: NetworkUtilsWrapper,
    private val accountStore: AccountStore,
    private val appPrefsWrapper: AppPrefsWrapper,
    private val mainScheduler: MainScheduler,
    private val changeListener: RsPostChangeListener,
    statsDataSource: StatsDataSource,
    private val commentCountFetcher: RsCommentCountFetcher,
    private val onEvent: (PostRsListEvent) -> Unit,
    private val onSnackbar: (SnackbarMessage) -> Unit,
    private val onReveal: (RsReveal<PostRsListTab>) -> Unit = {},
) {
    var tabStates: Map<PostRsListTab, RsTabUiState<PostRsUiModel>> = emptyMap()
        private set
    var isOpeningPost: Boolean = false
        private set
    private var openingJob: Cancellable? = null

    var isSearchActive: Boolean = false
        private set
    var searchQuery: String = ""
        private set
    private var activeSearchTab: PostRsListTab = PostRsListTab.PUBLISHED
    var pendingConfirmation: PostRsConfirmation? = null
        private set

    private val collections = mutableMapOf<PostRsListTab, ObservablePostCollection>()
    private val collectionScope = RsCollectionScope()
    private val initializingTabs = mutableSetOf<PostRsListTab>()
    private val userRefreshingTabs = mutableSetOf<PostRsListTab>()
    private val refreshJobs = RsTabRefreshJobs<PostRsListTab>()
    private var searchDebounceJob: Cancellable? = null

    private var isScreenVisible = false
    private var hasDeferredChange = false
    private var pendingReveal: RsReveal<PostRsListTab>? = null

    private val fetchedTabs = mutableSetOf<PostRsListTab>()
    private val visiblePostIds = RsVisibleRows<PostRsListTab>()
    private val viewCounts = RsViewCounts(
        scope = collectionScope,
        statsDataSource = statsDataSource,
        visibleRows = visiblePostIds,
        onCountsChanged = ::applyMetrics,
    )
    private val featuredImages = RsFeaturedImages(
        scope = collectionScope,
        restClient = restClient,
        onImagesResolved = ::applyFeaturedImages,
    )
    private val authorNames = RsAuthorNames(
        scope = collectionScope,
        restClient = restClient,
        postType = POST_TYPE,
        onNamesResolved = ::applyAuthorNames,
        isEnabled = { authorFilter != AuthorFilterSelection.ME },
    )

    private val commentCountCache = mutableMapOf<Long, Long?>()
    private val inFlightCommentCounts = mutableSetOf<Long>()

    private val site: SiteModel
        get() = requireNotNull(selectedSite) { "No selected site" }
    private val postService by lazy { serviceProvider.getService(site).posts() }

    val avatarUrl: String? = accountStore.account?.avatarUrl

    val isAuthorFilterSupported: Boolean =
        selectedSite != null &&
            selectedSite.isUsingWpComRestApi &&
            selectedSite.hasCapabilityEditOthersPosts &&
            selectedSite.isSingleUserSite == false

    private val canFetchViewCounts: Boolean =
        selectedSite != null &&
            selectedSite.siteId > 0L &&
            selectedSite.isUsingWpComRestApi &&
            selectedSite.hasCapabilityViewStats

    var density: ContentListDensity = ContentListDensity.of(appPrefsWrapper.isContentListCondensed)
        private set

    var authorFilter: AuthorFilterSelection =
        if (isAuthorFilterSupported) appPrefsWrapper.postListAuthorSelection else AuthorFilterSelection.EVERYONE
        private set

    init {
        if (selectedSite == null) {
            onEvent(PostRsListEvent.ShowToast("blog_not_found"))
            onEvent(PostRsListEvent.Finish)
        } else {
            changeListener.onChange = { onRemoteChangeDetected() }
            changeListener.onUpload = { upload -> onPostUploaded(upload) }
            changeListener.start(site, isPages = false)
        }
    }

    fun onScreenVisible() {
        isScreenVisible = true
        if (hasDeferredChange) onRemoteChangeDetected()
        emitPendingReveal()
    }

    fun onScreenHidden() {
        isScreenVisible = false
    }

    private fun onRemoteChangeDetected() {
        hasDeferredChange = true
        if (!isScreenVisible || !networkUtilsWrapper.isNetworkAvailable()) return
        hasDeferredChange = false
        refreshAllTabs()
    }

    private fun onPostUploaded(upload: RsUploadedPost) {
        val status = upload.status.toRsPostStatus() ?: return
        pendingReveal = RsReveal(tabForStatus(status), upload.remotePostId)
        emitPendingReveal()
    }

    private fun emitPendingReveal() {
        if (!isScreenVisible) return
        val reveal = pendingReveal ?: return
        pendingReveal = null
        onReveal(reveal)
    }

    fun openPost(remotePostId: Long, tab: PostRsListTab) {
        if (isOpeningPost) return
        val post = tabStates[tab]?.items?.firstOrNull { it.remoteId == remotePostId }
        val isTrashed = post?.isTrashed ?: (tab == PostRsListTab.TRASHED)
        if (isTrashed) {
            pendingConfirmation = PostRsConfirmation.MoveToDraft(remotePostId)
            return
        }
        bridgeAndOpen(remotePostId)
    }

    fun refreshAllTabs() {
        restClient.clearCaches()
        val tabs = collections.keys.toList()
        if (!networkUtilsWrapper.isNetworkAvailable()) {
            val anyTabKeepsItsPosts = tabs.any { getTabUiState(it).items.isNotEmpty() }
            tabs.forEach { onRefreshFailed(it, e = null, showSnackbar = false) }
            if (anyTabKeepsItsPosts) {
                sendWithRetry(onSnackbar, friendlyErrorMessage(null)) { refreshAllTabs() }
            }
            return
        }
        tabs.forEach { refreshTab(it) }
    }

    fun onTabChanged(@Suppress("UNUSED_PARAMETER") tab: PostRsListTab) {}

    fun createNewPost() {
        onEvent(PostRsListEvent.CreatePost(site))
    }

    fun onSearchOpen() {
        isSearchActive = true
        clearCollections()
    }

    fun onSearchQueryChanged(query: String, activeTab: PostRsListTab) {
        activeSearchTab = activeTab
        searchQuery = query
        searchDebounceJob?.cancel()
        if (query.isBlank()) {
            clearCollections()
            return
        }
        searchDebounceJob = mainScheduler.postDelayed(SEARCH_DEBOUNCE_MS) {
            searchDebounceJob = null
            if (searchQuery.length >= MIN_SEARCH_QUERY_LENGTH) {
                clearCollections()
                tabStates = PostRsListTab.entries.associateWith { RsTabUiState(isLoading = true) }
                initTab(activeSearchTab)
            }
        }
    }

    fun onSearchClose(activeTab: PostRsListTab) {
        searchDebounceJob?.cancel()
        searchDebounceJob = null
        isSearchActive = false
        searchQuery = ""
        clearCollections()
        initTab(activeTab)
    }

    fun onAuthorFilterChanged(selection: AuthorFilterSelection, activeTab: PostRsListTab) {
        if (selection == authorFilter) return
        appPrefsWrapper.postListAuthorSelection = selection
        authorFilter = selection
        clearCollections()
        initTab(activeTab)
    }

    fun onPostMenuAction(remotePostId: Long, action: PostRsMenuAction) {
        val post = findPost(remotePostId)
        when (action) {
            PostRsMenuAction.SETTINGS -> onEvent(PostRsListEvent.OpenPostSettings(remotePostId))
            PostRsMenuAction.VIEW -> post?.link?.let { onEvent(PostRsListEvent.ViewPost(it)) }
            PostRsMenuAction.READ -> onEvent(PostRsListEvent.ReadPost(site.siteId, remotePostId))
            PostRsMenuAction.SHARE -> post?.link?.let { onEvent(PostRsListEvent.SharePost(it, post.title)) }
            PostRsMenuAction.BLAZE -> bridgeAndOpen(remotePostId, blaze = true)
            PostRsMenuAction.STATS -> onEvent(
                PostRsListEvent.ViewStats(site, remotePostId, post?.title ?: "", post?.link ?: "")
            )
            PostRsMenuAction.COMMENTS -> onEvent(PostRsListEvent.ViewComments(site.siteId, remotePostId))
            PostRsMenuAction.TRASH -> pendingConfirmation = PostRsConfirmation.Trash(remotePostId)
            PostRsMenuAction.DELETE_PERMANENTLY -> pendingConfirmation = PostRsConfirmation.Delete(remotePostId)
            PostRsMenuAction.PUBLISH -> executePostMutation("post_rs_published", "post_rs_error_update_status") { cb ->
                postService.updatePost(PostEndpointType.POSTS, remotePostId, RsPostStatus.Publish, cb)
            }
            PostRsMenuAction.MOVE_TO_DRAFT -> executePostMutation("post_rs_moved_to_draft", "post_rs_error_update_status") { cb ->
                postService.updatePost(PostEndpointType.POSTS, remotePostId, RsPostStatus.Draft, cb)
            }
            PostRsMenuAction.DUPLICATE -> duplicatePost(remotePostId)
        }
    }

    fun onConfirmPendingAction() {
        val confirmation = pendingConfirmation
        pendingConfirmation = null
        when (confirmation) {
            is PostRsConfirmation.Trash -> executePostMutation("post_rs_trashed", "post_rs_error_trash") { cb ->
                postService.trashPost(PostEndpointType.POSTS, confirmation.postId, cb)
            }
            is PostRsConfirmation.Delete -> executePostMutation("post_rs_deleted", "post_rs_error_delete") { cb ->
                postService.deletePostPermanently(PostEndpointType.POSTS, confirmation.postId, cb)
            }
            is PostRsConfirmation.MoveToDraft -> moveToDraftAndEdit(confirmation.postId)
            null -> Unit
        }
    }

    fun onDismissPendingAction() {
        pendingConfirmation = null
    }

    private fun moveToDraftAndEdit(postId: Long) {
        if (!checkNetwork()) return
        updateTabUiState(PostRsListTab.TRASHED) { copy(isRefreshing = true) }
        postService.updatePost(PostEndpointType.POSTS, postId, RsPostStatus.Draft) { res ->
            if (res is WpRequestResult.Success) {
                val lastModified = findPost(postId)?.lastModified
                fluxCBridge.fetchAndBridgePost(postId, site, lastModified) { bridgeResult ->
                    updateTabUiState(PostRsListTab.TRASHED) { copy(isRefreshing = false) }
                    bridgeResult.onSuccess { post ->
                        onEvent(PostRsListEvent.EditPost(site, post))
                    }.onFailure {
                        onEvent(PostRsListEvent.ShowToast("post_rs_moved_to_draft"))
                    }
                }
            } else {
                updateTabUiState(PostRsListTab.TRASHED) { copy(isRefreshing = false) }
                onSnackbar(SnackbarMessage(friendlyErrorMessage(toRsException(res), "post_rs_error_update_status")))
            }
        }
    }

    private fun duplicatePost(remotePostId: Long) {
        if (!checkNetwork()) return
        isOpeningPost = true
        val lastModified = findPost(remotePostId)?.lastModified
        var completed = false
        val handle = fluxCBridge.fetchAndBridgePost(remotePostId, site, lastModified) { result ->
            completed = true
            openingJob = null
            isOpeningPost = false
            result.onSuccess { postToCopy ->
                val newPost = postStore.instantiatePostModel(
                    site,
                    false,
                    postToCopy.title,
                    postToCopy.content,
                    "draft",
                    postToCopy.categoryIdList,
                    postToCopy.postFormat,
                    true,
                )
                onEvent(PostRsListEvent.EditPost(site, newPost))
            }.onFailure { err ->
                onSnackbar(SnackbarMessage(friendlyErrorMessage(err as? Exception, "post_not_found")))
            }
        }
        if (!completed) openingJob = handle
    }

    private fun checkNetwork(): Boolean = checkNetworkAndNotify(onSnackbar, networkUtilsWrapper)

    private fun friendlyErrorMessage(e: Exception? = null, defaultKey: String? = null): String =
        RsErrorUtils.friendlyErrorMessage(e, defaultKey, networkUtilsWrapper)

    private fun executePostMutation(
        successKey: String,
        errorKey: String,
        operation: ((WpRequestResult<Unit>) -> Unit) -> Cancellable,
    ) {
        if (!checkNetwork()) return
        operation { result ->
            if (result is WpRequestResult.Success) {
                onSnackbar(SnackbarMessage(successKey))
            } else {
                onSnackbar(SnackbarMessage(friendlyErrorMessage(toRsException(result), errorKey)))
            }
        }
    }

    private fun findPost(remotePostId: Long): PostRsUiModel? {
        for (state in tabStates.values) {
            for (post in state.items) {
                if (post.remoteId == remotePostId) return post
            }
        }
        return null
    }

    private fun bridgeAndOpen(remotePostId: Long, blaze: Boolean = false) {
        if (!checkNetwork()) return
        isOpeningPost = true
        val lastModified = findPost(remotePostId)?.lastModified
        var completed = false
        val handle = fluxCBridge.fetchAndBridgePost(remotePostId, site, lastModified) { result ->
            completed = true
            openingJob = null
            isOpeningPost = false
            result.onSuccess { post ->
                if (blaze) onEvent(PostRsListEvent.PromoteWithBlaze(site, post))
                else onEvent(PostRsListEvent.EditPost(site, post))
            }.onFailure { err ->
                onSnackbar(SnackbarMessage(friendlyErrorMessage(err as? Exception, "post_not_found")))
            }
        }
        if (!completed) openingJob = handle
    }

    fun cancelOpeningPost() {
        openingJob?.cancel()
        openingJob = null
        isOpeningPost = false
    }

    private fun getMenuActions(
        tab: PostRsListTab,
        hasPassword: Boolean,
        commentsOpen: Boolean,
    ): List<PostRsMenuAction> = buildList {
        when (tab) {
            PostRsListTab.PUBLISHED -> {
                add(PostRsMenuAction.SETTINGS)
                add(PostRsMenuAction.VIEW)
                add(PostRsMenuAction.READ)
                add(PostRsMenuAction.MOVE_TO_DRAFT)
                add(PostRsMenuAction.DUPLICATE)
                add(PostRsMenuAction.SHARE)
                if (!hasPassword && blazeFeatureUtils.isSiteBlazeEligible(site)) add(PostRsMenuAction.BLAZE)
                if (site.isUsingWpComRestApi && site.hasCapabilityViewStats) add(PostRsMenuAction.STATS)
                if (commentsOpen) add(PostRsMenuAction.COMMENTS)
                add(PostRsMenuAction.TRASH)
            }
            PostRsListTab.DRAFTS -> {
                add(PostRsMenuAction.SETTINGS)
                add(PostRsMenuAction.VIEW)
                add(PostRsMenuAction.READ)
                if (site.hasCapabilityPublishPosts) add(PostRsMenuAction.PUBLISH)
                add(PostRsMenuAction.DUPLICATE)
                add(PostRsMenuAction.SHARE)
                add(PostRsMenuAction.TRASH)
            }
            PostRsListTab.SCHEDULED -> {
                add(PostRsMenuAction.SETTINGS)
                add(PostRsMenuAction.VIEW)
                add(PostRsMenuAction.READ)
                add(PostRsMenuAction.SHARE)
                add(PostRsMenuAction.TRASH)
            }
            PostRsListTab.TRASHED -> {
                add(PostRsMenuAction.MOVE_TO_DRAFT)
                add(PostRsMenuAction.DELETE_PERMANENTLY)
            }
        }
    }

    private fun tabForStatus(status: RsPostStatus?): PostRsListTab {
        if (status == null) return PostRsListTab.PUBLISHED
        return PostRsListTab.entries.firstOrNull { tab -> tab.statuses.any { it == status } }
            ?: PostRsListTab.PUBLISHED
    }

    private fun clearCollections() {
        collectionScope.reset()
        collections.values.forEach { it.close() }
        collections.clear()
        initializingTabs.clear()
        userRefreshingTabs.clear()
        refreshJobs.clear()
        fetchedTabs.clear()
        authorNames.clear()
        visiblePostIds.clear()
        viewCounts.clear()
        commentCountCache.clear()
        featuredImages.clear()
        inFlightCommentCounts.clear()
        tabStates = emptyMap()
    }

    fun initTab(tab: PostRsListTab) {
        if (collections.containsKey(tab) || initializingTabs.contains(tab) || isOutsideSearch(tab)) return
        initializingTabs.add(tab)
        updateTabUiState(tab) { RsTabUiState(isLoading = true) }

        val query = searchQuery
        val authorIds = if (authorFilter == AuthorFilterSelection.ME) {
            accountStore.account?.userId?.takeIf { it != 0L }?.let { listOf(it) } ?: emptyList()
        } else {
            emptyList()
        }
        val filter = PostListFilter(
            status = if (query.isNotBlank()) ALL_STATUSES else tab.statuses,
            order = tab.order,
            search = query.ifBlank { null },
            author = authorIds,
        )
        val collection = postService.getObservablePostMetadataCollectionWithEditContext(
            PostEndpointType.POSTS,
            filter,
            PAGE_SIZE,
        )
        collections[tab] = collection
        initializingTabs.remove(tab)
        registerObservers(tab, collection)
        loadItemsForTab(tab)
        refreshTab(tab)
    }

    private fun isOutsideSearch(tab: PostRsListTab): Boolean =
        isSearchActive && (tab != activeSearchTab || searchQuery.length < MIN_SEARCH_QUERY_LENGTH)

    private fun registerObservers(tab: PostRsListTab, collection: ObservablePostCollection) {
        collection.addDataObserver { loadItemsForTab(tab) }
        collection.addListInfoObserver { updateListInfoForTab(tab) }
    }

    fun refreshTab(tab: PostRsListTab, isUserRefresh: Boolean = false) {
        val collection = collections[tab] ?: run {
            initTab(tab)
            return
        }
        if (isUserRefresh) {
            restClient.clearCaches()
            userRefreshingTabs.add(tab)
            updateTabUiState(tab) { copy(isRefreshing = true, error = null) }
        } else {
            updateTabUiState(tab) {
                copy(
                    isLoading = RsTabLoading.onRefreshStarted(
                        hasItems = items.isNotEmpty(),
                        hasFetched = tab in fetchedTabs,
                    ),
                    error = null,
                )
            }
        }
        when {
            !networkUtilsWrapper.isNetworkAvailable() ->
                onRefreshFailed(tab, e = null, showSnackbar = isUserRefresh)
            refreshJobs.deferIfRunning(tab, isUserRefresh) -> Unit
            else -> startRefresh(tab, collection, isUserRefresh)
        }
    }

    private fun startRefresh(
        tab: PostRsListTab,
        collection: ObservablePostCollection,
        isUserRefresh: Boolean,
    ) {
        val handle = RefreshHandle()
        refreshJobs.onStarted(tab, handle)
        val genAtStart = collectionScope.generation
        viewCounts.invalidateUnresolved()
        commentCountCache.entries.removeAll { it.value == null }
        featuredImages.invalidateUnresolved()
        authorNames.invalidateUnresolved()
        var requestHandle: Cancellable? = null
        var completed = false
        val raw = collection.refresh { res ->
            completed = true
            requestHandle?.let { collectionScope.untrack(it) }
            if (collectionScope.generation != genAtStart) return@refresh
            if (res is WpRequestResult.Success) {
                fetchedTabs.add(tab)
                userRefreshingTabs.remove(tab)
                loadItemsForTab(tab)
                updateTabUiState(tab) { copy(isLoading = false, isRefreshing = false) }
                retryMetricsForVisibleRows(tab)
            } else {
                onRefreshFailed(tab, toRsException(res), showSnackbar = isUserRefresh)
            }
            refreshJobs.onFinished(tab)?.let { replayAsUser -> refreshTab(tab, replayAsUser) }
        }
        if (!completed) requestHandle = collectionScope.track(raw)
    }

    private fun onRefreshFailed(tab: PostRsListTab, e: Exception?, showSnackbar: Boolean = true) {
        userRefreshingTabs.remove(tab)
        val message = friendlyErrorMessage(e)
        val authError = RsErrorUtils.isAuthError(e)
        if (getTabUiState(tab).items.isNotEmpty()) {
            updateTabUiState(tab) { copy(isLoading = false, isRefreshing = false, error = null) }
            if (showSnackbar) {
                sendWithRetry(onSnackbar, message, authError) { refreshTab(tab, isUserRefresh = true) }
            }
        } else {
            updateTabUiState(tab) {
                copy(isLoading = false, isRefreshing = false, error = message, isAuthError = authError)
            }
        }
    }

    fun loadMorePosts(tab: PostRsListTab) {
        val collection = collections[tab] ?: return
        val current = getTabUiState(tab)
        if (current.isLoadingMore || current.isRefreshing || !current.canLoadMore) return
        updateTabUiState(tab) { copy(isLoadingMore = true) }

        val genAtStart = collectionScope.generation
        var requestHandle: Cancellable? = null
        var completed = false
        val raw = collection.loadNextPage { res ->
            completed = true
            requestHandle?.let { collectionScope.untrack(it) }
            if (collectionScope.generation != genAtStart) return@loadNextPage
            if (res !is WpRequestResult.Success) {
                val e = toRsException(res)
                if (RsErrorUtils.isPastLastPage(e)) {
                    updateTabUiState(tab) { copy(isLoadingMore = false, canLoadMore = false) }
                } else {
                    updateTabUiState(tab) { copy(isLoadingMore = false) }
                    onSnackbar(SnackbarMessage(friendlyErrorMessage(e)))
                }
            }
        }
        if (!completed) requestHandle = collectionScope.track(raw)
    }

    private fun loadItemsForTab(tab: PostRsListTab) {
        val collection = collections[tab] ?: return
        val isSearch = isSearching
        val nowMs = mainScheduler.currentTimeMillis()
        val items = collection.loadItems().map { item ->
            item.state.toContentItemUiModel<PostRsMenuAction>(item.id, nowMs, NOW_LABEL, showStatus = isSearch)
        }
        val existingPosts = getTabUiState(tab).items
        val uiModels = items.map { model ->
            val effectiveTab = if (isSearch) tabForStatus(model.status) else tab
            val existing = existingPosts.firstOrNull { it.remoteId == model.remoteId }
            featuredImages.carryOver(model, existing).copy(
                actions = getMenuActions(effectiveTab, model.hasPassword, model.commentsOpen),
                authorDisplayName = if (model.authorId != 0L && model.authorId == existing?.authorId) {
                    existing.authorDisplayName
                } else {
                    null
                },
                viewCount = viewCounts.countFor(model.remoteId),
                commentCount = commentCountCache[model.remoteId],
                areMetricsPending = expectsMetrics(tab) && !isSearch && isAnyMetricOutstanding(model.remoteId),
            )
        }
        updateTabUiState(tab) {
            copy(
                items = uiModels,
                isLoading = RsTabLoading.onItemsLoaded(wasLoading = isLoading, hasItems = uiModels.isNotEmpty()),
                error = null,
            )
        }
        featuredImages.resolve(tab, site, uiModels)
        authorNames.resolve(tab, site, uiModels)
    }

    private fun applyFeaturedImages(tab: PostRsListTab, images: Map<Long, FeaturedImageUrls>) {
        updateTabUiState(tab) { copy(items = items.map { featuredImages.withImage(it, images) }) }
    }

    private fun applyAuthorNames(tab: PostRsListTab, names: Map<Long, String>) {
        updateTabUiState(tab) {
            copy(items = items.map { post -> names[post.authorId]?.let { post.copy(authorDisplayName = it) } ?: post })
        }
    }

    fun onDensityToggled(tab: PostRsListTab) {
        val next = ContentListDensity.of(!density.isCondensed)
        density = next
        appPrefsWrapper.isContentListCondensed = next.isCondensed
        loadItemsForTab(tab)
        if (!next.isCondensed) retryMetricsForVisibleRows(tab)
    }

    private fun expectsMetrics(tab: PostRsListTab): Boolean =
        tab == PostRsListTab.PUBLISHED && !density.isCondensed

    private val isSearching: Boolean get() = searchQuery.isNotBlank()

    private fun isAnyMetricOutstanding(postId: Long): Boolean =
        !commentCountCache.containsKey(postId) || (canFetchViewCounts && viewCounts.isOutstanding(postId))

    fun onRowsVisible(tab: PostRsListTab, postIds: List<Long>) {
        visiblePostIds.record(tab, postIds)
        if (!expectsMetrics(tab) || isSearching) return
        fetchCommentCounts(tab, postIds)
        fetchViewCounts(tab, postIds)
    }

    private fun fetchViewCounts(tab: PostRsListTab, postIds: List<Long>) {
        val hasAccessToken = !accountStore.account?.accessToken.isNullOrEmpty()
        if (!canFetchViewCounts || !hasAccessToken) return
        viewCounts.fetch(tab, site.siteId, postIds)
    }

    private fun fetchCommentCounts(tab: PostRsListTab, postIds: List<Long>) {
        val wanted = postIds.filter { !commentCountCache.containsKey(it) && it !in inFlightCommentCounts }
        if (wanted.isEmpty()) return
        inFlightCommentCounts.addAll(wanted)
        val genAtStart = collectionScope.generation
        var handle: Cancellable? = null
        var completed = false
        val raw = commentCountFetcher.fetchCommentCounts(site, wanted) { counts ->
            completed = true
            handle?.let { collectionScope.untrack(it) }
            inFlightCommentCounts.removeAll(wanted.toSet())
            if (collectionScope.generation != genAtStart) return@fetchCommentCounts
            wanted.forEach { commentCountCache[it] = counts[it] }
            applyMetrics(tab, wanted)
        }
        if (!completed) handle = collectionScope.track(raw)
    }

    private fun retryMetricsForVisibleRows(tab: PostRsListTab) {
        val visible = visiblePostIds.visible(tab)
        if (visible.isEmpty()) return
        onRowsVisible(tab, visible.toList())
    }

    private fun applyMetrics(tab: PostRsListTab, postIds: List<Long>) {
        val touched = postIds.toSet()
        updateTabUiState(tab) {
            copy(
                items = items.map { post ->
                    if (post.remoteId in touched) {
                        post.copy(
                            viewCount = viewCounts.countFor(post.remoteId),
                            commentCount = commentCountCache[post.remoteId],
                            areMetricsPending = !isSearching && isAnyMetricOutstanding(post.remoteId),
                        )
                    } else {
                        post
                    }
                }
            )
        }
    }

    private fun updateListInfoForTab(tab: PostRsListTab) {
        val collection = collections[tab] ?: return
        val listInfo = collection.listInfo()
        val morePages = listInfo?.hasMorePages ?: false
        val fetchingFirstPage = listInfo?.state == CollectionListState.FETCHING_FIRST_PAGE
        val isUserRefresh = userRefreshingTabs.contains(tab)
        if (!fetchingFirstPage) userRefreshingTabs.remove(tab)

        val isError = listInfo?.state == CollectionListState.ERROR
        val hasPosts = getTabUiState(tab).items.isNotEmpty()
        val errorMessage = if (isError) friendlyErrorMessage() else null

        if (isError && hasPosts) {
            updateTabUiState(tab) {
                copy(
                    isLoading = false,
                    isRefreshing = false,
                    isLoadingMore = false,
                    canLoadMore = morePages,
                    error = null,
                )
            }
        } else {
            updateTabUiState(tab) {
                copy(
                    isLoading = RsTabLoading.onListInfoChanged(
                        wasLoading = isLoading,
                        isFetchingFirstPage = fetchingFirstPage,
                        hasItems = items.isNotEmpty(),
                        hasFetched = tab in fetchedTabs,
                    ),
                    isRefreshing = isUserRefresh && fetchingFirstPage,
                    isLoadingMore = listInfo?.state == CollectionListState.FETCHING_NEXT_PAGE,
                    canLoadMore = morePages,
                    error = errorMessage,
                )
            }
        }
    }

    fun showDateGroupsFor(tab: PostRsListTab): Boolean =
        tab != PostRsListTab.SCHEDULED && !isSearching

    fun rowActionsFor(post: PostRsUiModel): ContentListRowActions<PostRsMenuAction> =
        post.actions.toContentListRowActions(
            onEdit = if (post.isTrashed) null else ({}),
            showQuickActions = !density.isCondensed,
        ) {}

    private fun getTabUiState(tab: PostRsListTab): RsTabUiState<PostRsUiModel> =
        tabStates[tab] ?: RsTabUiState(isLoading = true)

    private fun updateTabUiState(
        tab: PostRsListTab,
        update: RsTabUiState<PostRsUiModel>.() -> RsTabUiState<PostRsUiModel>,
    ) {
        tabStates = tabStates + (tab to getTabUiState(tab).update())
    }

    fun onCleared() {
        changeListener.stop()
        clearCollections()
    }

    companion object {
        private const val PAGE_SIZE = 20
        private const val POST_TYPE = "post"
        private const val NOW_LABEL = "rs_date_now"
        private val ALL_STATUSES = PostRsListTab.entries.flatMap { it.statuses }.distinct()
    }
}
