/*
 * Fixture-backed leaves standing in for the WordPress.com/self-hosted REST API (reached through FluxC and
 * wordpress-rs), the network state and the main-thread clock. Production code only sees the interfaces from
 * org.wordpress.android.sdk. Every request is appended to the effect log when it is sent.
 */
package org.wordpress.benchmark.sdk

import org.json.JSONArray
import org.json.JSONObject
import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.CommentEntity
import org.wordpress.android.sdk.CommentListParams
import org.wordpress.android.sdk.CommentStatus
import org.wordpress.android.sdk.CommentWithViewContext
import org.wordpress.android.sdk.CommentsPage
import org.wordpress.android.sdk.CommentsStore
import org.wordpress.android.sdk.FluxCResult
import org.wordpress.android.sdk.MainScheduler
import org.wordpress.android.sdk.NetworkUtilsWrapper
import org.wordpress.android.sdk.RsCommentStatus
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.UniffiWpApiClient
import org.wordpress.android.sdk.WpApiClientProvider
import org.wordpress.android.sdk.WpCommentsEndpoint
import org.wordpress.android.sdk.WpRequestResult

class EffectLog {
    val rows = JSONArray()
    fun emit(name: String, vararg fields: Pair<String, Any?>) {
        val row = JSONObject().put("name", name)
        fields.forEach { (k, v) -> row.put(k, v ?: JSONObject.NULL) }
        rows.put(row)
    }
}

private class ServerComment(val id: Long, val author: String, val content: String, var status: String, val postId: Long)

class FixtureServer(given: JSONObject, private val log: EffectLog) : WpApiClientProvider, CommentsStore, NetworkUtilsWrapper, MainScheduler {
    private val config = given.optJSONObject("server") ?: JSONObject()
    private val pageSize = config.optInt("pageSize", 30)
    private val deferResponses = config.optBoolean("deferResponses", false)
    private val failingCommentIds = (config.optJSONArray("failingCommentIds") ?: JSONArray()).let { a -> (0 until a.length()).map { a.getLong(it) }.toSet() }
    private val comments = (config.optJSONArray("comments") ?: JSONArray()).let { a ->
        (0 until a.length()).map { a.getJSONObject(it) }.map {
            ServerComment(it.getLong("id"), it.optString("author"), it.optString("content"), it.getString("status"), it.optLong("postId"))
        }.toMutableList()
    }
    private var networkAvailable = given.optBoolean("network", true)
    private var failNextListMessage: String? = null
    private var failNextList = false

    private class Pending(val deliver: () -> Unit) {
        var cancelled = false
    }

    private val pending = mutableListOf<Pending>()

    private fun dispatch(deliver: () -> Unit): Cancellable {
        val request = Pending(deliver)
        if (deferResponses) pending += request else deliver()
        return Cancellable { request.cancelled = true }
    }

    /** The server answers the [index]-th (0 = oldest) request still waiting for a response. */
    fun respond(index: Int) {
        pending.removeAll { it.cancelled }
        if (index !in pending.indices) error("no pending request #$index")
        pending.removeAt(index).deliver()
    }

    fun respondAll() {
        while (true) {
            pending.removeAll { it.cancelled }
            if (pending.isEmpty()) return
            pending.removeAt(0).deliver()
        }
    }

    fun failNextList(message: String?) {
        failNextList = true
        failNextListMessage = message
    }

    fun insertComment(json: JSONObject) {
        comments.add(0, ServerComment(json.getLong("id"), json.optString("author"), json.optString("content"), json.getString("status"), json.optLong("postId")))
    }

    fun setNetwork(available: Boolean) {
        networkAvailable = available
    }

    override fun isNetworkAvailable() = networkAvailable

    // --- clock ---------------------------------------------------------------------------------------------
    private class Timer(val at: Long, val task: () -> Unit) {
        var cancelled = false
    }

    private var now = 0L
    private val timers = mutableListOf<Timer>()

    override fun postDelayed(delayMs: Long, task: () -> Unit): Cancellable {
        val timer = Timer(now + delayMs, task)
        timers += timer
        return Cancellable { timer.cancelled = true }
    }

    fun advance(ms: Long) {
        val target = now + ms
        while (true) {
            val next = timers.filter { !it.cancelled && it.at <= target }.minByOrNull { it.at } ?: break
            timers.remove(next)
            now = next.at
            next.task()
        }
        now = target
        timers.removeAll { it.cancelled }
    }

    // --- shared data -----------------------------------------------------------------------------------------
    private fun matchesStatus(comment: ServerComment, query: String?): Boolean = when (query) {
        null, "all" -> comment.status == "approved" || comment.status == "hold"
        "approve" -> comment.status == "approved"
        else -> comment.status == query
    }

    private fun rsStatus(value: String): RsCommentStatus = when (value) {
        "approved" -> RsCommentStatus.Approved
        "hold" -> RsCommentStatus.Hold
        "spam" -> RsCommentStatus.Spam
        "trash" -> RsCommentStatus.Trash
        else -> RsCommentStatus.Custom(value)
    }

    private fun ServerComment.toView() = CommentWithViewContext(id, author, "https://gravatar.example/$id", "<p>$content</p>",
        "2026-10-0${(id % 9) + 1}T10:00:00", postId, rsStatus(status))

    // --- wordpress-rs ------------------------------------------------------------------------------------------
    private val endpoint = object : WpCommentsEndpoint {
        override fun listWithViewContext(
            params: CommentListParams,
            callback: (WpRequestResult<List<CommentWithViewContext>>) -> Unit,
        ): Cancellable {
            log.emit("listComments", "status" to params.status?.value, "search" to params.search, "page" to params.page)
            val fail = failNextList.also { failNextList = false }
            val failMessage = failNextListMessage
            return dispatch {
                if (fail) {
                    callback(WpRequestResult.WpError(failMessage))
                    return@dispatch
                }
                val matching = comments.filter { matchesStatus(it, params.status?.value) }
                    .filter { c -> params.search.isNullOrBlank() || c.author.contains(params.search, true) || c.content.contains(params.search, true) }
                val from = (params.page - 1) * pageSize
                val page = matching.drop(from).take(pageSize).map { it.toView() }
                val next = if (from + pageSize < matching.size) params.copy(page = params.page + 1) else null
                callback(WpRequestResult.Success(page, next))
            }
        }

        override fun update(commentId: Long, status: RsCommentStatus, callback: (WpRequestResult<CommentWithViewContext>) -> Unit): Cancellable {
            log.emit("updateComment", "commentId" to commentId, "status" to status.value)
            return dispatch {
                val comment = comments.firstOrNull { it.id == commentId }
                if (comment == null || commentId in failingCommentIds) {
                    callback(WpRequestResult.WpError("rest_cannot_edit"))
                } else {
                    comment.status = status.value
                    callback(WpRequestResult.Success(comment.toView()))
                }
            }
        }

        override fun delete(commentId: Long, callback: (WpRequestResult<Unit>) -> Unit): Cancellable {
            log.emit("deleteComment", "commentId" to commentId)
            return dispatch {
                if (commentId in failingCommentIds || comments.none { it.id == commentId }) {
                    callback(WpRequestResult.WpError("rest_cannot_delete"))
                } else {
                    comments.removeAll { it.id == commentId }
                    callback(WpRequestResult.Success(Unit))
                }
            }
        }
    }

    override fun getWpApiClient(site: SiteModel): UniffiWpApiClient = object : UniffiWpApiClient {
        override fun comments() = endpoint
    }

    // --- FluxC ---------------------------------------------------------------------------------------------
    private fun fluxStatus(value: String) = when (value) {
        "approved" -> CommentStatus.APPROVED
        "hold" -> CommentStatus.UNAPPROVED
        "spam" -> CommentStatus.SPAM
        else -> CommentStatus.TRASH
    }

    override fun fetchComments(
        site: SiteModel, statuses: List<CommentStatus>, offset: Int, number: Int,
        callback: (FluxCResult<CommentsPage>) -> Unit,
    ): Cancellable {
        log.emit("fluxcFetchComments", "statuses" to JSONArray(statuses.map { it.name }), "offset" to offset)
        return dispatch {
            val matching = comments.filter { fluxStatus(it.status) in statuses }
            val page = matching.drop(offset).take(number).map { CommentEntity(it.id, it.author, it.content, fluxStatus(it.status)) }
            callback(FluxCResult.Success(CommentsPage(page, offset + number < matching.size)))
        }
    }

    override fun moderateComment(site: SiteModel, remoteCommentId: Long, newStatus: CommentStatus, callback: (FluxCResult<Unit>) -> Unit): Cancellable {
        log.emit("fluxcModerateComment", "commentId" to remoteCommentId, "status" to newStatus.name)
        return dispatch {
            val comment = comments.firstOrNull { it.id == remoteCommentId }
            if (comment == null || remoteCommentId in failingCommentIds) {
                callback(FluxCResult.Failure("moderation failed"))
            } else {
                if (newStatus == CommentStatus.DELETED) comments.remove(comment) else comment.status = when (newStatus) {
                    CommentStatus.APPROVED -> "approved"
                    CommentStatus.UNAPPROVED -> "hold"
                    CommentStatus.SPAM -> "spam"
                    else -> "trash"
                }
                callback(FluxCResult.Success(Unit))
            }
        }
    }
}
