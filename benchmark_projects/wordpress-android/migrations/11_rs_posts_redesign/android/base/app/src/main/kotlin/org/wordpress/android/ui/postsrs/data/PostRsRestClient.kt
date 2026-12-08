/*
 * Focused port of ui/postsrs/data/PostRsRestClient.kt (WordPress Android 27.0).
 */
package org.wordpress.android.ui.postsrs.data

import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.DisplayMetricsProvider
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.WpRequestResult
import org.wordpress.android.sdk.WpServiceProvider

class PostRsRestClient(
    private val serviceProvider: WpServiceProvider,
    private val displayMetricsProvider: DisplayMetricsProvider,
) {
    private val mediaUrlCache = mutableMapOf<Long, String>()
    private val userNameCache = mutableMapOf<Long, String>()

    fun clearCaches() {
        mediaUrlCache.clear()
        userNameCache.clear()
    }

    fun fetchMediaUrls(
        site: SiteModel,
        mediaIds: List<Long>,
        widthDp: Int = 0,
        callback: (Map<Long, String>) -> Unit,
    ): Cancellable {
        val widthPx = if (widthDp > 0) displayMetricsProvider.dpToPx(widthDp) else 0
        val result = mutableMapOf<Long, String>()
        val uncached = mutableListOf<Long>()
        for (id in mediaIds) {
            val cached = mediaUrlCache[id]
            if (cached != null) {
                result[id] = toPhotonUrl(site, cached, widthPx)
            } else {
                uncached.add(id)
            }
        }
        if (uncached.isEmpty()) {
            callback(result)
            return Cancellable { }
        }
        return serviceProvider.getService(site).media().listWithEditContext(uncached, PER_PAGE) { response ->
            if (response is WpRequestResult.Success) {
                for (media in response.data) {
                    mediaUrlCache[media.id] = media.sourceUrl
                    result[media.id] = toPhotonUrl(site, media.sourceUrl, widthPx)
                }
            }
            callback(result)
        }
    }

    fun fetchUserDisplayNames(
        site: SiteModel,
        userIds: List<Long>,
        callback: (Map<Long, String>) -> Unit,
    ): Cancellable {
        val result = mutableMapOf<Long, String>()
        val uncached = mutableListOf<Long>()
        for (id in userIds) {
            val cached = userNameCache[id]
            if (cached != null) result[id] = cached else uncached.add(id)
        }
        if (uncached.isEmpty()) {
            callback(result)
            return Cancellable { }
        }
        return serviceProvider.getService(site).users().listWithViewContext(uncached, PER_PAGE) { response ->
            if (response is WpRequestResult.Success) {
                for (user in response.data) {
                    userNameCache[user.id] = user.name
                    result[user.id] = user.name
                }
            }
            callback(result)
        }
    }

    private fun toPhotonUrl(site: SiteModel, sourceUrl: String, widthPx: Int): String {
        if (!site.isPhotonCapable || widthPx <= 0) return sourceUrl
        val sep = if ('?' in sourceUrl) "&" else "?"
        return "$sourceUrl${sep}w=$widthPx"
    }

    companion object {
        private const val PER_PAGE = 100
    }
}
