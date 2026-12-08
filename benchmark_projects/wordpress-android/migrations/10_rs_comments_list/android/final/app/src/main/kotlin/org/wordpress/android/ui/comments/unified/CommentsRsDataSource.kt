/*
 * Focused port of ui/comments/unified/CommentsRsDataSource.kt (WordPress Android 27.0): the wordpress-rs backed
 * comment requests shared by the rs comments list and detail. Post title resolution is out of scope.
 */
package org.wordpress.android.ui.comments.unified

import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.CommentListParams
import org.wordpress.android.sdk.CommentStatus
import org.wordpress.android.sdk.CommentWithViewContext
import org.wordpress.android.sdk.RsCommentStatus
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.WpApiClientProvider
import org.wordpress.android.sdk.WpRequestResult

class CommentsRsDataSource(
    private val wpApiClientProvider: WpApiClientProvider,
) {
    /** A comment mapped from [CommentWithViewContext], shared by the detail and list screens. */
    data class RsComment(
        val remoteCommentId: Long,
        val authorName: String,
        val authorAvatarUrl: String,
        val dateGmt: String,
        val contentHtml: String,
        val postId: Long,
        val status: CommentStatus,
    )

    /** Result of a write request, carrying the server error message when one is available. */
    sealed interface RsResult {
        data object Success : RsResult
        data class Error(val message: String?) : RsResult
    }

    /** Result of fetching one page of the comment list. */
    sealed interface RsCommentsPageResult {
        data class Success(
            val comments: List<RsComment>,
            /** Ready-made params for the next page; null when this was the last page. */
            val nextPageParams: CommentListParams?,
        ) : RsCommentsPageResult

        data class Error(val message: String?) : RsCommentsPageResult
    }

    /**
     * Fetches one page of the site's comments. Pass [firstPageParams] for the first page and the
     * previous page's [RsCommentsPageResult.Success.nextPageParams] for subsequent pages.
     */
    fun fetchCommentsPage(site: SiteModel, params: CommentListParams, callback: (RsCommentsPageResult) -> Unit): Cancellable =
        wpApiClientProvider.getWpApiClient(site).comments().listWithViewContext(params) { result ->
            callback(
                when (result) {
                    is WpRequestResult.Success -> RsCommentsPageResult.Success(
                        comments = result.data.map { it.toRsComment() },
                        nextPageParams = result.nextPageParams,
                    )
                    is WpRequestResult.WpError -> RsCommentsPageResult.Error(result.errorMessage)
                }
            )
        }

    fun firstPageParams(status: RsCommentStatus?, search: String? = null): CommentListParams =
        CommentListParams(perPage = COMMENTS_PAGE_SIZE, search = search, status = status)

    fun updateStatus(site: SiteModel, commentId: Long, status: CommentStatus, callback: (RsResult) -> Unit): Cancellable =
        wpApiClientProvider.getWpApiClient(site).comments().update(commentId, status.toRsCommentStatus()) { result ->
            callback(result.toRsResult())
        }

    fun delete(site: SiteModel, commentId: Long, callback: (RsResult) -> Unit): Cancellable =
        wpApiClientProvider.getWpApiClient(site).comments().delete(commentId) { result -> callback(result.toRsResult()) }

    private fun WpRequestResult<*>.toRsResult(): RsResult = when (this) {
        is WpRequestResult.Success -> RsResult.Success
        is WpRequestResult.WpError -> RsResult.Error(errorMessage)
    }

    companion object {
        const val COMMENTS_PAGE_SIZE = 30
    }
}

internal fun CommentWithViewContext.toRsComment() = CommentsRsDataSource.RsComment(
    remoteCommentId = id,
    authorName = authorName,
    authorAvatarUrl = authorAvatarUrl,
    dateGmt = dateGmt,
    contentHtml = contentRendered,
    postId = postId,
    status = status.toAppCommentStatus(),
)

internal fun CommentStatus.toRsCommentStatus(): RsCommentStatus = when (this) {
    CommentStatus.APPROVED -> RsCommentStatus.Approved
    CommentStatus.UNAPPROVED -> RsCommentStatus.Hold
    CommentStatus.SPAM -> RsCommentStatus.Spam
    CommentStatus.TRASH -> RsCommentStatus.Trash
    CommentStatus.DELETED, CommentStatus.ALL -> RsCommentStatus.Custom("all")
}

internal fun RsCommentStatus.toAppCommentStatus(): CommentStatus = when (this) {
    RsCommentStatus.Approved -> CommentStatus.APPROVED
    RsCommentStatus.Hold -> CommentStatus.UNAPPROVED
    RsCommentStatus.Spam -> CommentStatus.SPAM
    RsCommentStatus.Trash -> CommentStatus.TRASH
    is RsCommentStatus.Custom -> if (value == "approve") CommentStatus.APPROVED else CommentStatus.ALL
}
