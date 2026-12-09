/*
 * Owner of the site's Posts screen (WordPress Android 27.0 base): picks between the legacy FluxC list
 * and the pre-redesign PostRsListViewModel using ActivityLauncher.shouldUseNewPostList(site), wires it
 * to the platform leaves, and exposes the benchmark observation surface.
 */
package org.wordpress.benchmark

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import org.wordpress.android.sdk.AuthorFilterSelection
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.SnackbarMessage
import org.wordpress.android.ui.posts.LegacyPostListType
import org.wordpress.android.ui.posts.PostsListViewModel
import org.wordpress.android.ui.postsrs.PostRsFluxCBridge
import org.wordpress.android.ui.postsrs.PostRsListEvent
import org.wordpress.android.ui.postsrs.PostRsListTab
import org.wordpress.android.ui.postsrs.PostRsListViewModel
import org.wordpress.android.ui.postsrs.PostRsMenuAction
import org.wordpress.android.ui.postsrs.data.PostRsRestClient
import org.wordpress.benchmark.sdk.EffectLog
import org.wordpress.benchmark.sdk.FixtureServer

class PostsScreenOwner(@Suppress("unused") private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()
    private lateinit var server: FixtureServer
    private var site: SiteModel? = null
    private var legacyList: PostsListViewModel? = null
    private var rsList: PostRsListViewModel? = null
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

    /** WordPress Android 27.0 ActivityLauncher.shouldUseNewPostList: requires an application password. */
    private fun shouldUseNewPostList(site: SiteModel?): Boolean = site != null && site.hasApplicationPassword()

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
            "openPost" -> list.openPost(event.getLong("postId"), tabOf(event))
            "postMenuAction" -> list.onPostMenuAction(event.getLong("postId"), PostRsMenuAction.valueOf(event.getString("action")))
            "confirmPendingAction" -> list.onConfirmPendingAction()
            "dismissPendingAction" -> list.onDismissPendingAction()
            "createNewPost" -> list.createNewPost()
            // Events introduced in 27.7 (no-op in 27.0 base so cases fail semantically without uncaught exceptions)
            "toggleDensity", "rowsVisible", "cancelOpeningPost", "screenVisible", "screenHidden" -> Unit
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
                if (shouldUseNewPostList(targetSite)) {
                    rsList = PostRsListViewModel(
                        selectedSite = targetSite,
                        serviceProvider = server,
                        restClient = PostRsRestClient(server, server),
                        postStore = server,
                        fluxCBridge = PostRsFluxCBridge(server, server, server),
                        blazeFeatureUtils = server,
                        networkUtilsWrapper = server,
                        accountStore = server,
                        appPrefsWrapper = server,
                        mainScheduler = server,
                        onEvent = ::handleEvent,
                        onSnackbar = showSnackbar,
                    ).also { it.initTab(PostRsListTab.PUBLISHED) }
                } else if (targetSite != null) {
                    legacyList = PostsListViewModel(targetSite, server).also { it.start(LegacyPostListType.PUBLISHED) }
                }
            }
            "selectTab" -> legacyList?.start(LegacyPostListType.valueOf(tabOf(event).name))
            "scrollToEnd" -> legacyList?.requestNextPage()
            "pullToRefresh" -> legacyList?.reload()
            "toggleDensity", "rowsVisible", "cancelOpeningPost", "screenVisible", "screenHidden",
            "fluxcPostChanged", "fluxcPostUploaded", "settingsSaved" -> Unit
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
                val itemsArr = JSONArray()
                state.posts.forEach { post ->
                    itemsArr.put(JSONObject()
                        .put("remoteId", post.remotePostId)
                        .put("title", post.title)
                        .put("excerpt", post.excerpt)
                        .put("date", post.date)
                        .put("authorId", post.authorId)
                        .put("authorDisplayName", post.authorDisplayName ?: JSONObject.NULL)
                        .put("featuredImageId", post.featuredImageId)
                        .put("thumbnailUrl", post.featuredImageUrl ?: JSONObject.NULL)
                        .put("heroUrl", JSONObject.NULL)
                        .put("isFeaturedImageUnresolvable", false)
                        .put("isHero", false)
                        .put("viewCount", JSONObject.NULL)
                        .put("commentCount", JSONObject.NULL)
                        .put("areMetricsPending", false)
                        .put("badges", JSONArray(post.badges))
                        .put("statusLabel", post.statusLabelKey ?: JSONObject.NULL)
                        .put("quickActions", JSONArray())
                        .put("menuActions", JSONArray(post.actions.map { it.name })))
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
            result.put("rs", JSONObject()
                .put("density", JSONObject.NULL)
                .put("authorFilter", list.authorFilter.name)
                .put("isAuthorFilterSupported", list.isAuthorFilterSupported)
                .put("isSearchActive", list.isSearchActive)
                .put("searchQuery", list.searchQuery)
                .put("isOpeningPost", list.isOpeningPost)
                .put("pendingConfirmation", list.pendingConfirmation?.let {
                    JSONObject().put("type", it.type).put("postId", it.postId)
                } ?: JSONObject.NULL)
                .put("revealRequests", JSONArray())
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
