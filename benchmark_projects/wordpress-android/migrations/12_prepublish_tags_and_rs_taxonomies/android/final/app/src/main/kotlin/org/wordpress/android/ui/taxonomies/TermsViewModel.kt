package org.wordpress.android.ui.taxonomies

import org.wordpress.android.sdk.AnyTerm
import org.wordpress.android.sdk.Dispatcher
import org.wordpress.android.sdk.FetchTermsResponsePayload
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.TermContext
import org.wordpress.android.sdk.TermEndpointType
import org.wordpress.android.sdk.TermListParams
import org.wordpress.android.sdk.TermModel
import org.wordpress.android.sdk.TermsModel
import org.wordpress.android.sdk.WpApiClientProvider
import org.wordpress.android.sdk.WpRequestResult

class TermsViewModel(
    private val wpApiClientProvider: WpApiClientProvider,
    private val dispatcher: Dispatcher,
) {
    fun loadTerms(site: SiteModel, taxonomySlug: String) {
        val endpoint = if (taxonomySlug == "category") TermEndpointType.CATEGORIES else TermEndpointType.TAGS
        val client = wpApiClientProvider.getWpApiClient(site)
        client.listWithEditContext(site, endpoint, TermListParams(perPage = 100, page = 1, context = TermContext.EDIT)) { result ->
            when (result) {
                is WpRequestResult.Success -> syncToFluxC(site, taxonomySlug, result.response.data)
                else -> Unit
            }
        }
    }

    private fun syncToFluxC(site: SiteModel, taxonomySlug: String, terms: List<AnyTerm>) {
        // Local row id: 0 lets FluxC match by remote id instead of overwriting another row
        val payload = FetchTermsResponsePayload(
            terms = TermsModel(
                terms.map { term ->
                    TermModel(
                        id = 0,
                        localSiteId = site.id,
                        remoteTermId = term.id,
                        taxonomy = taxonomySlug,
                        name = term.name,
                        slug = term.slug,
                        description = term.description,
                        parentRemoteId = term.parent ?: 0L,
                        isHierarchical = term.parent != null,
                        postCount = term.count.toInt(),
                    )
                }
            ),
            site = site,
            taxonomy = taxonomySlug,
            complete = true,
        )
        dispatcher.dispatchFetchedTerms(payload)
    }
}
