/*
 * Port of ui/commentsrs/{CommentsRsListTab,CommentsRsListUiState,CommentsRsListEvent,CommentBrowsingSession}.kt
 * (WordPress Android 27.0). String resources are replaced by their resource keys.
 */
package org.wordpress.android.ui.commentsrs

import org.wordpress.android.sdk.CommentListParams
import org.wordpress.android.sdk.CommentStatus
import org.wordpress.android.sdk.RsCommentStatus
import org.wordpress.android.sdk.SiteModel

/**
 * Filter tabs for the rs comments list. [queryStatus] is the `status` query param for `/wp/v2/comments`. Two tabs use
 * [RsCommentStatus.Custom] because `WP_Comment_Query` only recognises the literal values `approve` and `all` — `all`
 * means approved+hold, matching the legacy ALL filter.
 */
enum class CommentsRsListTab(val queryStatus: RsCommentStatus) {
    ALL(RsCommentStatus.Custom("all")),
    PENDING(RsCommentStatus.Hold),
    APPROVED(RsCommentStatus.Custom("approve")),
    SPAM(RsCommentStatus.Spam),
    TRASHED(RsCommentStatus.Trash),
}

/** One comment row. */
data class CommentRsUiModel(
    val remoteCommentId: Long,
    val authorName: String,
    val snippet: String,
    val status: CommentStatus,
    val postId: Long,
) {
    val isPending: Boolean get() = status == CommentStatus.UNAPPROVED
}

data class CommentsTabUiState(
    val comments: List<CommentRsUiModel> = emptyList(),
    val isLoading: Boolean = false,
    val isRefreshing: Boolean = false,
    val isLoadingMore: Boolean = false,
    val canLoadMore: Boolean = false,
    val error: String? = null,
)

/** A destructive batch [action] awaiting user confirmation, to be applied to [commentIds]. */
data class PendingConfirmation(val action: CommentsRsBatchAction, val commentIds: List<Long>)

/**
 * Batch moderation actions offered in selection mode. Each maps to a target [CommentStatus] applied to every selected
 * comment (except [DELETE], which deletes permanently). An action that [needsConfirmation] is destructive: it asks
 * before running.
 */
enum class CommentsRsBatchAction(val targetStatus: CommentStatus, val needsConfirmation: Boolean = false) {
    APPROVE(CommentStatus.APPROVED),
    UNAPPROVE(CommentStatus.UNAPPROVED),
    SPAM(CommentStatus.SPAM),
    NOT_SPAM(CommentStatus.APPROVED),
    TRASH(CommentStatus.TRASH, needsConfirmation = true),
    UNTRASH(CommentStatus.APPROVED),
    DELETE(CommentStatus.DELETED, needsConfirmation = true),
}

/** The batch actions offered for a tab's selection, mirroring the legacy action mode. */
internal fun CommentsRsListTab.batchActions(): List<CommentsRsBatchAction> = when (this) {
    CommentsRsListTab.ALL -> listOf(
        CommentsRsBatchAction.APPROVE, CommentsRsBatchAction.UNAPPROVE, CommentsRsBatchAction.SPAM, CommentsRsBatchAction.TRASH,
    )
    CommentsRsListTab.PENDING -> listOf(CommentsRsBatchAction.APPROVE, CommentsRsBatchAction.SPAM, CommentsRsBatchAction.TRASH)
    CommentsRsListTab.APPROVED -> listOf(CommentsRsBatchAction.UNAPPROVE, CommentsRsBatchAction.SPAM, CommentsRsBatchAction.TRASH)
    CommentsRsListTab.SPAM -> listOf(CommentsRsBatchAction.NOT_SPAM, CommentsRsBatchAction.TRASH)
    CommentsRsListTab.TRASHED -> listOf(CommentsRsBatchAction.UNTRASH, CommentsRsBatchAction.DELETE)
}

/**
 * Whether [this] action can act on a selection whose comments have [selectedStatuses]. Approve and unapprove are
 * disabled when they would be a no-op; every other action is always enabled.
 */
internal fun CommentsRsBatchAction.isEnabledFor(selectedStatuses: Set<CommentStatus>): Boolean = when (this) {
    CommentsRsBatchAction.APPROVE -> CommentStatus.UNAPPROVED in selectedStatuses
    CommentsRsBatchAction.UNAPPROVE -> CommentStatus.APPROVED in selectedStatuses
    else -> true
}

sealed interface CommentsRsListEvent {
    data class OpenCommentDetail(val site: SiteModel, val remoteCommentId: Long) : CommentsRsListEvent
}

/**
 * Hands the list's comments and paging cursor to the comment detail, so that it can swipe between them and keep
 * loading more (the cursor can't cross an Intent).
 */
class CommentBrowsingSession {
    var site: SiteModel? = null
        private set
    var commentIds: List<Long> = emptyList()
        private set
    var nextPageParams: CommentListParams? = null
        private set

    fun start(site: SiteModel, commentIds: List<Long>, nextPageParams: CommentListParams?) {
        this.site = site
        this.commentIds = commentIds
        this.nextPageParams = nextPageParams
    }

    companion object {
        /** How many consecutive pages may be fetched without the user scrolling, when pages add no rows. */
        const val MAX_AUTO_ADVANCE_PAGES = 3
    }
}
