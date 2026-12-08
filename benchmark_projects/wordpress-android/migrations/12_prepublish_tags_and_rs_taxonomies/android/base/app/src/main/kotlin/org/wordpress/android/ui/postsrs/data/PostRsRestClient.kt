package org.wordpress.android.ui.postsrs.data

import org.wordpress.android.sdk.AnyTerm
import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.TermContext
import org.wordpress.android.sdk.TermEndpointType
import org.wordpress.android.sdk.TermListParams
import org.wordpress.android.sdk.WpApiClientProvider
import org.wordpress.android.sdk.WpRequestResult

data class TermsPageResult(
    val terms: List<AnyTerm>,
    val nextPageParams: TermListParams?,
)

class PostRsRestClient(
    private val wpApiClientProvider: WpApiClientProvider,
) {
    fun fetchTermsPage(
        site: SiteModel,
        endpointType: TermEndpointType,
        search: String? = null,
        nextPageParams: TermListParams? = null,
        onSuccess: (TermsPageResult) -> Unit,
        onError: (String) -> Unit,
    ): Cancellable {
        val client = wpApiClientProvider.getWpApiClient(site)
        val params = nextPageParams ?: TermListParams(perPage = 100, page = 1, search = search, context = TermContext.VIEW)
        return client.listWithViewContext(site, endpointType, params) { response ->
            when (response) {
                is WpRequestResult.Success -> onSuccess(
                    TermsPageResult(response.response.data, response.response.nextPageParams)
                )
                is WpRequestResult.WpError -> onError(response.errorMessage)
                is WpRequestResult.UnknownError -> onError(response.message.ifEmpty { "Failed to fetch terms" })
            }
        }
    }

    fun createTerm(
        site: SiteModel,
        endpointType: TermEndpointType,
        name: String,
        parentId: Long? = null,
        onResult: (Long?) -> Unit,
    ): Cancellable {
        val client = wpApiClientProvider.getWpApiClient(site)
        return client.create(site, endpointType, name, parentId) { response ->
            when (response) {
                is WpRequestResult.Success -> onResult(response.response.id)
                else -> onResult(null)
            }
        }
    }
}
