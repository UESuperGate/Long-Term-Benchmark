/*
 * Focused port of ui/postsrs/{PostRsListTab,PostRsListEvent,PostRsListUiState}.kt (WordPress Android 27.7).
 */
package org.wordpress.android.ui.postsrs

import org.wordpress.android.sdk.PostModel
import org.wordpress.android.sdk.RsPostStatus
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.WpApiParamOrder
import org.wordpress.android.ui.rs.contentlist.ContentDisplayState
import org.wordpress.android.ui.rs.contentlist.ContentItemUiModel
import org.wordpress.android.ui.rs.contentlist.ContentListDensity
import org.wordpress.android.ui.rs.contentlist.ContentListQuickActionType
import org.wordpress.android.ui.rs.contentlist.ContentListRowUiState
import org.wordpress.android.ui.rs.contentlist.RsMenuAction

enum class PostRsListTab(
    val labelKey: String,
    val emptyMessageKey: String,
    val statuses: List<RsPostStatus>,
    val order: WpApiParamOrder,
) {
    PUBLISHED(
        labelKey = "post_list_tab_published_posts",
        emptyMessageKey = "posts_published_empty",
        statuses = listOf(RsPostStatus.Publish, RsPostStatus.Private),
        order = WpApiParamOrder.DESC,
    ),
    DRAFTS(
        labelKey = "post_list_tab_drafts",
        emptyMessageKey = "posts_draft_empty",
        statuses = listOf(RsPostStatus.Draft, RsPostStatus.Pending),
        order = WpApiParamOrder.DESC,
    ),
    SCHEDULED(
        labelKey = "post_list_tab_scheduled_posts",
        emptyMessageKey = "posts_scheduled_empty",
        statuses = listOf(RsPostStatus.Future),
        order = WpApiParamOrder.ASC,
    ),
    TRASHED(
        labelKey = "post_list_tab_trashed_posts",
        emptyMessageKey = "posts_trashed_empty",
        statuses = listOf(RsPostStatus.Trash),
        order = WpApiParamOrder.DESC,
    ),
}

sealed interface PostRsListEvent {
    data class EditPost(val site: SiteModel, val post: PostModel) : PostRsListEvent
    data class CreatePost(val site: SiteModel) : PostRsListEvent
    data class ViewPost(val url: String) : PostRsListEvent
    data class ReadPost(val blogId: Long, val postId: Long) : PostRsListEvent
    data class SharePost(val url: String, val title: String) : PostRsListEvent
    data class PromoteWithBlaze(val site: SiteModel, val post: PostModel) : PostRsListEvent
    data class ViewStats(val site: SiteModel, val postId: Long, val title: String, val url: String) : PostRsListEvent
    data class ViewComments(val blogId: Long, val postId: Long) : PostRsListEvent
    data class ShowToast(val messageKey: String) : PostRsListEvent
    data class OpenPostSettings(val postId: Long) : PostRsListEvent
    data object Finish : PostRsListEvent
}

typealias PostRsUiModel = ContentItemUiModel<PostRsMenuAction>

sealed interface PostRsConfirmation {
    val type: String
    val postId: Long

    data class Trash(override val postId: Long) : PostRsConfirmation {
        override val type = "TRASH"
    }

    data class Delete(override val postId: Long) : PostRsConfirmation {
        override val type = "DELETE"
    }

    data class MoveToDraft(override val postId: Long) : PostRsConfirmation {
        override val type = "MOVE_TO_DRAFT"
    }
}

enum class PostRsMenuAction(
    override val isDestructive: Boolean = false,
    override val quickActionType: ContentListQuickActionType? = null,
) : RsMenuAction {
    SETTINGS,
    VIEW(quickActionType = ContentListQuickActionType.VIEW),
    READ,
    PUBLISH,
    MOVE_TO_DRAFT,
    DUPLICATE,
    SHARE,
    BLAZE,
    STATS(quickActionType = ContentListQuickActionType.STATS),
    COMMENTS,
    TRASH(isDestructive = true),
    DELETE_PERMANENTLY(isDestructive = true),
}

fun PostRsUiModel.toContentListRowUiState() = ContentListRowUiState(
    id = remoteId,
    title = title,
    excerpt = excerpt,
    dateLabel = date,
    authorName = authorDisplayName,
    thumbnailImageUrl = featuredImage?.thumbnail,
    heroImageUrl = featuredImage?.hero,
    isImagePending = featuredImageId != 0L && featuredImage == null && !isFeaturedImageUnresolvable,
    viewCount = viewCount,
    commentCount = commentCount,
    areMetricsPending = areMetricsPending,
    badges = badges,
    isSyncing = displayState == ContentDisplayState.FETCHING_WITH_DATA,
    hasSyncFailed = displayState == ContentDisplayState.FAILED_WITH_DATA,
)

fun PostRsUiModel.isHeroFor(showDateGroups: Boolean, density: ContentListDensity): Boolean =
    !density.isCondensed &&
        showDateGroups &&
        featuredImageId != 0L &&
        !isFeaturedImageUnresolvable

fun RsPostStatus?.toLabelKey(): String? = when (this) {
    is RsPostStatus.Publish -> "post_status_post_published"
    is RsPostStatus.Draft -> "post_status_draft"
    is RsPostStatus.Pending -> "post_status_pending_review"
    is RsPostStatus.Private -> "post_status_post_private"
    is RsPostStatus.Future -> "post_status_post_scheduled"
    is RsPostStatus.Trash -> "post_status_post_trashed"
    else -> null
}
