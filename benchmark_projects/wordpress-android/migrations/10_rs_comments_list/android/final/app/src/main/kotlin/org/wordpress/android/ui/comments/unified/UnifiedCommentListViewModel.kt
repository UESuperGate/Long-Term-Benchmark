/*
 * Focused port of ui/comments/unified/{CommentFilter,UnifiedCommentListViewModel}.kt and
 * ui/prefs/experimentalfeatures/ExperimentalFeatures.kt (WordPress Android 27.0): the legacy comments list,
 * backed by FluxC, with its filter tabs, paging and batch moderation.
 */
package org.wordpress.android.ui.comments.unified

import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.CommentEntity
import org.wordpress.android.sdk.CommentStatus
import org.wordpress.android.sdk.CommentsStore
import org.wordpress.android.sdk.FluxCResult
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.SnackbarMessage

/** Experimental features the user can turn on from the app settings. */
class ExperimentalFeatures(private val enabledKeys: Set<String>) {
    enum class Feature(val prefKey: String) {
        EXPERIMENTAL_BLOCK_EDITOR("experimental_block_editor"),
        NEW_STATS("new_stats"),
        RS_UNIFIED_COMMENTS("rs_unified_comments"),
    }

    fun isEnabled(feature: Feature): Boolean = feature.prefKey in enabledKeys
}

enum class CommentFilter(val statuses: List<CommentStatus>) {
    ALL(listOf(CommentStatus.APPROVED, CommentStatus.UNAPPROVED)),
    PENDING(listOf(CommentStatus.UNAPPROVED)),
    APPROVED(listOf(CommentStatus.APPROVED)),
    SPAM(listOf(CommentStatus.SPAM)),
    TRASHED(listOf(CommentStatus.TRASH)),
}

sealed interface BatchModerationStatus {
    data object Idle : BatchModerationStatus
    data class AskingToModerate(val commentStatus: CommentStatus) : BatchModerationStatus
}

data class CommentListUiState(
    val comments: List<CommentEntity> = emptyList(),
    val isLoading: Boolean = false,
    val hasMore: Boolean = false,
    val error: String? = null,
    val selectedIds: Set<Long> = emptySet(),
    val batchModerationStatus: BatchModerationStatus = BatchModerationStatus.Idle,
)

class UnifiedCommentListViewModel(
    private val site: SiteModel,
    private val commentsStore: CommentsStore,
    private val onSnackbar: (SnackbarMessage) -> Unit,
    private val onOpenCommentDetail: (Long) -> Unit,
) {
    private lateinit var commentFilter: CommentFilter
    private var pagingRequest: Cancellable? = null

    var uiState = CommentListUiState()
        private set

    fun start(commentListFilter: CommentFilter) {
        commentFilter = commentListFilter
        requestsFirstPage()
    }

    private fun requestsFirstPage() {
        uiState = uiState.copy(isLoading = true)
        requestPage(offset = 0)
    }

    fun requestNextPage() {
        if (uiState.isLoading || !uiState.hasMore) return
        uiState = uiState.copy(isLoading = true)
        requestPage(offset = uiState.comments.size)
    }

    private fun requestPage(offset: Int) {
        pagingRequest?.cancel()
        pagingRequest = commentsStore.fetchComments(site, commentFilter.statuses, offset, PAGE_SIZE) { result ->
            uiState = when (result) {
                is FluxCResult.Success -> uiState.copy(
                    comments = if (offset == 0) result.data.comments else uiState.comments + result.data.comments,
                    isLoading = false,
                    hasMore = result.data.hasMore,
                    error = null,
                )
                is FluxCResult.Failure -> uiState.copy(isLoading = false, error = result.message ?: "error_generic")
            }
        }
    }

    fun reload() = requestsFirstPage()

    fun onItemClick(comment: CommentEntity) {
        if (uiState.selectedIds.isNotEmpty()) toggleItem(comment.remoteCommentId) else onOpenCommentDetail(comment.remoteCommentId)
    }

    fun onItemLongClick(comment: CommentEntity) = toggleItem(comment.remoteCommentId)

    private fun toggleItem(remoteCommentId: Long) {
        val ids = uiState.selectedIds
        uiState = uiState.copy(selectedIds = if (remoteCommentId in ids) ids - remoteCommentId else ids + remoteCommentId)
    }

    fun clearActionModeSelection() {
        uiState = uiState.copy(selectedIds = emptySet())
    }

    fun performBatchModeration(newStatus: CommentStatus) {
        uiState = if (newStatus == CommentStatus.DELETED || newStatus == CommentStatus.TRASH) {
            uiState.copy(batchModerationStatus = BatchModerationStatus.AskingToModerate(newStatus))
        } else {
            moderateSelectedComments(newStatus)
            uiState
        }
    }

    fun onBatchModerationConfirmed() {
        val status = (uiState.batchModerationStatus as? BatchModerationStatus.AskingToModerate)?.commentStatus ?: return
        uiState = uiState.copy(batchModerationStatus = BatchModerationStatus.Idle)
        moderateSelectedComments(status)
    }

    fun onBatchModerationConfirmationCanceled() {
        uiState = uiState.copy(batchModerationStatus = BatchModerationStatus.Idle)
    }

    private fun moderateSelectedComments(newStatus: CommentStatus) {
        val ids = uiState.selectedIds.toList()
        clearActionModeSelection()
        var remaining = ids.size
        var failed = false
        ids.forEach { id ->
            commentsStore.moderateComment(site, id, newStatus) { result ->
                if (result is FluxCResult.Failure) failed = true
                remaining--
                if (remaining == 0) {
                    if (failed) onSnackbar(SnackbarMessage("comment_batch_moderation_error"))
                    reload()
                }
            }
        }
    }

    companion object {
        const val PAGE_SIZE = 30
    }
}
