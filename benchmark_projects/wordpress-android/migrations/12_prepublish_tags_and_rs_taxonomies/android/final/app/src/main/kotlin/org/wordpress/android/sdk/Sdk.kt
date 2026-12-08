package org.wordpress.android.sdk

enum class TermEndpointType {
    CATEGORIES,
    TAGS,
}

enum class TermContext {
    VIEW,
    EDIT,
}

data class SiteModel(
    val id: Int = 1,
    val siteId: Long = 1L,
    val url: String = "https://example.blog",
    val role: String = "administrator",
    val isWpCom: Boolean = false,
    val isJetpackConnected: Boolean = false,
    val origin: Int = ORIGIN_APP_PASSWORD,
    val apiRestUsernamePlain: String? = null,
    val apiRestPasswordPlain: String? = null,
    val hasCapabilityManageCategories: Boolean = true,
    val hasCapabilityPublishPosts: Boolean = true,
) {
    fun hasApplicationPassword(): Boolean =
        !apiRestUsernamePlain.isNullOrEmpty() && !apiRestPasswordPlain.isNullOrEmpty()

    val isUsingWpComRestApi: Boolean
        get() = (isWpCom || isJetpackConnected) && origin == ORIGIN_WPCOM_REST

    companion object {
        const val ORIGIN_WPCOM_REST = 1
        const val ORIGIN_XMLRPC = 2
        const val ORIGIN_APP_PASSWORD = 3
    }
}

data class TermModel(
    var id: Int = 0,
    var localSiteId: Int = 0,
    var remoteTermId: Long = 0L,
    var taxonomy: String = "",
    var name: String = "",
    var slug: String = "",
    var description: String = "",
    var parentRemoteId: Long = 0L,
    var isHierarchical: Boolean = false,
    var postCount: Int = 0,
)

data class TermsModel(
    val terms: List<TermModel>,
)

data class PostModel(
    var localPostId: Int = 0,
    var localSiteId: Int = 0,
    var remotePostId: Long = 0L,
    var title: String = "",
    var content: String = "",
    var status: String = "draft",
    var isPage: Boolean = false,
    var categoryIdList: List<Long> = emptyList(),
    var tagNameList: List<String> = emptyList(),
    var tagIdList: List<Long> = emptyList(),
)

data class TermListParams(
    val perPage: Int = 100,
    val page: Int = 1,
    val search: String? = null,
    val context: TermContext = TermContext.VIEW,
)

data class AnyTerm(
    val id: Long,
    val count: Long = 0L,
    val description: String = "",
    val link: String = "",
    val name: String,
    val slug: String,
    val taxonomy: String,
    val parent: Long? = null,
)

data class TermsListResponse(
    val data: List<AnyTerm>,
    val nextPageParams: TermListParams? = null,
)

data class TermDeleteResponse(
    val deleted: Boolean,
    val previous: AnyTerm? = null,
)

sealed interface WpRequestResult<out T> {
    data class Success<T>(val response: T) : WpRequestResult<T>
    data class WpError(
        val errorCode: String,
        val errorMessage: String,
        val statusCode: Int = 400,
    ) : WpRequestResult<Nothing>
    data class UnknownError(
        val statusCode: Int,
        val message: String = "",
    ) : WpRequestResult<Nothing>
}

enum class TaxonomyErrorType {
    UNAUTHORIZED,
    GENERIC_ERROR,
}

data class TaxonomyError(
    val type: TaxonomyErrorType,
    val message: String = "",
)

enum class TaxonomyAction {
    FETCH_CATEGORIES,
    FETCH_TAGS,
    FETCHED_TERMS,
    PUSH_TERM,
    PUSHED_TERM,
    DELETE_TERM,
    DELETED_TERM,
    REMOVE_TERM,
    UPDATE_TERM,
}

data class OnTaxonomyChanged(
    val rowsAffected: Int,
    val causeOfChange: TaxonomyAction?,
    val taxonomy: String? = null,
    val error: TaxonomyError? = null,
) {
    val isError: Boolean get() = error != null
}

data class OnTermUploaded(
    val term: TermModel?,
    val error: TaxonomyError? = null,
) {
    val isError: Boolean get() = error != null
}

data class FetchTermsResponsePayload(
    val terms: TermsModel?,
    val site: SiteModel?,
    val taxonomy: String,
    val complete: Boolean = true,
    val error: TaxonomyError? = null,
) {
    val isError: Boolean get() = error != null
}

data class RemoteTermPayload(
    val term: TermModel,
    val site: SiteModel,
    var error: TaxonomyError? = null,
) {
    val isError: Boolean get() = error != null
}

interface TaxonomySubscriber {
    fun onTaxonomyChanged(event: OnTaxonomyChanged) {}
    fun onTermUploaded(event: OnTermUploaded) {}
}

interface TaxonomyActionHandler {
    fun onFetchTerms(site: SiteModel, taxonomyName: String)
    fun onFetchedTerms(payload: FetchTermsResponsePayload)
    fun onPushTerm(site: SiteModel, term: TermModel)
    fun onPushedTerm(payload: RemoteTermPayload)
    fun onDeleteTerm(site: SiteModel, term: TermModel)
    fun onDeletedTerm(payload: RemoteTermPayload)
}

interface Dispatcher {
    fun register(subscriber: TaxonomySubscriber)
    fun unregister(subscriber: TaxonomySubscriber)
    fun registerHandler(handler: TaxonomyActionHandler)
    fun dispatchFetchCategories(site: SiteModel)
    fun dispatchFetchTags(site: SiteModel)
    fun dispatchFetchedTerms(payload: FetchTermsResponsePayload)
    fun dispatchPushTerm(site: SiteModel, term: TermModel)
    fun dispatchPushedTerm(payload: RemoteTermPayload)
    fun dispatchDeleteTerm(site: SiteModel, term: TermModel)
    fun dispatchDeletedTerm(payload: RemoteTermPayload)
    fun emitTaxonomyChanged(event: OnTaxonomyChanged)
    fun emitTermUploaded(event: OnTermUploaded)
}

interface TaxonomySqlUtils {
    fun insertOrUpdateTerm(term: TermModel): Int
    fun clearTaxonomyForSite(site: SiteModel, taxonomyName: String)
    fun getTermsForSite(site: SiteModel, taxonomyName: String): List<TermModel>
    fun getTermByRemoteId(site: SiteModel, remoteTermId: Long, taxonomyName: String): TermModel?
    fun removeTerm(term: TermModel): Int
    fun getAllTerms(): List<TermModel>
}

fun interface Cancellable {
    fun cancel()
}

interface WpTermsEndpoint {
    fun listWithEditContext(
        site: SiteModel,
        endpointType: TermEndpointType,
        params: TermListParams,
        callback: (WpRequestResult<TermsListResponse>) -> Unit,
    ): Cancellable

    fun listWithViewContext(
        site: SiteModel,
        endpointType: TermEndpointType,
        params: TermListParams,
        callback: (WpRequestResult<TermsListResponse>) -> Unit,
    ): Cancellable

    fun create(
        site: SiteModel,
        endpointType: TermEndpointType,
        name: String,
        parentId: Long?,
        callback: (WpRequestResult<AnyTerm>) -> Unit,
    ): Cancellable

    fun delete(
        site: SiteModel,
        endpointType: TermEndpointType,
        termId: Long,
        callback: (WpRequestResult<TermDeleteResponse>) -> Unit,
    ): Cancellable
}

interface WpPostsEndpoint {
    fun updatePost(
        site: SiteModel,
        postId: Long,
        categoryIds: List<Long>,
        tagIds: List<Long>,
        tagNames: List<String>,
        status: String,
        callback: (WpRequestResult<Long>) -> Unit,
    ): Cancellable
}

interface WpApiClientProvider {
    fun getWpApiClient(site: SiteModel): WpTermsEndpoint
}

interface NetworkUtilsWrapper {
    fun isNetworkAvailable(): Boolean
}

interface MainScheduler {
    fun currentTimeMillis(): Long
    fun postDelayed(delayMs: Long, task: () -> Unit): Cancellable
}

interface AnalyticsTrackerWrapper {
    fun track(statName: String)
}

interface SnackbarRouter {
    fun showSnackbar(message: String)
}

interface ToastRouter {
    fun showToast(message: String)
}

interface PostSyncObserver {
    fun onPostTagsUpdated(tagsCsv: String)
}
