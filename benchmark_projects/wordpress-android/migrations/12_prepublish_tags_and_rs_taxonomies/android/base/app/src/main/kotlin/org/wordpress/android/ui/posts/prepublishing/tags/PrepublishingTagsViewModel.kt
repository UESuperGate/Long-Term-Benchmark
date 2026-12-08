package org.wordpress.android.ui.posts.prepublishing.tags

import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.MainScheduler
import org.wordpress.android.ui.posts.EditPostRepository
import org.wordpress.android.ui.posts.GetPostTagsUseCase
import org.wordpress.android.ui.posts.UpdatePostTagsUseCase

class PrepublishingTagsViewModel(
    private val getPostTagsUseCase: GetPostTagsUseCase,
    private val updatePostTagsUseCase: UpdatePostTagsUseCase,
    private val mainScheduler: MainScheduler,
) {
    private var isStarted = false
    private lateinit var editPostRepository: EditPostRepository
    private var updateTagsJob: Cancellable? = null

    var onNavigateToHome: (() -> Unit)? = null

    fun start(editPostRepository: EditPostRepository) {
        this.editPostRepository = editPostRepository
        if (isStarted) return
        isStarted = true
    }

    fun onTagsSelected(selectedTags: String) {
        updateTagsJob?.cancel()
        updateTagsJob = mainScheduler.postDelayed(THROTTLE_DELAY) {
            updatePostTagsUseCase.updateTags(selectedTags, editPostRepository)
        }
    }

    fun onBackButtonClicked() {
        onNavigateToHome?.invoke()
    }

    fun getPostTags(): String? = getPostTagsUseCase.getTags(editPostRepository)

    fun onCleared() {
        updateTagsJob?.cancel()
    }

    companion object {
        private const val THROTTLE_DELAY = 500L
    }
}
