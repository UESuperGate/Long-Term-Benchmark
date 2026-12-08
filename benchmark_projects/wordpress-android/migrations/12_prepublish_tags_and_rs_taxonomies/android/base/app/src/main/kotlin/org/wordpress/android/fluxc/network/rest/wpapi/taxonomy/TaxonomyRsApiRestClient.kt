package org.wordpress.android.fluxc.network.rest.wpapi.taxonomy

import org.wordpress.android.sdk.AnyTerm
import org.wordpress.android.sdk.Dispatcher
import org.wordpress.android.sdk.FetchTermsResponsePayload
import org.wordpress.android.sdk.RemoteTermPayload
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.TaxonomyError
import org.wordpress.android.sdk.TaxonomyErrorType
import org.wordpress.android.sdk.TermContext
import org.wordpress.android.sdk.TermEndpointType
import org.wordpress.android.sdk.TermListParams
import org.wordpress.android.sdk.TermModel
import org.wordpress.android.sdk.TermsModel
import org.wordpress.android.sdk.WpApiClientProvider
import org.wordpress.android.sdk.WpRequestResult

class TaxonomyRsApiRestClient(
    private val dispatcher: Dispatcher,
    private val wpApiClientProvider: WpApiClientProvider,
) {
    fun deleteTerm(site: SiteModel, term: TermModel) {
        val endpointType = when (term.taxonomy) {
            DEFAULT_TAXONOMY_CATEGORY -> TermEndpointType.CATEGORIES
            DEFAULT_TAXONOMY_TAG -> TermEndpointType.TAGS
            else -> return
        }
        val client = wpApiClientProvider.getWpApiClient(site)
        val taxonomyName = endpointType.toTaxonomyName()
        // 27.1 bug: uses local row id (term.id) instead of remoteTermId
        client.delete(site, endpointType, term.id.toLong()) { termResponse ->
            when (termResponse) {
                is WpRequestResult.Success -> {
                    if (termResponse.response.deleted) {
                        val termModel = TermModel(
                            id = term.id,
                            localSiteId = site.id,
                            remoteTermId = term.id.toLong(),
                            taxonomy = taxonomyName,
                            name = term.name,
                            slug = term.slug,
                            description = term.description,
                            parentRemoteId = term.parentRemoteId,
                            isHierarchical = term.isHierarchical,
                            postCount = term.postCount,
                        )
                        dispatcher.dispatchDeletedTerm(RemoteTermPayload(termModel, site))
                    } else {
                        val payload = RemoteTermPayload(term, site)
                        payload.error = TaxonomyError(TaxonomyErrorType.GENERIC_ERROR, "")
                        dispatcher.dispatchDeletedTerm(payload)
                    }
                }
                else -> {
                    val payload = RemoteTermPayload(term, site)
                    payload.error = TaxonomyError(TaxonomyErrorType.GENERIC_ERROR, "")
                    dispatcher.dispatchDeletedTerm(payload)
                }
            }
        }
    }

    fun createTerm(site: SiteModel, term: TermModel) {
        val endpointType = when (term.taxonomy) {
            DEFAULT_TAXONOMY_CATEGORY -> TermEndpointType.CATEGORIES
            DEFAULT_TAXONOMY_TAG -> TermEndpointType.TAGS
            else -> return
        }
        val client = wpApiClientProvider.getWpApiClient(site)
        val taxonomyName = endpointType.toTaxonomyName()
        client.create(
            site,
            endpointType,
            term.name,
            if (term.parentRemoteId > 0L) term.parentRemoteId else null,
        ) { result ->
            when (result) {
                is WpRequestResult.Success -> {
                    val created = result.response
                    val payload = RemoteTermPayload(created.toTermModel(site, taxonomyName), site)
                    dispatcher.dispatchPushedTerm(payload)
                }
                else -> {
                    val payload = RemoteTermPayload(term, site)
                    payload.error = TaxonomyError(TaxonomyErrorType.GENERIC_ERROR, "")
                    dispatcher.dispatchPushedTerm(payload)
                }
            }
        }
    }

    fun fetchTerms(site: SiteModel, taxonomyName: String) {
        val endpointType = when (taxonomyName) {
            DEFAULT_TAXONOMY_CATEGORY -> TermEndpointType.CATEGORIES
            DEFAULT_TAXONOMY_TAG -> TermEndpointType.TAGS
            else -> return
        }
        val client = wpApiClientProvider.getWpApiClient(site)
        val allTerms = mutableListOf<AnyTerm>()
        var hadError = false

        fun fetchPage(params: TermListParams) {
            // 27.1 bug: requests edit context instead of view context
            client.listWithEditContext(site, endpointType, params) { termsResponse ->
                when (termsResponse) {
                    is WpRequestResult.Success -> {
                        allTerms.addAll(termsResponse.response.data)
                        val next = termsResponse.response.nextPageParams
                        if (next != null) {
                            fetchPage(next)
                        } else {
                            finishFetch(site, taxonomyName, allTerms, hadError)
                        }
                    }
                    else -> {
                        hadError = true
                        finishFetch(site, taxonomyName, allTerms, hadError)
                    }
                }
            }
        }

        fetchPage(TermListParams(perPage = TERMS_PER_PAGE, page = 1, context = TermContext.EDIT))
    }

    private fun finishFetch(
        site: SiteModel,
        taxonomyName: String,
        allTerms: List<AnyTerm>,
        hadError: Boolean,
    ) {
        if (hadError && allTerms.isEmpty()) {
            dispatcher.dispatchFetchedTerms(
                FetchTermsResponsePayload(
                    terms = null,
                    site = site,
                    taxonomy = taxonomyName,
                    complete = false,
                    error = TaxonomyError(TaxonomyErrorType.GENERIC_ERROR, ""),
                )
            )
            return
        }
        dispatcher.dispatchFetchedTerms(
            FetchTermsResponsePayload(
                terms = TermsModel(allTerms.map { it.toTermModel(site, taxonomyName) }),
                site = site,
                taxonomy = taxonomyName,
                complete = !hadError,
            )
        )
    }

    // 27.1 bug: reuses remote term id as local row id
    private fun AnyTerm.toTermModel(site: SiteModel, taxonomyName: String) = TermModel(
        id = id.toInt(),
        localSiteId = site.id,
        remoteTermId = id,
        taxonomy = taxonomyName,
        name = name,
        slug = slug,
        description = description,
        parentRemoteId = parent ?: 0L,
        isHierarchical = parent != null,
        postCount = count.toInt(),
    )

    private fun TermEndpointType.toTaxonomyName(): String = when (this) {
        TermEndpointType.CATEGORIES -> DEFAULT_TAXONOMY_CATEGORY
        TermEndpointType.TAGS -> DEFAULT_TAXONOMY_TAG
    }

    companion object {
        const val DEFAULT_TAXONOMY_CATEGORY = "category"
        const val DEFAULT_TAXONOMY_TAG = "post_tag"
        private const val TERMS_PER_PAGE = 100
    }
}
