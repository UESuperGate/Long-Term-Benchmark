/*
 * Focused port of the SDK-side APIs used by the posts screens in WordPress Android (27.0 -> 27.7):
 * FluxC (SiteModel, PostModel, PostStore, PostSqlUtils, AccountStore, Dispatcher), wordpress-rs
 * (ObservablePostCollection, WpPostsEndpoint, WpMediaEndpoint, WpUsersEndpoint, WpCommentsEndpoint),
 * StatsDataSource, AppPrefsWrapper, WpComWpRsFeatureConfig, BlazeFeatureUtils and platform wrappers.
 */
package org.wordpress.android.sdk

enum class AuthorFilterSelection {
    EVERYONE,
    ME,
}

data class SiteModel(
    val id: Int = 1,
    val siteId: Long = 1L,
    val url: String = "https://example.blog",
    val isWpCom: Boolean = false,
    val isJetpackConnected: Boolean = false,
    val origin: Int = ORIGIN_APP_PASSWORD,
    val apiRestUsernamePlain: String? = null,
    val apiRestPasswordPlain: String? = null,
    val isSingleUserSite: Boolean? = null,
    val hasCapabilityEditOthersPosts: Boolean = true,
    val hasCapabilityPublishPosts: Boolean = true,
    val hasCapabilityViewStats: Boolean = false,
    val isPhotonCapable: Boolean = false,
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

data class AccountModel(
    val userId: Long = 0L,
    val avatarUrl: String? = null,
    val accessToken: String? = null,
)

interface AccountStore {
    val account: AccountModel?
}

interface AppPrefsWrapper {
    var postListAuthorSelection: AuthorFilterSelection
    var isContentListCondensed: Boolean
}

interface WpComWpRsFeatureConfig {
    fun isEnabled(): Boolean
}

interface BlazeFeatureUtils {
    fun isSiteBlazeEligible(site: SiteModel): Boolean
}

interface DisplayMetricsProvider {
    val density: Float
    val widthPixels: Int
    fun dpToPx(dp: Int): Int = (dp * density).toInt()
}

/** A request or timer in flight, which can be cancelled; a cancelled request never calls back. */
fun interface Cancellable {
    fun cancel()
}

// --- FluxC ---------------------------------------------------------------------------------------------------

enum class FluxCPostStatus(val value: String) {
    PUBLISHED("publish"),
    DRAFT("draft"),
    PENDING("pending"),
    PRIVATE("private"),
    SCHEDULED("future"),
    TRASHED("trash"),
}

data class PostModel(
    var localPostId: Int = 0,
    var localSiteId: Int = 0,
    var remotePostId: Long = 0L,
    var title: String = "",
    var content: String = "",
    var status: String = FluxCPostStatus.DRAFT.value,
    var isPage: Boolean = false,
    var isLocallyChanged: Boolean = false,
    var remoteLastModified: String = "",
    var categoryIdList: List<Long> = emptyList(),
    var postFormat: String = "",
)

sealed interface CauseOfOnPostChanged {
    data class UpdatePost(val localPostId: Int, val isLocalUpdate: Boolean) : CauseOfOnPostChanged
    data class DeletePost(val localPostId: Int) : CauseOfOnPostChanged
    data class RestorePost(val localPostId: Int) : CauseOfOnPostChanged
    data object Other : CauseOfOnPostChanged
}

data class OnPostChanged(
    val causeOfChange: CauseOfOnPostChanged,
    val isError: Boolean = false,
)

data class OnPostUploaded(
    val post: PostModel?,
    val isError: Boolean = false,
)

interface PostChangeSubscriber {
    fun onPostChanged(event: OnPostChanged)
    fun onPostUploaded(event: OnPostUploaded)
}

interface Dispatcher {
    fun register(subscriber: PostChangeSubscriber)
    fun unregister(subscriber: PostChangeSubscriber)
}

sealed interface FluxCResult<out T> {
    data class Success<T>(val data: T) : FluxCResult<T>
    data class Failure(val message: String?) : FluxCResult<Nothing>
}

data class LegacyPostsPage(val posts: List<PostModel>, val hasMore: Boolean)

interface PostStore {
    fun getPostByRemotePostId(remotePostId: Long, site: SiteModel): PostModel?
    fun getPostByLocalPostId(localPostId: Int): PostModel?
    fun instantiatePostModel(
        site: SiteModel,
        isPage: Boolean,
        title: String,
        content: String,
        status: String,
        categoryIds: List<Long>,
        postFormat: String,
        isLocalDraft: Boolean,
    ): PostModel

    fun fetchPosts(
        site: SiteModel,
        statuses: List<FluxCPostStatus>,
        offset: Int,
        number: Int,
        callback: (FluxCResult<LegacyPostsPage>) -> Unit,
    ): Cancellable
}

interface PostSqlUtils {
    fun insertOrUpdatePost(post: PostModel, overwriteLocalChanges: Boolean)
}

// --- wordpress-rs --------------------------------------------------------------------------------------------

sealed interface RsPostStatus {
    val value: String

    data object Publish : RsPostStatus { override val value = "publish" }
    data object Draft : RsPostStatus { override val value = "draft" }
    data object Pending : RsPostStatus { override val value = "pending" }
    data object Private : RsPostStatus { override val value = "private" }
    data object Future : RsPostStatus { override val value = "future" }
    data object Trash : RsPostStatus { override val value = "trash" }
    data object Any : RsPostStatus { override val value = "any" }
    data class Custom(override val value: String) : RsPostStatus
}

enum class WpApiParamOrder { ASC, DESC }
enum class WpApiParamPostsOrderBy { DATE }
enum class PostCommentStatus { OPEN, CLOSED }
enum class PostEndpointType { POSTS, PAGES }

data class PostListFilter(
    val status: List<RsPostStatus>,
    val order: WpApiParamOrder = WpApiParamOrder.DESC,
    val orderby: WpApiParamPostsOrderBy = WpApiParamPostsOrderBy.DATE,
    val search: String? = null,
    val author: List<Long> = emptyList(),
)

data class AnyPostWithEditContext(
    val id: Long,
    val titleRaw: String?,
    val titleRendered: String?,
    val excerptRaw: String?,
    val excerptRendered: String?,
    val dateGmtMs: Long,
    val modifiedGmt: String,
    val link: String,
    val author: Long?,
    val featuredMedia: Long?,
    val password: String?,
    val commentStatus: PostCommentStatus,
    val status: RsPostStatus,
    val sticky: Boolean?,
    val parent: Long? = null,
)

sealed interface PostItemState {
    data class Fresh(val data: AnyPostWithEditContext) : PostItemState
    data class Stale(val data: AnyPostWithEditContext) : PostItemState
    data class FetchingWithData(val data: AnyPostWithEditContext) : PostItemState
    data class FailedWithData(val errorMessage: String, val data: AnyPostWithEditContext) : PostItemState
    data object Missing : PostItemState
    data object Fetching : PostItemState
    data class Failed(val errorMessage: String) : PostItemState
}

data class PostCollectionItem(val id: Long, val state: PostItemState)

enum class CollectionListState {
    IDLE,
    FETCHING_FIRST_PAGE,
    FETCHING_NEXT_PAGE,
    ERROR,
}

data class CollectionListInfo(
    val state: CollectionListState,
    val hasMorePages: Boolean,
)

interface ObservablePostCollection {
    fun refresh(callback: (WpRequestResult<Unit>) -> Unit): Cancellable
    fun loadNextPage(callback: (WpRequestResult<Unit>) -> Unit): Cancellable
    fun loadItems(): List<PostCollectionItem>
    fun listInfo(): CollectionListInfo?
    fun addDataObserver(observer: () -> Unit)
    fun addListInfoObserver(observer: () -> Unit)
    fun close()
}

enum class RequestExecutionErrorReason {
    DeviceIsOfflineError,
    NonExistentSiteError,
    ConnectionError,
    HttpTimeoutError,
    GenericError,
    HttpError,
    HttpAuthenticationRejectedError,
    HttpAuthenticationRequiredError,
}

sealed interface WpErrorCode {
    data object Unauthorized : WpErrorCode
    data object ApplicationPasswordNotFound : WpErrorCode
    data object NoAuthenticatedAppPassword : WpErrorCode
    data object PostInvalidPageNumber : WpErrorCode
    data class Other(val code: String) : WpErrorCode
}

class RsApiException(
    val reason: RequestExecutionErrorReason? = null,
    val errorCode: WpErrorCode? = null,
    val statusCode: Int? = null,
    message: String? = null,
) : RuntimeException(message)

sealed interface FetchException {
    class Api(val v1: RsApiException) : RuntimeException(v1.message), FetchException
}

sealed interface WpRequestResult<out T> {
    data class Success<T>(val data: T, val nextPage: Int? = null, val total: Int? = null) : WpRequestResult<T>
    data class WpError(
        val errorMessage: String?,
        val errorCode: WpErrorCode? = null,
        val statusCode: Int? = null,
    ) : WpRequestResult<Nothing>
    data class RequestExecutionFailed(
        val reason: RequestExecutionErrorReason,
        val statusCode: Int? = null,
        val errorMessage: String? = null,
    ) : WpRequestResult<Nothing>
}

data class MediaSizeItem(val width: Int, val height: Int, val url: String)

data class MediaItem(
    val id: Long,
    val sourceUrl: String,
    val width: Int,
    val height: Int,
    val sizes: List<MediaSizeItem>,
)

data class UserItem(val id: Long, val name: String)
data class CommentStub(val id: Long, val postId: Long)
data class CommentsBatchResponse(val comments: List<CommentStub>, val total: Int?)

interface WpPostsEndpoint {
    fun getObservablePostMetadataCollectionWithEditContext(
        endpointType: PostEndpointType,
        filter: PostListFilter,
        perPage: Int,
    ): ObservablePostCollection

    fun retrieveWithEditContext(
        endpointType: PostEndpointType,
        postId: Long,
        callback: (WpRequestResult<AnyPostWithEditContext>) -> Unit,
    ): Cancellable

    fun trashPost(
        endpointType: PostEndpointType,
        postId: Long,
        callback: (WpRequestResult<Unit>) -> Unit,
    ): Cancellable

    fun deletePostPermanently(
        endpointType: PostEndpointType,
        postId: Long,
        callback: (WpRequestResult<Unit>) -> Unit,
    ): Cancellable

    fun updatePost(
        endpointType: PostEndpointType,
        postId: Long,
        status: RsPostStatus,
        callback: (WpRequestResult<Unit>) -> Unit,
    ): Cancellable

    fun listPublishedAuthorIds(
        postType: String,
        callback: (WpRequestResult<List<Long>>) -> Unit,
    ): Cancellable
}

interface WpMediaEndpoint {
    fun listWithEditContext(
        includeIds: List<Long>,
        perPage: Int,
        callback: (WpRequestResult<List<MediaItem>>) -> Unit,
    ): Cancellable
}

interface WpUsersEndpoint {
    fun listWithViewContext(
        includeIds: List<Long>,
        perPage: Int,
        callback: (WpRequestResult<List<UserItem>>) -> Unit,
    ): Cancellable
}

interface WpCommentsEndpoint {
    fun filterListWithViewContext(
        postIds: List<Long>,
        perPage: Int,
        callback: (WpRequestResult<CommentsBatchResponse>) -> Unit,
    ): Cancellable
}

interface WpService {
    fun posts(): WpPostsEndpoint
    fun media(): WpMediaEndpoint
    fun users(): WpUsersEndpoint
    fun comments(): WpCommentsEndpoint
}

interface WpServiceProvider {
    fun getService(site: SiteModel): WpService
}

sealed interface PostViewsDataResult {
    data class Success(val totalViews: Long) : PostViewsDataResult
    data class Error(val reason: String) : PostViewsDataResult
}

interface StatsDataSource {
    fun fetchPostViews(
        siteId: Long,
        postId: Long,
        callback: (PostViewsDataResult) -> Unit,
    ): Cancellable
}

// --- platform ------------------------------------------------------------------------------------------------

interface NetworkUtilsWrapper {
    fun isNetworkAvailable(): Boolean
}

interface MainScheduler {
    fun postDelayed(delayMs: Long, task: () -> Unit): Cancellable
    fun currentTimeMillis(): Long
}

data class SnackbarMessage(
    val message: String,
    val args: List<Any> = emptyList(),
    val actionLabel: String? = null,
    val onAction: (() -> Unit)? = null,
)
