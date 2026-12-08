/*
 * Focused port of ui/postsrs/{PostRsDateFormatter,PostRsErrorUtils,PostRsToFluxCMapper,PostRsFluxCBridge}.kt (27.0).
 */
package org.wordpress.android.ui.postsrs

import org.wordpress.android.sdk.AnyPostWithEditContext
import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.FetchException
import org.wordpress.android.sdk.MainScheduler
import org.wordpress.android.sdk.NetworkUtilsWrapper
import org.wordpress.android.sdk.PostEndpointType
import org.wordpress.android.sdk.PostModel
import org.wordpress.android.sdk.PostSqlUtils
import org.wordpress.android.sdk.PostStore
import org.wordpress.android.sdk.RequestExecutionErrorReason
import org.wordpress.android.sdk.RsApiException
import org.wordpress.android.sdk.RsPostStatus
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.WpErrorCode
import org.wordpress.android.sdk.WpRequestResult
import org.wordpress.android.sdk.WpServiceProvider
import kotlin.math.abs

object PostRsDateFormatter {
    private const val MILLIS_PER_SECOND = 1000L
    private const val SECONDS_PER_HOUR = 3600L
    private const val HOURS_PER_DAY = 24L
    private const val DAYS_PER_WEEK = 7L
    private const val SECONDS_PER_WEEK = SECONDS_PER_HOUR * HOURS_PER_DAY * DAYS_PER_WEEK

    fun format(dateGmtMs: Long, status: RsPostStatus?, nowMs: Long): String {
        val isScheduled = status is RsPostStatus.Future
        val secondsSince = (nowMs - dateGmtMs) / MILLIS_PER_SECOND
        val useRelative = !isScheduled && abs(secondsSince) < SECONDS_PER_WEEK
        return when {
            useRelative -> {
                val minutes = abs(secondsSince) / 60L
                "${minutes}m"
            }
            isScheduled -> "scheduled:$dateGmtMs"
            else -> "date:$dateGmtMs"
        }
    }
}

object PostRsErrorUtils {
    fun unwrapException(e: Exception?): Exception? =
        (e as? FetchException.Api)?.v1 ?: e

    fun isAuthError(e: Exception?): Boolean {
        val api = unwrapException(e) as? RsApiException ?: return false
        val reason = api.reason
        val errorCode = api.errorCode
        return reason == RequestExecutionErrorReason.HttpAuthenticationRejectedError ||
            reason == RequestExecutionErrorReason.HttpAuthenticationRequiredError ||
            errorCode is WpErrorCode.Unauthorized ||
            errorCode is WpErrorCode.ApplicationPasswordNotFound ||
            errorCode is WpErrorCode.NoAuthenticatedAppPassword
    }

    fun friendlyErrorMessage(
        e: Exception? = null,
        defaultKey: String? = null,
        networkUtilsWrapper: NetworkUtilsWrapper,
    ): String {
        val api = unwrapException(e) as? RsApiException
        val reason = api?.reason
        return when {
            reason == RequestExecutionErrorReason.DeviceIsOfflineError ||
                !networkUtilsWrapper.isNetworkAvailable() -> "error_generic_network"
            isAuthError(e) -> "post_rs_error_auth"
            defaultKey != null -> defaultKey
            else -> "request_failed_message"
        }
    }
}

object PostRsToFluxCMapper {
    fun map(post: AnyPostWithEditContext, site: SiteModel): PostModel = PostModel(
        localSiteId = site.id,
        remotePostId = post.id,
        title = post.titleRaw?.takeIf { it.isNotBlank() } ?: post.titleRendered ?: "",
        content = post.excerptRaw?.takeIf { it.isNotBlank() } ?: post.excerptRendered ?: "",
        status = post.status.value,
        isPage = false,
        remoteLastModified = post.modifiedGmt,
    )
}

class PostRsFluxCBridge(
    private val serviceProvider: WpServiceProvider,
    private val postStore: PostStore,
    private val postSqlUtils: PostSqlUtils,
) {
    fun fetchAndBridge(
        remotePostId: Long,
        site: SiteModel,
        lastModified: String? = null,
        callback: (Result<PostModel>) -> Unit,
    ): Cancellable {
        postStore.getPostByRemotePostId(remotePostId, site)?.let { cached ->
            val fresh = lastModified == null || lastModified == cached.remoteLastModified
            if (!cached.isPage && (fresh || cached.isLocallyChanged)) {
                callback(Result.success(cached))
                return Cancellable { }
            }
        }
        return serviceProvider.getService(site).posts().retrieveWithEditContext(PostEndpointType.POSTS, remotePostId) { res ->
            when (res) {
                is WpRequestResult.Success -> {
                    val model = PostRsToFluxCMapper.map(res.data, site)
                    postSqlUtils.insertOrUpdatePost(model, false)
                    val stored = postStore.getPostByRemotePostId(remotePostId, site)
                    if (stored != null) {
                        callback(Result.success(stored))
                    } else {
                        callback(Result.failure(IllegalStateException("post_not_found")))
                    }
                }
                is WpRequestResult.WpError -> callback(Result.failure(RsApiException(errorCode = res.errorCode, statusCode = res.statusCode, message = res.errorMessage)))
                is WpRequestResult.RequestExecutionFailed -> callback(Result.failure(RsApiException(reason = res.reason, statusCode = res.statusCode, message = res.errorMessage)))
            }
        }
    }
}

fun toRsException(result: WpRequestResult<*>): RsApiException = when (result) {
    is WpRequestResult.WpError -> RsApiException(errorCode = result.errorCode, statusCode = result.statusCode, message = result.errorMessage)
    is WpRequestResult.RequestExecutionFailed -> RsApiException(reason = result.reason, statusCode = result.statusCode, message = result.errorMessage)
    is WpRequestResult.Success -> RsApiException(message = "unexpected")
}
