/*
 * Focused port of ui/rs/data/RsSiteRestClient.kt (WordPress Android 27.7).
 */
package org.wordpress.android.ui.rs.data

import org.wordpress.android.sdk.Cancellable
import org.wordpress.android.sdk.DisplayMetricsProvider
import org.wordpress.android.sdk.SiteModel
import org.wordpress.android.sdk.WpRequestResult
import org.wordpress.android.sdk.WpServiceProvider

class RsSiteRestClient(
    private val serviceProvider: WpServiceProvider,
    private val displayMetricsProvider: DisplayMetricsProvider,
) {
    private val mediaImageCache = mutableMapOf<String, MediaImage>()
    private val userNameCache = mutableMapOf<String, String>()

    fun clearCaches() {
        mediaImageCache.clear()
        userNameCache.clear()
    }

    fun fetchFeaturedImageUrls(
        site: SiteModel,
        mediaIds: List<Long>,
        thumbnailDp: Int,
        heroHeightDp: Int,
        callback: (Map<Long, FeaturedImageUrls>) -> Unit,
    ): Cancellable {
        val isPhoton = site.isPhotonCapable
        val isWpComRest = site.isUsingWpComRestApi
        val thumbnailPx = displayMetricsProvider.dpToPx(thumbnailDp)
        val heroHeightPx = displayMetricsProvider.dpToPx(heroHeightDp)
        val heroWidthPx = displayMetricsProvider.widthPixels

        val resolved = mutableMapOf<Long, MediaImage>()
        val uncached = mutableListOf<Long>()
        for (id in mediaIds) {
            val cached = mediaImageCache[mediaCacheKey(site, id)]
            if (cached != null) resolved[id] = cached else uncached.add(id)
        }
        val mapToUrls: (Map<Long, MediaImage>) -> Map<Long, FeaturedImageUrls> = { images ->
            images.mapValues { (_, image) ->
                FeaturedImageUrls(
                    thumbnail = image.toDisplayUrl(isPhoton, isWpComRest, thumbnailPx, thumbnailPx),
                    hero = image.toDisplayUrl(isPhoton, isWpComRest, heroWidthPx, heroHeightPx, MAX_HERO_RENDER_WIDTH_PX),
                )
            }
        }
        if (uncached.isEmpty()) {
            callback(mapToUrls(resolved))
            return Cancellable { }
        }
        return serviceProvider.getService(site).media().listWithEditContext(uncached, PER_PAGE) { response ->
            if (response is WpRequestResult.Success) {
                for (media in response.data) {
                    val img = media.toMediaImage()
                    mediaImageCache[mediaCacheKey(site, media.id)] = img
                    resolved[media.id] = img
                }
            }
            callback(mapToUrls(resolved))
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
            val cached = userNameCache[userCacheKey(site, id)]
            if (cached != null) result[id] = cached else uncached.add(id)
        }
        if (uncached.isEmpty()) {
            callback(result)
            return Cancellable { }
        }
        return serviceProvider.getService(site).users().listWithViewContext(uncached, PER_PAGE) { response ->
            if (response is WpRequestResult.Success) {
                for (user in response.data) {
                    userNameCache[userCacheKey(site, user.id)] = user.name
                    result[user.id] = user.name
                }
            }
            callback(result)
        }
    }

    fun fetchPublishedAuthorIds(
        site: SiteModel,
        postType: String,
        callback: (List<Long>?) -> Unit,
    ): Cancellable {
        return serviceProvider.getService(site).posts().listPublishedAuthorIds(postType) { response ->
            if (response is WpRequestResult.Success) callback(response.data) else callback(null)
        }
    }

    private fun mediaCacheKey(site: SiteModel, mediaId: Long) = "${site.id}:$mediaId"
    private fun userCacheKey(site: SiteModel, userId: Long) = "${site.id}:$userId"

    companion object {
        private const val PER_PAGE = 100
    }
}
