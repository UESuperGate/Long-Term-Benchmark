/*
 * Owner of the site's Comments screen: the production entry point that picks the comments list implementation,
 * wires it to FluxC, wordpress-rs and the platform leaves, renders its state for MainActivity, and is the public
 * observation surface described in the integration contract.
 */
package org.wordpress.benchmark

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import org.wordpress.android.sdk.CommentStatus
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.SnackbarMessage
import org.wordpress.android.ui.comments.unified.BatchModerationStatus
import org.wordpress.android.ui.comments.unified.CommentFilter
import org.wordpress.android.ui.comments.unified.ExperimentalFeatures
import org.wordpress.android.ui.comments.unified.CommentsRsDataSource
import org.wordpress.android.ui.comments.unified.UnifiedCommentListViewModel
import org.wordpress.android.ui.commentsrs.CommentBrowsingSession
import org.wordpress.android.ui.commentsrs.CommentsRsBatchAction
import org.wordpress.android.ui.commentsrs.CommentsRsListEvent
import org.wordpress.android.ui.commentsrs.CommentsRsListTab
import org.wordpress.android.ui.commentsrs.CommentsRsListViewModel
import org.wordpress.benchmark.sdk.EffectLog
import org.wordpress.benchmark.sdk.FixtureServer

data class UiCommentRow(val id: Long, val author: String, val snippet: String, val status: String)

data class UiSnackbar(val message: String, val actionLabel: String?)

class CommentsScreenOwner(@Suppress("unused") private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()
    private lateinit var server: FixtureServer
    private lateinit var site: SiteModel
    private lateinit var experimentalFeatures: ExperimentalFeatures
    private var legacyList: UnifiedCommentListViewModel? = null
    private var legacyTab: CommentFilter = CommentFilter.ALL
    private var rsList: CommentsRsListViewModel? = null
    private val browsingSession = CommentBrowsingSession()
    private var lastSnackbar: UiSnackbar? = null
    private var lastSnackbarAction: (() -> Unit)? = null

    private val showSnackbar: (SnackbarMessage) -> Unit = { message ->
        lastSnackbar = UiSnackbar(message.message, message.actionLabel)
        lastSnackbarAction = message.onAction
        log.emit("snackbar", "message" to message.message, "args" to JSONArray(message.args), "actionLabel" to message.actionLabel)
    }

    fun mount(given: JSONObject) {
        trace += "CommentsScreenOwner.mount"
        server = FixtureServer(given, log)
        val siteJson = given.optJSONObject("site") ?: JSONObject()
        site = SiteModel(siteJson.optInt("id", 1), siteJson.optString("url", "https://example.blog"))
        val features = given.optJSONArray("experimentalFeatures") ?: JSONArray()
        experimentalFeatures = ExperimentalFeatures((0 until features.length()).map { features.getString(it) }.toSet())
        legacyList = null
        legacyTab = CommentFilter.ALL
        rsList = null
        lastSnackbar = null
        lastSnackbarAction = null
    }

    private fun legacy() = legacyList ?: error("the legacy comments list is not displayed")

    private fun tabOf(event: JSONObject) = CommentsRsListTab.valueOf(event.optString("tab", rsList?.currentTab?.name ?: "ALL"))

    /** The rs list handles the screen events when it is displayed (RS_UNIFIED_COMMENTS experimental feature). */
    private fun dispatchRs(list: CommentsRsListViewModel, name: String, event: JSONObject): Boolean {
        when (name) {
            "selectTab" -> tabOf(event).let { list.onTabChanged(it); list.initTab(it) }
            "scrollToEnd" -> list.loadMore(tabOf(event))
            "pullToRefresh" -> list.refreshTab(tabOf(event), isUserRefresh = true)
            "openSearch" -> list.onSearchOpen()
            "typeSearch" -> list.onSearchQueryChanged(event.getString("query"))
            "closeSearch" -> list.onSearchClose(tabOf(event))
            "tapComment" -> list.onCommentClick(event.getLong("commentId"))
            "longPressComment" -> list.onCommentLongClick(event.getLong("commentId"))
            "clearSelection" -> list.onClearSelection()
            "batchAction" -> list.onBatchAction(CommentsRsBatchAction.valueOf(event.getString("action")), tabOf(event))
            "confirmPendingAction" -> list.onConfirmPendingAction(tabOf(event))
            "dismissPendingAction" -> list.onDismissPendingAction()
            else -> return false
        }
        return true
    }

    private fun statusOf(action: String) = when (action) {
        "APPROVE", "NOT_SPAM", "UNTRASH" -> CommentStatus.APPROVED
        "UNAPPROVE" -> CommentStatus.UNAPPROVED
        "SPAM" -> CommentStatus.SPAM
        "TRASH" -> CommentStatus.TRASH
        "DELETE" -> CommentStatus.DELETED
        else -> error("unknown batch action $action")
    }

    fun dispatch(event: JSONObject) {
        val name = event.getString("name")
        trace += "CommentsScreenOwner.$name"
        val list = rsList
        if (list != null && dispatchRs(list, name, event)) return
        when (name) {
            "openComments" -> if (experimentalFeatures.isEnabled(ExperimentalFeatures.Feature.RS_UNIFIED_COMMENTS)) {
                rsList = CommentsRsListViewModel(
                    site = site,
                    commentsRsDataSource = CommentsRsDataSource(server),
                    networkUtilsWrapper = server,
                    mainScheduler = server,
                    commentBrowsingSession = browsingSession,
                    onEvent = { event ->
                        if (event is CommentsRsListEvent.OpenCommentDetail) log.emit("openCommentDetail", "commentId" to event.remoteCommentId)
                    },
                    onSnackbar = showSnackbar,
                ).also {
                    it.onTabChanged(CommentsRsListTab.ALL)
                    it.initTab(CommentsRsListTab.ALL)
                }
            } else {
                legacyTab = CommentFilter.ALL
                legacyList = UnifiedCommentListViewModel(site, server, showSnackbar) { id ->
                    log.emit("openCommentDetail", "commentId" to id)
                }.also { it.start(CommentFilter.ALL) }
            }
            "selectTab" -> {
                val filter = CommentFilter.valueOf(event.getString("tab"))
                legacyTab = filter
                legacy().start(filter)
            }
            "scrollToEnd" -> legacy().requestNextPage()
            "pullToRefresh" -> legacy().reload()
            "tapComment" -> legacy().uiState.comments.firstOrNull { it.remoteCommentId == event.getLong("commentId") }?.let { legacy().onItemClick(it) }
            "longPressComment" -> legacy().uiState.comments.firstOrNull { it.remoteCommentId == event.getLong("commentId") }?.let { legacy().onItemLongClick(it) }
            "clearSelection" -> legacy().clearActionModeSelection()
            "batchAction" -> legacy().performBatchModeration(statusOf(event.getString("action")))
            "confirmPendingAction" -> legacy().onBatchModerationConfirmed()
            "dismissPendingAction" -> legacy().onBatchModerationConfirmationCanceled()
            "snackbarAction" -> {
                val action = lastSnackbarAction
                lastSnackbar = null
                lastSnackbarAction = null
                action?.invoke()
            }
            "serverRespond" -> server.respond(event.optInt("index", 0))
            "serverRespondAll" -> server.respondAll()
            "serverFailNextList" -> server.failNextList(event.optString("message").takeIf { it.isNotEmpty() })
            "serverInsertComment" -> server.insertComment(event.getJSONObject("comment"))
            "networkChanged" -> server.setNetwork(event.getBoolean("available"))
            "clockAdvance" -> server.advance(event.getLong("ms"))
            else -> throw IllegalArgumentException("Unsupported comments screen event: $name")
        }
    }

    fun snapshot(): JSONObject {
        val result = JSONObject().put("screen", when {
            rsList != null -> "rs"
            legacyList != null -> "legacy"
            else -> JSONObject.NULL
        })
        rsList?.let { list ->
            val tabs = JSONObject()
            list.tabStates.forEach { (tab, state) ->
                tabs.put(tab.name, JSONObject()
                    .put("commentIds", JSONArray(state.comments.map { it.remoteCommentId }))
                    .put("isLoading", state.isLoading)
                    .put("isRefreshing", state.isRefreshing)
                    .put("isLoadingMore", state.isLoadingMore)
                    .put("canLoadMore", state.canLoadMore)
                    .put("error", state.error ?: JSONObject.NULL))
            }
            val currentTab = list.currentTab ?: CommentsRsListTab.ALL
            result.put("rs", JSONObject()
                .put("currentTab", currentTab.name)
                .put("tabs", tabs)
                .put("isSearchActive", list.isSearchActive)
                .put("searchQuery", list.searchQuery)
                .put("selectedIds", JSONArray(list.selectedIds.sorted()))
                .put("selectionActions", JSONArray(list.selectionActions(currentTab).map { (action, enabled) ->
                    JSONObject().put("action", action.name).put("enabled", enabled)
                }))
                .put("pendingConfirmation", list.pendingConfirmation?.let {
                    JSONObject().put("action", it.action.name).put("commentIds", JSONArray(it.commentIds))
                } ?: JSONObject.NULL)
                .put("browsingSession", if (browsingSession.site == null) JSONObject.NULL else JSONObject()
                    .put("commentIds", JSONArray(browsingSession.commentIds))
                    .put("hasNextPage", browsingSession.nextPageParams != null)))
        }
        legacyList?.uiState?.let { state ->
            result.put("legacy", JSONObject()
                .put("commentIds", JSONArray(state.comments.map { it.remoteCommentId }))
                .put("isLoading", state.isLoading)
                .put("hasMore", state.hasMore)
                .put("error", state.error ?: JSONObject.NULL)
                .put("selectedIds", JSONArray(state.selectedIds.sorted()))
                .put("pendingConfirmation", (state.batchModerationStatus as? BatchModerationStatus.AskingToModerate)?.commentStatus?.name ?: JSONObject.NULL))
        }
        return result
    }

    fun uiCurrentTab(): String = rsList?.let { it.currentTab?.name ?: "ALL" } ?: legacyTab.name

    fun uiVisibleComments(): List<UiCommentRow> {
        val rs = rsList
        if (rs != null) {
            val tab = rs.currentTab ?: CommentsRsListTab.ALL
            return rs.tabStates[tab]?.comments.orEmpty().map {
                UiCommentRow(it.remoteCommentId, it.authorName, it.snippet, it.status.name)
            }
        }
        return legacyList?.uiState?.comments.orEmpty().map {
            UiCommentRow(it.remoteCommentId, it.authorName, it.content, it.status.name)
        }
    }

    fun uiSnackbar(): UiSnackbar? = lastSnackbar

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)
}
