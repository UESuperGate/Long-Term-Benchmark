package org.wordpress.android.ui.posts.prepublishing.home

import org.wordpress.android.sdk.AnalyticsTrackerWrapper
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.ui.posts.EditPostRepository
import org.wordpress.android.ui.posts.GetCategoriesUseCase
import org.wordpress.android.ui.posts.GetPostTagsUseCase

class PrepublishingHomeViewModel(
    private val getPostTagsUseCase: GetPostTagsUseCase,
    private val getCategoriesUseCase: GetCategoriesUseCase,
    private val analyticsTracker: AnalyticsTrackerWrapper,
) {
    private lateinit var editPostRepository: EditPostRepository
    private lateinit var site: SiteModel

    var tagsSummary: String? = null
        private set
    var categoriesSummary: String? = null
        private set

    fun start(editPostRepository: EditPostRepository, site: SiteModel) {
        this.editPostRepository = editPostRepository
        this.site = site
        refreshSummary()
    }

    fun refreshSummary() {
        if (!::editPostRepository.isInitialized) return
        tagsSummary = getPostTagsUseCase.getTags(editPostRepository)
        val cats = getCategoriesUseCase.getPostCategoriesString(editPostRepository, site)
        categoriesSummary = cats.ifEmpty { null }
    }

    fun onPublishClicked(onPublish: () -> Unit) {
        analyticsTracker.track("EDITOR_POST_PUBLISH_NOW_TAPPED")
        onPublish()
    }
}
