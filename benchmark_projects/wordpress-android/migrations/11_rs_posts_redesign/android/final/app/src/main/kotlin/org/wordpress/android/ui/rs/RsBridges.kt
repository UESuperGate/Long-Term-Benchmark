/*
 * Focused port of ui/rs/{RsToFluxCMapper,RsFluxCBridge,RsPostChangeListener}.kt (WordPress Android 27.7).
 */
package org.wordpress.android.ui.rs

import org.wordpress.android.sdk.AnyPostWithEditContext
import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.CauseOfOnPostChanged
import org.wordpress.android.sdk.Dispatcher
import org.wordpress.android.sdk.MainScheduler
import org.wordpress.android.sdk.OnPostChanged
import org.wordpress.android.sdk.OnPostUploaded
import org.wordpress.android.sdk.PostChangeSubscriber
import org.wordpress.android.sdk.PostEndpointType
import org.wordpress.android.sdk.PostModel
import org.wordpress.android.sdk.PostSqlUtils
import org.wordpress.android.sdk.PostStore
import org.wordpress.android.sdk.RequestExecutionErrorReason
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.WpErrorCode
import org.wordpress.android.sdk.WpRequestResult
import org.wordpress.android.sdk.WpServiceProvider

object RsToFluxCMapper {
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

class RsBridgeException(
    message: String?,
    val reason: RequestExecutionErrorReason? = null,
    val errorCode: WpErrorCode? = null,
) : IllegalStateException(message)

class RsFluxCBridge(
    private val serviceProvider: WpServiceProvider,
    private val postStore: PostStore,
    private val postSqlUtils: PostSqlUtils,
) {
    fun fetchAndBridgePost(
        remoteId: Long,
        site: SiteModel,
        lastModified: String? = null,
        callback: (Result<PostModel>) -> Unit,
    ): Cancellable = bridge(remoteId, site, lastModified, isPage = false, callback = callback)

    private fun bridge(
        remoteId: Long,
        site: SiteModel,
        lastModified: String?,
        isPage: Boolean,
        callback: (Result<PostModel>) -> Unit,
    ): Cancellable {
        val kind = if (isPage) "page" else "post"
        postStore.getPostByRemotePostId(remoteId, site)?.let { cached ->
            val fresh = lastModified == null || lastModified == cached.remoteLastModified
            if (cached.isPage == isPage && (fresh || cached.isLocallyChanged)) {
                callback(Result.success(cached))
                return Cancellable { }
            }
        }
        return serviceProvider.getService(site).posts().retrieveWithEditContext(
            if (isPage) PostEndpointType.PAGES else PostEndpointType.POSTS,
            remoteId,
        ) { response ->
            when (response) {
                is WpRequestResult.Success -> {
                    val model = RsToFluxCMapper.map(response.data, site).apply { this.isPage = isPage }
                    postSqlUtils.insertOrUpdatePost(model, false)
                    val stored = postStore.getPostByRemotePostId(remoteId, site)
                    if (stored != null) callback(Result.success(stored))
                    else callback(Result.failure(RsBridgeException("$kind not found in FluxC")))
                }
                is WpRequestResult.WpError ->
                    callback(Result.failure(RsBridgeException(response.errorMessage, errorCode = response.errorCode)))
                is WpRequestResult.RequestExecutionFailed ->
                    callback(Result.failure(RsBridgeException("Failed to fetch $kind", reason = response.reason)))
            }
        }
    }
}

data class RsUploadedPost(val remotePostId: Long, val status: String)

class RsPostChangeListener(
    private val dispatcher: Dispatcher,
    private val postStore: PostStore,
    private val mainScheduler: MainScheduler,
) : PostChangeSubscriber {
    private var localSiteId: Int? = null
    private var isPages: Boolean = false
    private var isStarted: Boolean = false
    private var changeTimer: Cancellable? = null

    var onChange: (() -> Unit)? = null
    var onUpload: ((RsUploadedPost) -> Unit)? = null

    fun start(site: SiteModel, isPages: Boolean) {
        if (isStarted) return
        this.localSiteId = site.id
        this.isPages = isPages
        isStarted = true
        dispatcher.register(this)
    }

    fun stop() {
        if (!isStarted) return
        isStarted = false
        localSiteId = null
        changeTimer?.cancel()
        changeTimer = null
        dispatcher.unregister(this)
    }

    override fun onPostUploaded(event: OnPostUploaded) {
        val post = event.post ?: return
        if (event.isError || post.localSiteId != localSiteId || post.isPage != isPages) return
        notifyChanged()
        if (post.remotePostId != 0L) {
            onUpload?.invoke(RsUploadedPost(post.remotePostId, post.status))
        }
    }

    override fun onPostChanged(event: OnPostChanged) {
        if (event.isError) return
        when (val cause = event.causeOfChange) {
            is CauseOfOnPostChanged.UpdatePost -> if (!cause.isLocalUpdate) notifyIfOurs(cause.localPostId)
            is CauseOfOnPostChanged.DeletePost -> notifyIfOurs(cause.localPostId)
            is CauseOfOnPostChanged.RestorePost -> notifyIfOurs(cause.localPostId)
            CauseOfOnPostChanged.Other -> Unit
        }
    }

    private fun notifyIfOurs(localPostId: Int) {
        val post = postStore.getPostByLocalPostId(localPostId)
        if (post != null && (post.localSiteId != localSiteId || post.isPage != isPages)) return
        notifyChanged()
    }

    private fun notifyChanged() {
        if (localSiteId == null) return
        changeTimer?.cancel()
        changeTimer = mainScheduler.postDelayed(CHANGE_DEBOUNCE_MS) {
            changeTimer = null
            if (localSiteId != null) onChange?.invoke()
        }
    }

    companion object {
        private const val CHANGE_DEBOUNCE_MS = 500L
    }
}
