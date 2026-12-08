/*
 * Focused port of ui/rs/contentlist (WordPress Android 27.7): shared content item model, mapper,
 * density enum, quick actions vs overflow menu split, and date groups.
 */
package org.wordpress.android.ui.rs.contentlist

import org.wordpress.android.sdk.AnyPostWithEditContext
import org.wordpress.android.sdk.PostCommentStatus
import org.wordpress.android.sdk.PostItemState
import org.wordpress.android.sdk.RsPostStatus
import org.wordpress.android.ui.postsrs.toLabelKey
import org.wordpress.android.ui.rs.RsDateFormatter
import org.wordpress.android.ui.rs.data.FeaturedImageUrls

internal const val THUMBNAIL_SIZE_DP = 72
internal const val HERO_IMAGE_HEIGHT_DP = 130

object ContentListDefaults {
    const val SEARCH_DEBOUNCE_MS = 250L
    const val MIN_SEARCH_QUERY_LENGTH = 3
}

enum class ContentDisplayState {
    NORMAL,
    FETCHING_WITH_DATA,
    FAILED_WITH_DATA,
    PLACEHOLDER,
    ERROR,
}

enum class ContentListDensity {
    COMFORTABLE,
    CONDENSED;

    val isCondensed: Boolean get() = this == CONDENSED

    companion object {
        fun of(isCondensed: Boolean): ContentListDensity = if (isCondensed) CONDENSED else COMFORTABLE
    }
}

enum class ContentListQuickActionType {
    EDIT,
    VIEW,
    STATS,
}

interface RsMenuAction {
    val name: String
    val isDestructive: Boolean
    val quickActionType: ContentListQuickActionType?
}

class ContentListQuickAction(
    val type: ContentListQuickActionType,
    val onClick: () -> Unit,
)

class ContentListRowActions<A : RsMenuAction>(
    val quickActions: List<ContentListQuickAction> = emptyList(),
    val menuActions: List<A> = emptyList(),
)

fun <A : RsMenuAction> List<A>.toContentListRowActions(
    onEdit: (() -> Unit)?,
    showQuickActions: Boolean,
    onAction: (A) -> Unit,
): ContentListRowActions<A> {
    if (!showQuickActions) return ContentListRowActions(menuActions = this)
    val editAction = onEdit?.let { ContentListQuickAction(ContentListQuickActionType.EDIT, it) }
    val quickActions = mapNotNull { action ->
        action.quickActionType?.let { type -> ContentListQuickAction(type) { onAction(action) } }
    }.plus(listOfNotNull(editAction)).sortedBy { it.type }
    return ContentListRowActions(
        quickActions = quickActions,
        menuActions = filter { it.quickActionType == null },
    )
}

data class ContentItemUiModel<A : RsMenuAction>(
    val remoteId: Long,
    val title: String,
    val excerpt: String,
    val date: String,
    val dateGmtMillis: Long = 0L,
    val parentId: Long = 0L,
    val viewCount: Long? = null,
    val commentCount: Long? = null,
    val areMetricsPending: Boolean = false,
    val lastModified: String = "",
    val link: String = "",
    val hasPassword: Boolean = false,
    val commentsOpen: Boolean = false,
    val status: RsPostStatus? = null,
    val statusLabelKey: String? = null,
    val authorId: Long = 0L,
    val authorDisplayName: String? = null,
    val featuredImageId: Long = 0L,
    val featuredImage: FeaturedImageUrls? = null,
    val isFeaturedImageUnresolvable: Boolean = false,
    val actions: List<A> = emptyList(),
    val badges: List<String> = emptyList(),
    val displayState: ContentDisplayState = ContentDisplayState.NORMAL,
) {
    val isTrashed: Boolean get() = status is RsPostStatus.Trash
}

data class ContentListRowUiState(
    val id: Long,
    val title: String,
    val excerpt: String,
    val dateLabel: String,
    val authorName: String? = null,
    val thumbnailImageUrl: String? = null,
    val heroImageUrl: String? = null,
    val isImagePending: Boolean = false,
    val viewCount: Long? = null,
    val commentCount: Long? = null,
    val areMetricsPending: Boolean = false,
    val badges: List<String> = emptyList(),
    val isSyncing: Boolean = false,
    val hasSyncFailed: Boolean = false,
)

private val HTML_TAG_REGEX = Regex("<[^>]*>")

fun <A : RsMenuAction> PostItemState.toContentItemUiModel(
    remoteId: Long,
    nowMs: Long,
    nowLabel: String,
    showStatus: Boolean = false,
): ContentItemUiModel<A> = when (this) {
    is PostItemState.Fresh -> data.toContentItemUiModel(showStatus, nowMs, nowLabel)
    is PostItemState.Stale -> data.toContentItemUiModel(showStatus, nowMs, nowLabel)
    is PostItemState.FetchingWithData ->
        data.toContentItemUiModel(showStatus, nowMs, nowLabel, ContentDisplayState.FETCHING_WITH_DATA)
    is PostItemState.FailedWithData ->
        data.toContentItemUiModel(showStatus, nowMs, nowLabel, ContentDisplayState.FAILED_WITH_DATA)
    is PostItemState.Missing,
    is PostItemState.Fetching -> blankItem(remoteId, ContentDisplayState.PLACEHOLDER)
    is PostItemState.Failed -> blankItem(remoteId, ContentDisplayState.ERROR)
}

private fun <A : RsMenuAction> blankItem(remoteId: Long, displayState: ContentDisplayState) =
    ContentItemUiModel<A>(
        remoteId = remoteId,
        title = "",
        excerpt = "",
        date = "",
        displayState = displayState,
    )

private fun <A : RsMenuAction> AnyPostWithEditContext.toContentItemUiModel(
    showStatus: Boolean,
    nowMs: Long,
    nowLabel: String,
    displayState: ContentDisplayState = ContentDisplayState.NORMAL,
): ContentItemUiModel<A> = ContentItemUiModel(
    remoteId = id,
    title = titleRaw?.takeIf { it.isNotBlank() } ?: titleRendered ?: "",
    excerpt = (excerptRaw?.takeIf { it.isNotBlank() } ?: excerptRendered ?: "")
        .replace(HTML_TAG_REGEX, "")
        .trim(),
    date = RsDateFormatter.format(dateGmtMs, nowMs, nowLabel, isScheduled = status is RsPostStatus.Future),
    dateGmtMillis = dateGmtMs,
    parentId = parent ?: 0L,
    lastModified = modifiedGmt,
    link = link,
    hasPassword = !password.isNullOrEmpty(),
    commentsOpen = commentStatus == PostCommentStatus.OPEN,
    status = status,
    statusLabelKey = if (showStatus) status.toLabelKey() else null,
    authorId = author ?: 0L,
    featuredImageId = featuredMedia ?: 0L,
    badges = buildList {
        if (status is RsPostStatus.Private) add("post_status_post_private")
        if (status is RsPostStatus.Pending) add("post_status_pending_review")
        if (sticky == true) add("post_status_sticky")
    },
    displayState = displayState,
)
