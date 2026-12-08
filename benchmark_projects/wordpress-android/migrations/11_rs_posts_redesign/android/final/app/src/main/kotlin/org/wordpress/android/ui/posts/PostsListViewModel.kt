/*
 * Focused port of the legacy FluxC-backed posts list (PostsListViewModel) for WordPress Android 27.0.
 */
package org.wordpress.android.ui.posts

import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.FluxCPostStatus
import org.wordpress.android.sdk.FluxCResult
import org.wordpress.android.sdk.PostModel
import org.wordpress.android.sdk.PostStore
import org.wordpress.android.sdk.SiteModel

enum class LegacyPostListType(val statuses: List<FluxCPostStatus>) {
    PUBLISHED(listOf(FluxCPostStatus.PUBLISHED, FluxCPostStatus.PRIVATE)),
    DRAFTS(listOf(FluxCPostStatus.DRAFT, FluxCPostStatus.PENDING)),
    SCHEDULED(listOf(FluxCPostStatus.SCHEDULED)),
    TRASHED(listOf(FluxCPostStatus.TRASHED)),
}

data class LegacyPostsUiState(
    val posts: List<PostModel> = emptyList(),
    val isLoading: Boolean = false,
    val hasMore: Boolean = false,
    val error: String? = null,
)

class PostsListViewModel(
    private val site: SiteModel,
    private val postStore: PostStore,
) {
    var currentTab: LegacyPostListType = LegacyPostListType.PUBLISHED
        private set
    var uiState = LegacyPostsUiState()
        private set
    private var pagingRequest: Cancellable? = null

    fun start(tab: LegacyPostListType) {
        currentTab = tab
        uiState = uiState.copy(isLoading = true, error = null)
        requestPage(offset = 0)
    }

    fun requestNextPage() {
        if (uiState.isLoading || !uiState.hasMore) return
        uiState = uiState.copy(isLoading = true)
        requestPage(offset = uiState.posts.size)
    }

    fun reload() {
        uiState = uiState.copy(isLoading = true, error = null)
        requestPage(offset = 0)
    }

    private fun requestPage(offset: Int) {
        pagingRequest?.cancel()
        pagingRequest = postStore.fetchPosts(site, currentTab.statuses, offset, PAGE_SIZE) { result ->
            uiState = when (result) {
                is FluxCResult.Success -> uiState.copy(
                    posts = if (offset == 0) result.data.posts else uiState.posts + result.data.posts,
                    isLoading = false,
                    hasMore = result.data.hasMore,
                    error = null,
                )
                is FluxCResult.Failure -> uiState.copy(isLoading = false, error = result.message ?: "error_generic")
            }
        }
    }

    companion object {
        const val PAGE_SIZE = 20
    }
}
