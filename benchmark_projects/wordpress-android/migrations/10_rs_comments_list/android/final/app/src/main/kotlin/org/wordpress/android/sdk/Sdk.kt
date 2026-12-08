/*
 * Focused port of the SDK-side APIs used by the comments screens in WordPress Android 26.9:
 * FluxC (SiteModel, CommentStatus, CommentsStore), wordpress-rs (UniffiWpApiClient comment endpoints) and
 * the platform wrappers (network, delayed tasks). The benchmark app binds them to fixture-backed leaves.
 * All network calls are asynchronous: the result is delivered later through the callback.
 */
package org.wordpress.android.sdk

data class SiteModel(val id: Int, val url: String)

/** FluxC comment status. */
enum class CommentStatus { APPROVED, UNAPPROVED, SPAM, TRASH, DELETED, ALL }

/** A request in flight, which can be cancelled; a cancelled request never calls back. */
fun interface Cancellable {
    fun cancel()
}

// --- FluxC ---------------------------------------------------------------------------------------------------

data class CommentEntity(
    val remoteCommentId: Long,
    val authorName: String,
    val content: String,
    val status: CommentStatus,
)

sealed interface FluxCResult<out T> {
    data class Success<T>(val data: T) : FluxCResult<T>
    data class Failure(val message: String?) : FluxCResult<Nothing>
}

data class CommentsPage(val comments: List<CommentEntity>, val hasMore: Boolean)

interface CommentsStore {
    /** Fetches [number] comments with one of [statuses], starting at [offset], newest first. */
    fun fetchComments(site: SiteModel, statuses: List<CommentStatus>, offset: Int, number: Int,
                      callback: (FluxCResult<CommentsPage>) -> Unit): Cancellable

    fun moderateComment(site: SiteModel, remoteCommentId: Long, newStatus: CommentStatus,
                        callback: (FluxCResult<Unit>) -> Unit): Cancellable
}

// --- wordpress-rs ------------------------------------------------------------------------------------------

/** The `status` of a comment, as wordpress-rs (de)serialises it. */
sealed interface RsCommentStatus {
    val value: String

    data object Approved : RsCommentStatus { override val value = "approved" }
    data object Hold : RsCommentStatus { override val value = "hold" }
    data object Spam : RsCommentStatus { override val value = "spam" }
    data object Trash : RsCommentStatus { override val value = "trash" }

    /** A raw status value sent as is. */
    data class Custom(override val value: String) : RsCommentStatus
}

/** Query of `GET /wp/v2/comments`. [page] is 1-based. */
data class CommentListParams(
    val perPage: Int,
    val page: Int = 1,
    val search: String? = null,
    val status: RsCommentStatus? = null,
)

/** A comment with the `view` context. */
data class CommentWithViewContext(
    val id: Long,
    val authorName: String,
    val authorAvatarUrl: String,
    val contentRendered: String,
    val dateGmt: String,
    val postId: Long,
    val status: RsCommentStatus,
)

sealed interface WpRequestResult<out T> {
    /** [nextPageParams] is set on list responses which have a next page. */
    data class Success<T>(val data: T, val nextPageParams: CommentListParams? = null) : WpRequestResult<T>
    data class WpError(val errorMessage: String?) : WpRequestResult<Nothing>
}

interface WpCommentsEndpoint {
    fun listWithViewContext(params: CommentListParams, callback: (WpRequestResult<List<CommentWithViewContext>>) -> Unit): Cancellable
    fun update(commentId: Long, status: RsCommentStatus, callback: (WpRequestResult<CommentWithViewContext>) -> Unit): Cancellable
    fun delete(commentId: Long, callback: (WpRequestResult<Unit>) -> Unit): Cancellable
}

interface UniffiWpApiClient {
    fun comments(): WpCommentsEndpoint
}

interface WpApiClientProvider {
    fun getWpApiClient(site: SiteModel): UniffiWpApiClient
}

// --- platform ------------------------------------------------------------------------------------------------

interface NetworkUtilsWrapper {
    fun isNetworkAvailable(): Boolean
}

/** Main-thread delayed tasks, like a coroutine `delay` or a Handler. */
interface MainScheduler {
    fun postDelayed(delayMs: Long, task: () -> Unit): Cancellable
}

/** A transient message at the bottom of the screen. [message] is a string resource key; [args] fill its placeholders. */
data class SnackbarMessage(
    val message: String,
    val args: List<Any> = emptyList(),
    val actionLabel: String? = null,
    val onAction: (() -> Unit)? = null,
)
