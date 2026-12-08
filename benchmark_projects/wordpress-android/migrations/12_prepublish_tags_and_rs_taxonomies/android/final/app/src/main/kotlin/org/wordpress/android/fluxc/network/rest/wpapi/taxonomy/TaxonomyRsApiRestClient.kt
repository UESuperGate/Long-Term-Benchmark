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
        client.delete(site, endpointType, term.remoteTermId) { termResponse ->
            when (termResponse) {
                is WpRequestResult.Success -> {
                    if (termResponse.response.deleted) {
                        val termModel = TermModel(
                            id = term.id,
                            localSiteId = site.id,
                            remoteTermId = term.remoteTermId,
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
                        notifyFailedDeleting(site, term, TaxonomyError(TaxonomyErrorType.GENERIC_ERROR, ""))
                    }
                }
                else -> {
                    notifyFailedDeleting(site, term, termResponse.toTaxonomyError())
                }
            }
        }
    }

    private fun notifyFailedDeleting(site: SiteModel, term: TermModel, error: TaxonomyError) {
        val payload = RemoteTermPayload(term, site)
        payload.error = error
        dispatcher.dispatchDeletedTerm(payload)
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
                    payload.error = result.toTaxonomyError()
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
        var failure: WpRequestResult<*>? = null

        fun fetchPage(params: TermListParams) {
            client.listWithViewContext(site, endpointType, params) { termsResponse ->
                when (termsResponse) {
                    is WpRequestResult.Success -> {
                        allTerms.addAll(termsResponse.response.data)
                        val next = termsResponse.response.nextPageParams
                        if (next != null) {
                            fetchPage(next)
                        } else {
                            finishFetch(site, taxonomyName, allTerms, failure)
                        }
                    }
                    else -> {
                        failure = termsResponse
                        finishFetch(site, taxonomyName, allTerms, failure)
                    }
                }
            }
        }

        fetchPage(TermListParams(perPage = TERMS_PER_PAGE, page = 1, context = TermContext.VIEW))
    }

    private fun finishFetch(
        site: SiteModel,
        taxonomyName: String,
        allTerms: List<AnyTerm>,
        failure: WpRequestResult<*>?,
    ) {
        if (failure != null && allTerms.isEmpty()) {
            dispatcher.dispatchFetchedTerms(
                FetchTermsResponsePayload(
                    terms = null,
                    site = site,
                    taxonomy = taxonomyName,
                    complete = false,
                    error = failure.toTaxonomyError(),
                )
            )
            return
        }
        dispatcher.dispatchFetchedTerms(
            FetchTermsResponsePayload(
                terms = TermsModel(allTerms.map { it.toTermModel(site, taxonomyName) }),
                site = site,
                taxonomy = taxonomyName,
                complete = failure == null,
            )
        )
    }

    private fun AnyTerm.toTermModel(site: SiteModel, taxonomyName: String) = TermModel(
        id = NEW_LOCAL_TERM_ID,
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

    private fun WpRequestResult<*>.toTaxonomyError(): TaxonomyError {
        val statusCode = when (this) {
            is WpRequestResult.WpError -> statusCode
            is WpRequestResult.UnknownError -> statusCode
            else -> null
        }
        val type = if (statusCode == HTTP_UNAUTHORIZED || statusCode == HTTP_FORBIDDEN) {
            TaxonomyErrorType.UNAUTHORIZED
        } else {
            TaxonomyErrorType.GENERIC_ERROR
        }
        val message = (this as? WpRequestResult.WpError)?.errorMessage.orEmpty()
        return TaxonomyError(type, message)
    }

    companion object {
        private const val NEW_LOCAL_TERM_ID = 0
        const val DEFAULT_TAXONOMY_CATEGORY = "category"
        const val DEFAULT_TAXONOMY_TAG = "post_tag"
        private const val TERMS_PER_PAGE = 100
        private const val HTTP_UNAUTHORIZED = 401
        private const val HTTP_FORBIDDEN = 403
    }
}
