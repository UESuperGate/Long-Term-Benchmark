package org.wordpress.android.ui.prefs.categories.list

import org.wordpress.android.sdk.Dispatcher
import org.wordpress.android.sdk.NetworkUtilsWrapper
import org.wordpress.android.sdk.OnTaxonomyChanged
import org.wordpress.android.sdk.OnTermUploaded
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.TaxonomyAction
import org.wordpress.android.sdk.TaxonomySubscriber
import org.wordpress.android.sdk.TermModel
import org.wordpress.android.ui.posts.GetCategoriesUseCase

enum class CategoriesListStatus {
    IDLE,
    LOADING,
    CONTENT,
    NO_CONNECTION,
    ERROR,
}

class CategoriesListViewModel(
    private val getCategoriesUseCase: GetCategoriesUseCase,
    private val networkUtilsWrapper: NetworkUtilsWrapper,
    private val dispatcher: Dispatcher,
) : TaxonomySubscriber {
    private var isStarted = false
    lateinit var siteModel: SiteModel

    var status: CategoriesListStatus = CategoriesListStatus.IDLE
        private set
    var categories: List<TermModel> = emptyList()
        private set

    init {
        dispatcher.register(this)
    }

    fun onCleared() {
        dispatcher.unregister(this)
    }

    fun start(siteModel: SiteModel) {
        if (isStarted) return
        isStarted = true
        this.siteModel = siteModel
        getCategoriesFromDb()
        fetchCategoriesFromNetwork(isInvokedFromInit = true)
    }

    private fun getCategoriesFromDb() {
        status = CategoriesListStatus.LOADING
        val siteCategories = getCategoriesUseCase.getSiteCategories(siteModel)
        if (siteCategories.isNotEmpty()) {
            categories = siteCategories
            status = CategoriesListStatus.CONTENT
        }
    }

    private fun fetchCategoriesFromNetwork(isInvokedFromInit: Boolean = false) {
        if (!isInvokedFromInit) {
            status = CategoriesListStatus.LOADING
        }
        if (networkUtilsWrapper.isNetworkAvailable()) {
            getCategoriesUseCase.fetchSiteCategories(siteModel)
        } else if (status == CategoriesListStatus.LOADING) {
            status = CategoriesListStatus.NO_CONNECTION
        }
    }

    override fun onTaxonomyChanged(event: OnTaxonomyChanged) {
        if (event.causeOfChange == TaxonomyAction.FETCH_CATEGORIES) {
            processFetchCategoriesCallback(event)
        }
        if (event.causeOfChange == TaxonomyAction.UPDATE_TERM) {
            fetchCategoriesFromNetwork()
        }
        // 27.1 bug: lacks !event.isError check
        if (event.causeOfChange == TaxonomyAction.REMOVE_TERM) {
            fetchCategoriesFromNetwork()
        }
    }

    override fun onTermUploaded(event: OnTermUploaded) {
        if (!event.isError) getCategoriesFromDb()
    }

    private fun processFetchCategoriesCallback(event: OnTaxonomyChanged) {
        if (event.isError) {
            if (status == CategoriesListStatus.LOADING) {
                status = CategoriesListStatus.ERROR
            }
            return
        }
        categories = getCategoriesUseCase.getSiteCategories(siteModel)
        status = CategoriesListStatus.CONTENT
    }
}
