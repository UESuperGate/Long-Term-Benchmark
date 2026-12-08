/*
 * Focused port of ui/rs/{WpRsRouting,RsCollectionScope,RsTabUiState,RsTabLoading,RsTabRefreshJobs,
 * RsErrorUtils,RsSnackbars,RsDateFormatter,RsVisibleRows,RsReveal,RsPostStatusMapper}.kt (27.7).
 */
package org.wordpress.android.ui.rs

import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.FetchException
import org.wordpress.android.sdk.NetworkUtilsWrapper
import org.wordpress.android.sdk.RequestExecutionErrorReason
import org.wordpress.android.sdk.RsApiException
import org.wordpress.android.sdk.RsPostStatus
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.SnackbarMessage
import org.wordpress.android.sdk.WpComWpRsFeatureConfig
import org.wordpress.android.sdk.WpErrorCode
import org.wordpress.android.sdk.WpRequestResult
import kotlin.math.abs

class WpRsRouting(private val wpComWpRsFeatureConfig: WpComWpRsFeatureConfig) {
    fun canUseWpRs(site: SiteModel?): Boolean = site != null &&
        (site.hasApplicationPassword() || (site.isUsingWpComRestApi && wpComWpRsFeatureConfig.isEnabled()))
}

class RsCollectionScope {
    private val handles = mutableSetOf<Cancellable>()
    var generation: Int = 0
        private set

    fun track(handle: Cancellable): Cancellable {
        handles += handle
        return Cancellable {
            handles.remove(handle)
            handle.cancel()
        }
    }

    fun untrack(handle: Cancellable) {
        handles.remove(handle)
    }

    fun reset() {
        generation++
        handles.toList().forEach { it.cancel() }
        handles.clear()
    }
}

data class RsTabUiState<T>(
    val items: List<T> = emptyList(),
    val isLoading: Boolean = false,
    val isRefreshing: Boolean = false,
    val isLoadingMore: Boolean = false,
    val canLoadMore: Boolean = false,
    val error: String? = null,
    val isAuthError: Boolean = false,
)

object RsTabLoading {
    fun onRefreshStarted(hasItems: Boolean, hasFetched: Boolean): Boolean = !hasItems && !hasFetched
    fun onItemsLoaded(wasLoading: Boolean, hasItems: Boolean): Boolean = wasLoading && !hasItems
    fun onListInfoChanged(
        wasLoading: Boolean,
        isFetchingFirstPage: Boolean,
        hasItems: Boolean,
        hasFetched: Boolean,
    ): Boolean = wasLoading && (isFetchingFirstPage || (!hasItems && !hasFetched))
}

class RefreshHandle(var isActive: Boolean = true)

class RsTabRefreshJobs<T> {
    private val jobs = mutableMapOf<T, RefreshHandle>()
    private val replays = mutableMapOf<T, Boolean>()

    fun deferIfRunning(tab: T, isUserRefresh: Boolean): Boolean {
        if (jobs[tab]?.isActive != true) return false
        replays[tab] = (replays[tab] ?: false) || isUserRefresh
        return true
    }

    fun onStarted(tab: T, handle: RefreshHandle) {
        jobs[tab] = handle
    }

    fun onFinished(tab: T): Boolean? {
        jobs.remove(tab)?.isActive = false
        return replays.remove(tab)
    }

    fun clear() {
        jobs.values.forEach { it.isActive = false }
        jobs.clear()
        replays.clear()
    }
}

object RsErrorUtils {
    fun unwrapException(e: Exception?): Exception? =
        (e as? FetchException.Api)?.v1 ?: e

    fun isAuthError(e: Exception?): Boolean =
        isAuthError(failureReason(e), errorCode(e))

    fun isAuthError(reason: RequestExecutionErrorReason?, errorCode: WpErrorCode?): Boolean =
        reason == RequestExecutionErrorReason.HttpAuthenticationRejectedError ||
            reason == RequestExecutionErrorReason.HttpAuthenticationRequiredError ||
            errorCode is WpErrorCode.Unauthorized ||
            errorCode is WpErrorCode.ApplicationPasswordNotFound ||
            errorCode is WpErrorCode.NoAuthenticatedAppPassword

    fun isPastLastPage(e: Exception?): Boolean =
        errorCode(e) is WpErrorCode.PostInvalidPageNumber

    private fun failureReason(e: Exception?): RequestExecutionErrorReason? =
        (e as? RsBridgeException)?.reason ?: (unwrapException(e) as? RsApiException)?.reason

    private fun errorCode(e: Exception?): WpErrorCode? =
        (e as? RsBridgeException)?.errorCode ?: (unwrapException(e) as? RsApiException)?.errorCode

    private fun isConnectionFailure(reason: RequestExecutionErrorReason?): Boolean =
        reason == RequestExecutionErrorReason.DeviceIsOfflineError ||
            reason == RequestExecutionErrorReason.NonExistentSiteError ||
            reason == RequestExecutionErrorReason.ConnectionError

    fun friendlyErrorMessage(
        e: Exception? = null,
        defaultKey: String? = null,
        networkUtilsWrapper: NetworkUtilsWrapper,
        reason: RequestExecutionErrorReason? = null,
        errorCode: WpErrorCode? = null,
    ): String {
        val failureReason = reason ?: failureReason(e)
        return when {
            isConnectionFailure(failureReason) || !networkUtilsWrapper.isNetworkAvailable() -> "error_generic_network"
            isAuthError(failureReason, errorCode ?: errorCode(e)) -> "post_rs_error_auth"
            defaultKey != null -> defaultKey
            else -> "request_failed_message"
        }
    }
}

fun toRsException(result: WpRequestResult<*>): RsApiException = when (result) {
    is WpRequestResult.WpError -> RsApiException(errorCode = result.errorCode, statusCode = result.statusCode, message = result.errorMessage)
    is WpRequestResult.RequestExecutionFailed -> RsApiException(reason = result.reason, statusCode = result.statusCode, message = result.errorMessage)
    is WpRequestResult.Success -> RsApiException(message = "unexpected")
}

fun sendWithRetry(
    sink: (SnackbarMessage) -> Unit,
    message: String,
    isAuthError: Boolean = false,
    onRetry: () -> Unit,
) {
    if (isAuthError) {
        sink(SnackbarMessage(message))
    } else {
        sink(SnackbarMessage(message, actionLabel = "retry", onAction = onRetry))
    }
}

fun checkNetworkAndNotify(
    sink: (SnackbarMessage) -> Unit,
    networkUtilsWrapper: NetworkUtilsWrapper,
): Boolean {
    if (networkUtilsWrapper.isNetworkAvailable()) return true
    sink(SnackbarMessage("no_network_message"))
    return false
}

object RsDateFormatter {
    private const val MILLIS_PER_SECOND = 1000L
    private const val SECONDS_PER_MINUTE = 60L
    private const val SECONDS_PER_HOUR = 3600L
    private const val HOURS_PER_DAY = 24L
    private const val DAYS_PER_WEEK = 7L
    private const val SECONDS_PER_WEEK = SECONDS_PER_HOUR * HOURS_PER_DAY * DAYS_PER_WEEK

    fun format(dateGmtMs: Long, nowMs: Long, nowLabel: String, isScheduled: Boolean = false): String {
        val secondsSince = abs((nowMs - dateGmtMs) / MILLIS_PER_SECOND)
        return when {
            isScheduled -> "scheduled:$dateGmtMs"
            secondsSince < SECONDS_PER_MINUTE -> nowLabel
            secondsSince < SECONDS_PER_WEEK -> "${secondsSince / SECONDS_PER_MINUTE}m"
            else -> "date:$dateGmtMs"
        }
    }
}

class RsVisibleRows<TAB> {
    private val byTab = mutableMapOf<TAB, Set<Long>>()
    fun record(tab: TAB, ids: List<Long>) {
        byTab[tab] = ids.toSet()
    }
    fun visible(tab: TAB): Set<Long> = byTab[tab].orEmpty()
    fun clear() = byTab.clear()
}

data class RsReveal<TAB>(val tab: TAB, val remoteId: Long)

fun String.toRsPostStatus(): RsPostStatus? = when (this) {
    "publish" -> RsPostStatus.Publish
    "draft" -> RsPostStatus.Draft
    "pending" -> RsPostStatus.Pending
    "private" -> RsPostStatus.Private
    "future" -> RsPostStatus.Future
    "trash" -> RsPostStatus.Trash
    else -> null
}
