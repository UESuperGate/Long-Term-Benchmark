/*
 * Focused port of ui/postsrs/PostRsListViewModel.kt (WordPress Android 27.0): pre-redesign posts list
 * with tabs, paging, debounced search, author filter, post actions, and FluxC editor bridge.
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
import org.wordpress.android.sdk.RsApiException
import org.wordpress.android.sdk.RsPostStatus
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.SnackbarMessage
import org.wordpress.android.sdk.WpRequestResult
import org.wordpress.android.sdk.WpServiceProvider
import org.wordpress.android.ui.postsrs.data.PostRsRestClient

class PostRsListViewModel(
    private val selectedSite: SiteModel?,
    private val serviceProvider: WpServiceProvider,
    private val restClient: PostRsRestClient,
    private val postStore: PostStore,
    private val fluxCBridge: PostRsFluxCBridge,
    private val blazeFeatureUtils: BlazeFeatureUtils,
    private val networkUtilsWrapper: NetworkUtilsWrapper,
    private val accountStore: AccountStore,
    private val appPrefsWrapper: AppPrefsWrapper,
    private val mainScheduler: MainScheduler,
    private val onEvent: (PostRsListEvent) -> Unit,
    private val onSnackbar: (SnackbarMessage) -> Unit,
) {
    var tabStates: Map<PostRsListTab, PostTabUiState> = emptyMap()
        private set
    var isOpeningPost: Boolean = false
        private set
    var isSearchActive: Boolean = false
        private set
    var searchQuery: String = ""
        private set
    private var activeSearchTab: PostRsListTab = PostRsListTab.PUBLISHED
    var pendingConfirmation: PendingConfirmation? = null
        private set

    private val collections = mutableMapOf<PostRsListTab, ObservablePostCollection>()
    private val initializingTabs = mutableSetOf<PostRsListTab>()
    private val userRefreshingTabs = mutableSetOf<PostRsListTab>()
    private val resolveImageJobs = mutableMapOf<PostRsListTab, Cancellable>()
    private val resolveAuthorJobs = mutableMapOf<PostRsListTab, Cancellable>()
    private var searchDebounceJob: Cancellable? = null

    private val site: SiteModel
        get() = requireNotNull(selectedSite) { "No selected site" }
    private val postService by lazy { serviceProvider.getService(site).posts() }

    val avatarUrl: String? = accountStore.account?.avatarUrl

    val isAuthorFilterSupported: Boolean =
        selectedSite != null &&
            selectedSite.isUsingWpComRestApi &&
            selectedSite.hasCapabilityEditOthersPosts &&
            selectedSite.isSingleUserSite == false

    var authorFilter: AuthorFilterSelection =
        if (isAuthorFilterSupported) appPrefsWrapper.postListAuthorSelection else AuthorFilterSelection.EVERYONE
        private set

    init {
        if (selectedSite == null) {
            onEvent(PostRsListEvent.ShowToast("blog_not_found"))
            onEvent(PostRsListEvent.Finish)
        }
    }

    /** 27.0: checks only whether [tab] == TRASHED (misses trashed posts opened in search). */
    fun openPost(remotePostId: Long, tab: PostRsListTab) {
        if (isOpeningPost) return
        if (tab == PostRsListTab.TRASHED) {
            pendingConfirmation = PendingConfirmation.MoveToDraft(remotePostId)
            return
        }
        bridgeAndOpen(remotePostId)
    }

    fun refreshAllTabs() {
        restClient.clearCaches()
        collections.keys.toList().forEach { tab ->
            refreshTab(tab)
        }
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
                tabStates = PostRsListTab.entries.associateWith { PostTabUiState(isLoading = true) }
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
            PostRsMenuAction.TRASH -> pendingConfirmation = PendingConfirmation.Trash(remotePostId)
            PostRsMenuAction.DELETE_PERMANENTLY -> pendingConfirmation = PendingConfirmation.Delete(remotePostId)
            PostRsMenuAction.PUBLISH -> executeMutation("post_rs_published", "post_rs_error_update_status") { cb ->
                postService.updatePost(PostEndpointType.POSTS, remotePostId, RsPostStatus.Publish, cb)
            }
            PostRsMenuAction.MOVE_TO_DRAFT -> executeMutation("post_rs_moved_to_draft", "post_rs_error_update_status") { cb ->
                postService.updatePost(PostEndpointType.POSTS, remotePostId, RsPostStatus.Draft, cb)
            }
            PostRsMenuAction.DUPLICATE -> duplicatePost(remotePostId)
        }
    }

    fun onConfirmPendingAction() {
        val confirmation = pendingConfirmation
        pendingConfirmation = null
        when (confirmation) {
            is PendingConfirmation.Trash -> executeMutation("post_rs_trashed", "post_rs_error_trash") { cb ->
                postService.trashPost(PostEndpointType.POSTS, confirmation.postId, cb)
            }
            is PendingConfirmation.Delete -> executeMutation("post_rs_deleted", "post_rs_error_delete") { cb ->
                postService.deletePostPermanently(PostEndpointType.POSTS, confirmation.postId, cb)
            }
            is PendingConfirmation.MoveToDraft -> moveToDraftAndEdit(confirmation.postId)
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
                fluxCBridge.fetchAndBridge(postId, site, lastModified) { bridgeResult ->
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
        fluxCBridge.fetchAndBridge(remotePostId, site, lastModified) { result ->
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
    }

    private fun checkNetwork(): Boolean {
        if (!networkUtilsWrapper.isNetworkAvailable()) {
            onSnackbar(SnackbarMessage("no_network_message"))
            return false
        }
        return true
    }

    private fun friendlyErrorMessage(e: Exception? = null, defaultKey: String? = null): String =
        PostRsErrorUtils.friendlyErrorMessage(e, defaultKey, networkUtilsWrapper)

    private fun executeMutation(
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
            for (post in state.posts) {
                if (post.remotePostId == remotePostId) return post
            }
        }
        return null
    }

    private fun bridgeAndOpen(remotePostId: Long, blaze: Boolean = false) {
        if (!checkNetwork()) return
        isOpeningPost = true
        val lastModified = findPost(remotePostId)?.lastModified
        fluxCBridge.fetchAndBridge(remotePostId, site, lastModified) { result ->
            isOpeningPost = false
            result.onSuccess { post ->
                if (blaze) onEvent(PostRsListEvent.PromoteWithBlaze(site, post))
                else onEvent(PostRsListEvent.EditPost(site, post))
            }.onFailure { err ->
                onSnackbar(SnackbarMessage(friendlyErrorMessage(err as? Exception, "post_not_found")))
            }
        }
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
        collections.values.forEach { it.close() }
        collections.clear()
        initializingTabs.clear()
        userRefreshingTabs.clear()
        resolveImageJobs.values.forEach { it.cancel() }
        resolveImageJobs.clear()
        resolveAuthorJobs.values.forEach { it.cancel() }
        resolveAuthorJobs.clear()
        tabStates = emptyMap()
    }

    fun initTab(tab: PostRsListTab) {
        if (collections.containsKey(tab) || initializingTabs.contains(tab)) return
        initializingTabs.add(tab)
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

    private fun registerObservers(tab: PostRsListTab, collection: ObservablePostCollection) {
        collection.addDataObserver { loadItemsForTab(tab) }
        collection.addListInfoObserver { updateListInfoForTab(tab) }
    }

    /** 27.0: returns early if collections[tab] == null; no network pre-check; no refresh job deferral. */
    fun refreshTab(tab: PostRsListTab, isUserRefresh: Boolean = false) {
        val collection = collections[tab] ?: return
        if (isUserRefresh) {
            restClient.clearCaches()
            userRefreshingTabs.add(tab)
            updateTabUiState(tab) { copy(isRefreshing = true, error = null) }
        } else {
            updateTabUiState(tab) { copy(error = null) }
        }
        collection.refresh { res ->
            if (res !is WpRequestResult.Success) {
                val e = toRsException(res)
                userRefreshingTabs.remove(tab)
                val message = friendlyErrorMessage(e)
                if (getTabUiState(tab).posts.isNotEmpty()) {
                    updateTabUiState(tab) { copy(isLoading = false, isRefreshing = false, error = null) }
                    val authError = PostRsErrorUtils.isAuthError(e)
                    onSnackbar(
                        SnackbarMessage(
                            message = message,
                            actionLabel = if (authError) null else "retry",
                            onAction = if (authError) null else ({ refreshTab(tab) }),
                        )
                    )
                } else {
                    updateTabUiState(tab) {
                        copy(
                            isLoading = false,
                            isRefreshing = false,
                            error = message,
                            isAuthError = PostRsErrorUtils.isAuthError(e),
                        )
                    }
                }
            }
        }
    }

    /** 27.0: treats PostInvalidPageNumber as a load-more failure snackbar instead of ending paging cleanly. */
    fun loadMorePosts(tab: PostRsListTab) {
        val collection = collections[tab] ?: return
        val current = getTabUiState(tab)
        if (current.isLoadingMore || current.isRefreshing || !current.canLoadMore) return
        updateTabUiState(tab) { copy(isLoadingMore = true) }
        collection.loadNextPage { res ->
            if (res !is WpRequestResult.Success) {
                val e = toRsException(res)
                updateTabUiState(tab) { copy(isLoadingMore = false) }
                onSnackbar(SnackbarMessage(friendlyErrorMessage(e)))
            }
        }
    }

    private fun loadItemsForTab(tab: PostRsListTab) {
        val collection = collections[tab] ?: return
        val isSearch = searchQuery.isNotBlank()
        val nowMs = mainScheduler.currentTimeMillis()
        val items = collection.loadItems().map { item ->
            item.state.toUiModel(item.id, nowMs, showStatus = isSearch)
        }
        val existingPosts = getTabUiState(tab).posts
        val uiModels = items.map { model ->
            val effectiveTab = if (isSearch) tabForStatus(model.status) else tab
            val existing = existingPosts.firstOrNull { it.remotePostId == model.remotePostId }
            model.copy(
                actions = getMenuActions(effectiveTab, model.hasPassword, model.commentsOpen),
                featuredImageUrl = if (model.featuredImageId != 0L && model.featuredImageId == existing?.featuredImageId) {
                    existing.featuredImageUrl
                } else {
                    null
                },
                authorDisplayName = if (model.authorId != 0L && model.authorId == existing?.authorId) {
                    existing.authorDisplayName
                } else {
                    null
                },
            )
        }
        updateTabUiState(tab) { copy(posts = uiModels, isLoading = false, error = null) }
        resolveFeaturedImages(tab, uiModels)
        resolveAuthorNames(tab, uiModels)
    }

    private fun resolveFeaturedImages(tab: PostRsListTab, posts: List<PostRsUiModel>) {
        val unresolvedIds = posts.filter { it.featuredImageId != 0L && it.featuredImageUrl == null }.map { it.featuredImageId }
        if (unresolvedIds.isEmpty()) return
        resolveImageJobs[tab]?.cancel()
        resolveImageJobs[tab] = restClient.fetchMediaUrls(site, unresolvedIds, THUMBNAIL_SIZE_DP) { urls ->
            if (urls.isEmpty()) return@fetchMediaUrls
            updateTabUiState(tab) {
                copy(posts = this.posts.map { post ->
                    val url = urls[post.featuredImageId]
                    if (url != null) post.copy(featuredImageUrl = url) else post
                })
            }
        }
    }

    /** 27.0: skips author names whenever !isAuthorFilterSupported (e.g. self-hosted multi-author sites). */
    private fun resolveAuthorNames(tab: PostRsListTab, posts: List<PostRsUiModel>) {
        if (!isAuthorFilterSupported || authorFilter == AuthorFilterSelection.ME) return
        val unresolvedIds = posts.filter { it.authorId != 0L && it.authorDisplayName == null }.map { it.authorId }.distinct()
        if (unresolvedIds.isEmpty()) return
        resolveAuthorJobs[tab]?.cancel()
        resolveAuthorJobs[tab] = restClient.fetchUserDisplayNames(site, unresolvedIds) { names ->
            if (names.isEmpty()) return@fetchUserDisplayNames
            updateTabUiState(tab) {
                copy(posts = this.posts.map { post ->
                    val name = names[post.authorId]
                    if (name != null) post.copy(authorDisplayName = name) else post
                })
            }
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
        val hasPosts = getTabUiState(tab).posts.isNotEmpty()
        val errorMessage = if (isError) friendlyErrorMessage() else null

        if (isError && hasPosts) {
            val authError = getTabUiState(tab).isAuthError
            updateTabUiState(tab) {
                copy(
                    isLoading = false,
                    isRefreshing = false,
                    isLoadingMore = false,
                    canLoadMore = morePages,
                    error = null,
                )
            }
            onSnackbar(
                SnackbarMessage(
                    message = errorMessage.orEmpty(),
                    actionLabel = if (authError) null else "retry",
                    onAction = if (authError) null else ({ refreshTab(tab) }),
                )
            )
        } else {
            updateTabUiState(tab) {
                copy(
                    isLoading = isLoading && fetchingFirstPage,
                    isRefreshing = isUserRefresh && fetchingFirstPage,
                    isLoadingMore = listInfo?.state == CollectionListState.FETCHING_NEXT_PAGE,
                    canLoadMore = morePages,
                    error = errorMessage,
                )
            }
        }
    }

    private fun getTabUiState(tab: PostRsListTab): PostTabUiState =
        tabStates[tab] ?: PostTabUiState(isLoading = true)

    private fun updateTabUiState(tab: PostRsListTab, update: PostTabUiState.() -> PostTabUiState) {
        tabStates = tabStates + (tab to getTabUiState(tab).update())
    }

    fun onCleared() {
        collections.values.forEach { it.close() }
        collections.clear()
    }

    companion object {
        private const val PAGE_SIZE = 20
        private const val SEARCH_DEBOUNCE_MS = 250L
        private const val MIN_SEARCH_QUERY_LENGTH = 3
        private const val THUMBNAIL_SIZE_DP = 64
        private val ALL_STATUSES = PostRsListTab.entries.flatMap { it.statuses }.distinct()
    }
}
