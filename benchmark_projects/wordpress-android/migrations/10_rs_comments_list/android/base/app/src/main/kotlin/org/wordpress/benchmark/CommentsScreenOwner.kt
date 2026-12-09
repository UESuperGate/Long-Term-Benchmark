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
import org.wordpress.android.ui.comments.unified.UnifiedCommentListViewModel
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
        lastSnackbar = null
        lastSnackbarAction = null
    }

    private fun legacy() = legacyList ?: error("the legacy comments list is not displayed")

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
        when (name) {
            "openComments" -> {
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
        val result = JSONObject().put("screen", if (legacyList != null) "legacy" else JSONObject.NULL)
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

    fun uiCurrentTab(): String = legacyTab.name

    fun uiVisibleComments(): List<UiCommentRow> =
        legacyList?.uiState?.comments.orEmpty().map {
            UiCommentRow(it.remoteCommentId, it.authorName, it.content, it.status.name)
        }

    fun uiSnackbar(): UiSnackbar? = lastSnackbar

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)
}
