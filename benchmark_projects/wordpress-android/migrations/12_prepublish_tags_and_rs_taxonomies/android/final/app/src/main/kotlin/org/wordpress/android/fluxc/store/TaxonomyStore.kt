package org.wordpress.android.fluxc.store

import org.wordpress.android.fluxc.network.rest.wpapi.taxonomy.TaxonomyRsApiRestClient
import org.wordpress.android.sdk.Dispatcher
import org.wordpress.android.sdk.FetchTermsResponsePayload
import org.wordpress.android.sdk.OnTaxonomyChanged
import org.wordpress.android.sdk.OnTermUploaded
import org.wordpress.android.sdk.PostModel
import org.wordpress.android.sdk.RemoteTermPayload
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.TaxonomyAction
import org.wordpress.android.sdk.TaxonomyActionHandler
import org.wordpress.android.sdk.TaxonomyError
import org.wordpress.android.sdk.TaxonomySqlUtils
import org.wordpress.android.sdk.TermModel

class TaxonomyStore(
    private val dispatcher: Dispatcher,
    private val taxonomyRsApiRestClient: TaxonomyRsApiRestClient,
    private val sqlUtils: TaxonomySqlUtils,
) : TaxonomyActionHandler {

    var lastFetchError: TaxonomyError? = null
        private set
    var lastDeleteError: TaxonomyError? = null
        private set

    init {
        dispatcher.registerHandler(this)
    }

    fun getCategoriesForSite(site: SiteModel): List<TermModel> =
        sqlUtils.getTermsForSite(site, DEFAULT_TAXONOMY_CATEGORY)

    fun getTagsForSite(site: SiteModel): List<TermModel> =
        sqlUtils.getTermsForSite(site, DEFAULT_TAXONOMY_TAG)

    fun getCategoriesForPost(post: PostModel, site: SiteModel): List<TermModel> =
        getCategoriesForSite(site).filter { it.remoteTermId in post.categoryIdList }

    fun getAllTerms(): List<TermModel> = sqlUtils.getAllTerms()

    fun fetchCategories(site: SiteModel) {
        dispatcher.dispatchFetchCategories(site)
    }

    fun fetchTags(site: SiteModel) {
        dispatcher.dispatchFetchTags(site)
    }

    fun pushTerm(site: SiteModel, term: TermModel) {
        dispatcher.dispatchPushTerm(site, term)
    }

    fun deleteTerm(site: SiteModel, term: TermModel) {
        dispatcher.dispatchDeleteTerm(site, term)
    }

    override fun onFetchTerms(site: SiteModel, taxonomyName: String) {
        taxonomyRsApiRestClient.fetchTerms(site, taxonomyName)
    }

    override fun onFetchedTerms(payload: FetchTermsResponsePayload) {
        val cause = if (payload.taxonomy == DEFAULT_TAXONOMY_CATEGORY) {
            TaxonomyAction.FETCH_CATEGORIES
        } else {
            TaxonomyAction.FETCH_TAGS
        }
        if (payload.isError) {
            lastFetchError = payload.error
            dispatcher.emitTaxonomyChanged(OnTaxonomyChanged(0, cause, payload.taxonomy, payload.error))
            return
        }
        lastFetchError = null
        val targetSite = payload.site
        if (targetSite != null && payload.complete) {
            sqlUtils.clearTaxonomyForSite(targetSite, payload.taxonomy)
        }
        var rowsAffected = 0
        payload.terms?.terms?.forEach { term ->
            rowsAffected += sqlUtils.insertOrUpdateTerm(term)
        }
        dispatcher.emitTaxonomyChanged(OnTaxonomyChanged(rowsAffected, cause, payload.taxonomy))
    }

    override fun onPushTerm(site: SiteModel, term: TermModel) {
        taxonomyRsApiRestClient.createTerm(site, term)
    }

    override fun onPushedTerm(payload: RemoteTermPayload) {
        if (payload.isError) {
            lastFetchError = payload.error
            dispatcher.emitTermUploaded(OnTermUploaded(payload.term, payload.error))
            return
        }
        lastFetchError = null
        val rows = sqlUtils.insertOrUpdateTerm(payload.term)
        dispatcher.emitTaxonomyChanged(OnTaxonomyChanged(rows, TaxonomyAction.UPDATE_TERM, payload.term.taxonomy))
        dispatcher.emitTermUploaded(OnTermUploaded(payload.term))
    }

    override fun onDeleteTerm(site: SiteModel, term: TermModel) {
        taxonomyRsApiRestClient.deleteTerm(site, term)
    }

    override fun onDeletedTerm(payload: RemoteTermPayload) {
        if (payload.isError) {
            lastDeleteError = payload.error
            // Reported as REMOVE_TERM, the same cause a successful deletion emits
            dispatcher.emitTaxonomyChanged(
                OnTaxonomyChanged(0, TaxonomyAction.REMOVE_TERM, payload.term.taxonomy, payload.error)
            )
            return
        }
        lastDeleteError = null
        val rows = sqlUtils.removeTerm(payload.term)
        dispatcher.emitTaxonomyChanged(
            OnTaxonomyChanged(rows, TaxonomyAction.REMOVE_TERM, payload.term.taxonomy)
        )
    }

    companion object {
        const val DEFAULT_TAXONOMY_CATEGORY = "category"
        const val DEFAULT_TAXONOMY_TAG = "post_tag"
    }
}
