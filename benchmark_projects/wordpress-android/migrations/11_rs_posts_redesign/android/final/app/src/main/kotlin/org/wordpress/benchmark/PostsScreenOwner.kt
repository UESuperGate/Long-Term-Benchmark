/*
 * Owner of the site's Posts screen (WordPress Android 27.7 final): picks between the legacy FluxC list
 * and the redesigned PostRsListViewModel using WpRsRouting.canUseWpRs(site), wires it to the platform
 * leaves, and exposes the benchmark observation surface.
 */
package org.wordpress.benchmark

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import org.wordpress.android.sdk.AuthorFilterSelection
import org.wordpress.android.sdk.CauseOfOnPostChanged
import org.wordpress.android.sdk.OnPostChanged
import org.wordpress.android.sdk.OnPostUploaded
import org.wordpress.android.sdk.PostModel
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.SnackbarMessage
import org.wordpress.android.ui.posts.LegacyPostListType
import org.wordpress.android.ui.posts.PostsListViewModel
import org.wordpress.android.ui.postsrs.PostRsListEvent
import org.wordpress.android.ui.postsrs.PostRsListTab
import org.wordpress.android.ui.postsrs.PostRsListViewModel
import org.wordpress.android.ui.postsrs.PostRsMenuAction
import org.wordpress.android.ui.postsrs.isHeroFor
import org.wordpress.android.ui.postsrs.toContentListRowUiState
import org.wordpress.android.ui.rs.RsCommentCountFetcher
import org.wordpress.android.ui.rs.RsFluxCBridge
import org.wordpress.android.ui.rs.RsPostChangeListener
import org.wordpress.android.ui.rs.RsReveal
import org.wordpress.android.ui.rs.WpRsRouting
import org.wordpress.android.ui.rs.data.RsSiteRestClient
import org.wordpress.benchmark.sdk.EffectLog
import org.wordpress.benchmark.sdk.FixtureServer

class PostsScreenOwner(@Suppress("unused") private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()
    private lateinit var server: FixtureServer
    private lateinit var wpRsRouting: WpRsRouting
    private var site: SiteModel? = null
    private var legacyList: PostsListViewModel? = null
    private var rsList: PostRsListViewModel? = null
    private val revealRequests = mutableListOf<RsReveal<PostRsListTab>>()
    private var lastSnackbarMessage: String? = null
    private var lastSnackbarActionLabel: String? = null
    private var lastSnackbarAction: (() -> Unit)? = null

    private val showSnackbar: (SnackbarMessage) -> Unit = { message ->
        lastSnackbarMessage = message.message
        lastSnackbarActionLabel = message.actionLabel
        lastSnackbarAction = message.onAction
        log.emit("snackbar", "message" to message.message, "actionLabel" to message.actionLabel)
    }

    fun mount(given: JSONObject) {
        trace += "PostsScreenOwner.mount"
        server = FixtureServer(given, log)
        wpRsRouting = WpRsRouting(server)
        val siteJson = given.optJSONObject("site")
        site = if (siteJson != null) parseSite(siteJson) else SiteModel()
    }

    private fun parseSite(json: JSONObject): SiteModel {
        val origin = when (json.optString("origin", "APP_PASSWORD")) {
            "WPCOM_REST" -> SiteModel.ORIGIN_WPCOM_REST
            "XMLRPC" -> SiteModel.ORIGIN_XMLRPC
            else -> SiteModel.ORIGIN_APP_PASSWORD
        }
        val isSingleUser: Boolean? = if (json.has("isSingleUserSite") && !json.isNull("isSingleUserSite")) {
            json.getBoolean("isSingleUserSite")
        } else {
            null
        }
        return SiteModel(
            id = json.optInt("id", 1),
            siteId = json.optLong("siteId", 1L),
            url = json.optString("url", "https://example.blog"),
            isWpCom = json.optBoolean("isWpCom", false),
            isJetpackConnected = json.optBoolean("isJetpackConnected", false),
            origin = origin,
            apiRestUsernamePlain = json.optString("apiRestUsername").takeIf { it.isNotEmpty() },
            apiRestPasswordPlain = json.optString("apiRestPassword").takeIf { it.isNotEmpty() },
            isSingleUserSite = isSingleUser,
            hasCapabilityEditOthersPosts = json.optBoolean("hasCapabilityEditOthersPosts", true),
            hasCapabilityPublishPosts = json.optBoolean("hasCapabilityPublishPosts", true),
            hasCapabilityViewStats = json.optBoolean("hasCapabilityViewStats", false),
            isPhotonCapable = json.optBoolean("isPhotonCapable", false),
        )
    }

    private fun handleEvent(event: PostRsListEvent) {
        when (event) {
            is PostRsListEvent.EditPost -> log.emit("editPost", "postId" to event.post.remotePostId, "isNewDraft" to event.post.isLocallyChanged)
            is PostRsListEvent.CreatePost -> log.emit("createPost", "siteId" to event.site.siteId)
            is PostRsListEvent.ViewPost -> log.emit("viewPost", "url" to event.url)
            is PostRsListEvent.ReadPost -> log.emit("readPost", "blogId" to event.blogId, "postId" to event.postId)
            is PostRsListEvent.SharePost -> log.emit("sharePost", "url" to event.url, "title" to event.title)
            is PostRsListEvent.PromoteWithBlaze -> log.emit("promoteWithBlaze", "postId" to event.post.remotePostId)
            is PostRsListEvent.ViewStats -> log.emit("viewStats", "siteId" to event.site.siteId, "postId" to event.postId)
            is PostRsListEvent.ViewComments -> log.emit("viewComments", "blogId" to event.blogId, "postId" to event.postId)
            is PostRsListEvent.OpenPostSettings -> log.emit("openPostSettings", "postId" to event.postId)
            is PostRsListEvent.ShowToast -> log.emit("showToast", "message" to event.messageKey)
            is PostRsListEvent.Finish -> log.emit("finish")
        }
    }

    private fun tabOf(event: JSONObject): PostRsListTab =
        PostRsListTab.valueOf(event.optString("tab", PostRsListTab.PUBLISHED.name))

    private fun parseLongList(arr: JSONArray?): List<Long> {
        if (arr == null) return emptyList()
        return (0 until arr.length()).map { arr.getLong(it) }
    }

    private fun dispatchRs(list: PostRsListViewModel, name: String, event: JSONObject): Boolean {
        when (name) {
            "selectTab" -> tabOf(event).let { list.onTabChanged(it); list.initTab(it) }
            "scrollToEnd" -> list.loadMorePosts(tabOf(event))
            "pullToRefresh" -> list.refreshTab(tabOf(event), isUserRefresh = true)
            "settingsSaved" -> list.refreshAllTabs()
            "openSearch" -> list.onSearchOpen()
            "typeSearch" -> list.onSearchQueryChanged(event.getString("query"), tabOf(event))
            "closeSearch" -> list.onSearchClose(tabOf(event))
            "selectAuthorFilter" -> list.onAuthorFilterChanged(AuthorFilterSelection.valueOf(event.getString("selection")), tabOf(event))
            "toggleDensity" -> list.onDensityToggled(tabOf(event))
            "rowsVisible" -> list.onRowsVisible(tabOf(event), parseLongList(event.optJSONArray("postIds")))
            "openPost" -> list.openPost(event.getLong("postId"), tabOf(event))
            "cancelOpeningPost" -> list.cancelOpeningPost()
            "postMenuAction" -> list.onPostMenuAction(event.getLong("postId"), PostRsMenuAction.valueOf(event.getString("action")))
            "confirmPendingAction" -> list.onConfirmPendingAction()
            "dismissPendingAction" -> list.onDismissPendingAction()
            "createNewPost" -> list.createNewPost()
            "screenVisible" -> list.onScreenVisible()
            "screenHidden" -> list.onScreenHidden()
            else -> return false
        }
        return true
    }

    fun dispatch(event: JSONObject) {
        val name = event.getString("name")
        if (name == "postsSequence") {
            val steps = event.getJSONArray("steps")
            for (i in 0 until steps.length()) {
                dispatch(steps.getJSONObject(i))
            }
            return
        }
        trace += "PostsScreenOwner.$name"
        val list = rsList
        if (list != null && dispatchRs(list, name, event)) return
        when (name) {
            "openPosts" -> {
                val targetSite = site
                if (wpRsRouting.canUseWpRs(targetSite)) {
                    rsList = PostRsListViewModel(
                        selectedSite = targetSite,
                        serviceProvider = server,
                        restClient = RsSiteRestClient(server, server),
                        postStore = server,
                        fluxCBridge = RsFluxCBridge(server, server, server),
                        blazeFeatureUtils = server,
                        networkUtilsWrapper = server,
                        accountStore = server,
                        appPrefsWrapper = server,
                        mainScheduler = server,
                        changeListener = RsPostChangeListener(server, server, server),
                        statsDataSource = server,
                        commentCountFetcher = RsCommentCountFetcher(server),
                        onEvent = ::handleEvent,
                        onSnackbar = showSnackbar,
                        onReveal = { reveal -> revealRequests += reveal },
                    ).also { it.initTab(PostRsListTab.PUBLISHED) }
                } else if (targetSite != null) {
                    legacyList = PostsListViewModel(targetSite, server).also { it.start(LegacyPostListType.PUBLISHED) }
                }
            }
            "selectTab" -> legacyList?.start(LegacyPostListType.valueOf(tabOf(event).name))
            "scrollToEnd" -> legacyList?.requestNextPage()
            "pullToRefresh" -> legacyList?.reload()
            "toggleDensity", "rowsVisible", "cancelOpeningPost", "screenVisible", "screenHidden", "settingsSaved" -> Unit
            "fluxcPostChanged" -> {
                val localPostId = event.optInt("localPostId", 1)
                val localSiteId = event.optInt("localSiteId", site?.id ?: 1)
                val isPage = event.optBoolean("isPage", false)
                val isError = event.optBoolean("isError", false)
                val isLocalUpdate = event.optBoolean("isLocalUpdate", false)
                val causeName = event.optString("cause", "UPDATE")
                if (server.getPostByLocalPostId(localPostId) == null) {
                    server.insertOrUpdatePost(
                        PostModel(localPostId = localPostId, localSiteId = localSiteId, isPage = isPage),
                        overwriteLocalChanges = true,
                    )
                }
                val cause = when (causeName) {
                    "UPDATE" -> CauseOfOnPostChanged.UpdatePost(localPostId, isLocalUpdate)
                    "DELETE" -> CauseOfOnPostChanged.DeletePost(localPostId)
                    "RESTORE" -> CauseOfOnPostChanged.RestorePost(localPostId)
                    else -> CauseOfOnPostChanged.Other
                }
                server.emitOnPostChanged(OnPostChanged(cause, isError))
            }
            "fluxcPostUploaded" -> {
                val remotePostId = event.getLong("remotePostId")
                val localSiteId = event.optInt("localSiteId", site?.id ?: 1)
                val isPage = event.optBoolean("isPage", false)
                val status = event.optString("status", "publish")
                val isError = event.optBoolean("isError", false)
                server.emitOnPostUploaded(
                    OnPostUploaded(
                        PostModel(
                            localSiteId = localSiteId,
                            remotePostId = remotePostId,
                            status = status,
                            isPage = isPage,
                        ),
                        isError,
                    )
                )
            }
            "snackbarAction" -> {
                val action = lastSnackbarAction
                lastSnackbarMessage = null
                lastSnackbarActionLabel = null
                lastSnackbarAction = null
                action?.invoke()
            }
            "serverRespond" -> server.respond(event.optInt("index", 0))
            "serverRespondAll" -> server.respondAll()
            "serverFailNextList" -> server.failNextList(
                event.optString("message").takeIf { it.isNotEmpty() },
                event.optString("reason").takeIf { it.isNotEmpty() },
                event.optString("errorCode").takeIf { it.isNotEmpty() },
            )
            "serverInsertPost" -> server.insertPost(event.getJSONObject("post"))
            "networkChanged" -> server.setNetwork(event.getBoolean("available"))
            "clockAdvance" -> server.advance(event.getLong("ms"))
            else -> throw IllegalArgumentException("Unsupported posts screen event: $name")
        }
    }

    fun snapshot(): JSONObject {
        val result = JSONObject().put("screen", when {
            rsList != null -> "rs"
            legacyList != null -> "legacy"
            else -> JSONObject.NULL
        })
        result.put("preferences", JSONObject()
            .put("postListAuthorSelection", server.postListAuthorSelection.name)
            .put("isContentListCondensed", server.isContentListCondensed))
        rsList?.let { list ->
            val tabs = JSONObject()
            list.tabStates.forEach { (tab, state) ->
                val showDateGroups = list.showDateGroupsFor(tab)
                val itemsArr = JSONArray()
                state.items.forEach { post ->
                    val rowUi = post.toContentListRowUiState()
                    val rowActions = list.rowActionsFor(post)
                    itemsArr.put(JSONObject()
                        .put("remoteId", rowUi.id)
                        .put("title", rowUi.title)
                        .put("excerpt", rowUi.excerpt)
                        .put("date", rowUi.dateLabel)
                        .put("authorId", post.authorId)
                        .put("authorDisplayName", rowUi.authorName ?: JSONObject.NULL)
                        .put("featuredImageId", post.featuredImageId)
                        .put("thumbnailUrl", rowUi.thumbnailImageUrl ?: JSONObject.NULL)
                        .put("heroUrl", rowUi.heroImageUrl ?: JSONObject.NULL)
                        .put("isFeaturedImageUnresolvable", post.isFeaturedImageUnresolvable)
                        .put("isHero", post.isHeroFor(showDateGroups, list.density))
                        .put("viewCount", rowUi.viewCount ?: JSONObject.NULL)
                        .put("commentCount", rowUi.commentCount ?: JSONObject.NULL)
                        .put("areMetricsPending", rowUi.areMetricsPending)
                        .put("badges", JSONArray(rowUi.badges))
                        .put("statusLabel", post.statusLabelKey ?: JSONObject.NULL)
                        .put("quickActions", JSONArray(rowActions.quickActions.map { it.type.name }))
                        .put("menuActions", JSONArray(rowActions.menuActions.map { it.name })))
                }
                tabs.put(tab.name, JSONObject()
                    .put("isLoading", state.isLoading)
                    .put("isRefreshing", state.isRefreshing)
                    .put("isLoadingMore", state.isLoadingMore)
                    .put("canLoadMore", state.canLoadMore)
                    .put("error", state.error ?: JSONObject.NULL)
                    .put("isAuthError", state.isAuthError)
                    .put("items", itemsArr))
            }
            val revealsArr = JSONArray()
            revealRequests.forEach { r ->
                revealsArr.put(JSONObject().put("tab", r.tab.name).put("remoteId", r.remoteId))
            }
            result.put("rs", JSONObject()
                .put("density", list.density.name)
                .put("authorFilter", list.authorFilter.name)
                .put("isAuthorFilterSupported", list.isAuthorFilterSupported)
                .put("isSearchActive", list.isSearchActive)
                .put("searchQuery", list.searchQuery)
                .put("isOpeningPost", list.isOpeningPost)
                .put("pendingConfirmation", list.pendingConfirmation?.let {
                    JSONObject().put("type", it.type).put("postId", it.postId)
                } ?: JSONObject.NULL)
                .put("revealRequests", revealsArr)
                .put("tabs", tabs))
        }
        legacyList?.uiState?.let { state ->
            result.put("legacy", JSONObject()
                .put("postIds", JSONArray(state.posts.map { it.remotePostId }))
                .put("isLoading", state.isLoading)
                .put("hasMore", state.hasMore)
                .put("error", state.error ?: JSONObject.NULL))
        }
        result.put("lastSnackbar", lastSnackbarMessage?.let { msg ->
            JSONObject()
                .put("message", msg)
                .put("actionLabel", lastSnackbarActionLabel ?: JSONObject.NULL)
        } ?: JSONObject.NULL)
        return result
    }

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)
}
