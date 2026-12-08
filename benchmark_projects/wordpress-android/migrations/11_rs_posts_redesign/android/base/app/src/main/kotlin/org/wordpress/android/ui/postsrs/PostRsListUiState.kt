/*
 * Focused port of ui/postsrs/PostRsListUiState.kt (WordPress Android 27.0).
 */
package org.wordpress.android.ui.postsrs

import org.wordpress.android.sdk.AnyPostWithEditContext
import org.wordpress.android.sdk.PostCommentStatus
import org.wordpress.android.sdk.PostItemState
import org.wordpress.android.sdk.RsPostStatus

sealed interface PendingConfirmation {
    val type: String
    val postId: Long

    data class Trash(override val postId: Long) : PendingConfirmation {
        override val type = "TRASH"
    }

    data class Delete(override val postId: Long) : PendingConfirmation {
        override val type = "DELETE"
    }

    data class MoveToDraft(override val postId: Long) : PendingConfirmation {
        override val type = "MOVE_TO_DRAFT"
    }
}

data class PostTabUiState(
    val posts: List<PostRsUiModel> = emptyList(),
    val isLoading: Boolean = false,
    val isRefreshing: Boolean = false,
    val isLoadingMore: Boolean = false,
    val canLoadMore: Boolean = false,
    val error: String? = null,
    val isAuthError: Boolean = false,
)

enum class PostDisplayState {
    NORMAL,
    FETCHING_WITH_DATA,
    FAILED_WITH_DATA,
    PLACEHOLDER,
    ERROR,
}

data class PostRsUiModel(
    val remotePostId: Long,
    val title: String,
    val excerpt: String,
    val date: String,
    val lastModified: String = "",
    val link: String = "",
    val hasPassword: Boolean = false,
    val commentsOpen: Boolean = false,
    val status: RsPostStatus? = null,
    val statusLabelKey: String? = null,
    val authorId: Long = 0L,
    val authorDisplayName: String? = null,
    val featuredImageId: Long = 0L,
    val featuredImageUrl: String? = null,
    val actions: List<PostRsMenuAction> = emptyList(),
    val badges: List<String> = emptyList(),
    val displayState: PostDisplayState = PostDisplayState.NORMAL,
)

enum class PostRsMenuAction(val isDestructive: Boolean = false) {
    SETTINGS,
    VIEW,
    READ,
    PUBLISH,
    MOVE_TO_DRAFT,
    DUPLICATE,
    SHARE,
    BLAZE,
    STATS,
    COMMENTS,
    TRASH(isDestructive = true),
    DELETE_PERMANENTLY(isDestructive = true),
}

fun PostItemState.toUiModel(
    postId: Long,
    nowMs: Long,
    showStatus: Boolean = false,
): PostRsUiModel = when (this) {
    is PostItemState.Fresh -> data.toUiModel(nowMs, showStatus)
    is PostItemState.Stale -> data.toUiModel(nowMs, showStatus)
    is PostItemState.FetchingWithData -> data.toUiModel(nowMs, showStatus, PostDisplayState.FETCHING_WITH_DATA)
    is PostItemState.FailedWithData -> data.toUiModel(nowMs, showStatus, PostDisplayState.FAILED_WITH_DATA)
    is PostItemState.Missing,
    is PostItemState.Fetching -> PostRsUiModel(
        remotePostId = postId,
        title = "",
        excerpt = "",
        date = "",
        displayState = PostDisplayState.PLACEHOLDER,
    )
    is PostItemState.Failed -> PostRsUiModel(
        remotePostId = postId,
        title = "",
        excerpt = "",
        date = "",
        displayState = PostDisplayState.ERROR,
    )
}

private val HTML_TAG_REGEX = Regex("<[^>]*>")

private fun AnyPostWithEditContext.toUiModel(
    nowMs: Long,
    showStatus: Boolean,
    displayState: PostDisplayState = PostDisplayState.NORMAL,
): PostRsUiModel = PostRsUiModel(
    remotePostId = id,
    title = titleRaw?.takeIf { it.isNotBlank() } ?: titleRendered ?: "",
    excerpt = (excerptRaw?.takeIf { it.isNotBlank() } ?: excerptRendered ?: "")
        .replace(HTML_TAG_REGEX, "")
        .trim(),
    date = PostRsDateFormatter.format(dateGmtMs, status, nowMs),
    lastModified = modifiedGmt,
    link = link,
    authorId = author ?: 0L,
    featuredImageId = featuredMedia ?: 0L,
    hasPassword = !password.isNullOrEmpty(),
    commentsOpen = commentStatus == PostCommentStatus.OPEN,
    status = status,
    statusLabelKey = if (showStatus) status.toLabelKey() else null,
    badges = buildList {
        if (status is RsPostStatus.Private) add("post_status_post_private")
        if (status is RsPostStatus.Pending) add("post_status_pending_review")
        if (sticky == true) add("post_status_sticky")
    },
    displayState = displayState,
)

fun RsPostStatus?.toLabelKey(): String? = when (this) {
    is RsPostStatus.Publish -> "post_status_post_published"
    is RsPostStatus.Draft -> "post_status_draft"
    is RsPostStatus.Pending -> "post_status_pending_review"
    is RsPostStatus.Private -> "post_status_post_private"
    is RsPostStatus.Future -> "post_status_post_scheduled"
    is RsPostStatus.Trash -> "post_status_post_trashed"
    else -> null
}
