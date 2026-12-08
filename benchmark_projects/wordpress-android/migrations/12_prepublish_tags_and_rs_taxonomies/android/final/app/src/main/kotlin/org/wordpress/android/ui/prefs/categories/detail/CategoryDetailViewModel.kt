package org.wordpress.android.ui.prefs.categories.detail

import org.wordpress.android.sdk.Dispatcher
import org.wordpress.android.sdk.NetworkUtilsWrapper
import org.wordpress.android.sdk.OnTaxonomyChanged
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.TaxonomyAction
import org.wordpress.android.sdk.TaxonomySubscriber
import org.wordpress.android.sdk.TermModel
import org.wordpress.android.ui.posts.DeleteCategoryUseCase
import org.wordpress.android.ui.posts.GetCategoriesUseCase

enum class DeleteStatus {
    IDLE,
    IN_PROGRESS,
    SUCCESS,
    FAILURE,
}

class CategoryDetailViewModel(
    private val networkUtilsWrapper: NetworkUtilsWrapper,
    private val getCategoriesUseCase: GetCategoriesUseCase,
    private val deleteCategoryUseCase: DeleteCategoryUseCase,
    private val dispatcher: Dispatcher,
    private val siteModel: SiteModel,
) : TaxonomySubscriber {
    var existingCategory: TermModel? = null
        private set
    var deleteStatus: DeleteStatus = DeleteStatus.IDLE
        private set
    var deleteMessage: String? = null
        private set

    init {
        dispatcher.register(this)
    }

    fun onCleared() {
        dispatcher.unregister(this)
    }

    fun start(categoryRemoteId: Long) {
        existingCategory = getCategoriesUseCase.getSiteCategories(siteModel)
            .find { it.remoteTermId == categoryRemoteId }
    }

    override fun onTaxonomyChanged(event: OnTaxonomyChanged) {
        if (event.causeOfChange == TaxonomyAction.REMOVE_TERM) {
            if (event.isError) {
                deleteStatus = DeleteStatus.FAILURE
                deleteMessage = "deleting_cat_failed"
            } else {
                deleteStatus = DeleteStatus.SUCCESS
                deleteMessage = "deleting_cat_success"
            }
        }
    }

    fun deleteCategory() {
        val cat = existingCategory ?: return
        if (!networkUtilsWrapper.isNetworkAvailable()) {
            deleteStatus = DeleteStatus.FAILURE
            deleteMessage = "no_network_message"
            return
        }
        deleteStatus = DeleteStatus.IN_PROGRESS
        deleteMessage = null
        deleteCategoryUseCase.deleteCategory(cat, siteModel)
    }
}
