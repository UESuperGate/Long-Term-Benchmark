/*
 * Focused port of ui/rs/data/MediaDisplayUrl.kt (WordPress Android 27.7).
 */
package org.wordpress.android.ui.rs.data

import org.wordpress.android.sdk.MediaItem
import kotlin.math.abs

data class FeaturedImageUrls(val thumbnail: String, val hero: String)

internal data class ScaledSize(val width: Int, val height: Int, val url: String)

internal data class MediaImage(
    val sourceUrl: String,
    val sourceWidth: Int,
    val sourceHeight: Int,
    val sizes: List<ScaledSize>,
)

internal fun MediaItem.toMediaImage(): MediaImage = MediaImage(
    sourceUrl = sourceUrl,
    sourceWidth = width,
    sourceHeight = height,
    sizes = sizes.map { ScaledSize(it.width, it.height, it.url) }.sortedBy { it.width },
)

internal fun MediaImage.toDisplayUrl(
    isPhotonCapable: Boolean,
    isWpComRest: Boolean,
    widthPx: Int,
    heightPx: Int,
    maxRenderWidthPx: Int = Int.MAX_VALUE,
): String {
    val displayAspect = if (heightPx > 0) widthPx.toFloat() / heightPx else null
    val url = if (isPhotonCapable) {
        sourceUrl
    } else {
        renderAtLeast(widthPx.coerceAtMost(maxRenderWidthPx), displayAspect) ?: sourceUrl
    }
    if (!isWpComRest) return url
    val sep = if ('?' in url) "&" else "?"
    return if (isPhotonCapable && heightPx > 0) {
        "$url${sep}resize=$widthPx,$heightPx"
    } else {
        "$url${sep}w=$widthPx"
    }
}

private fun MediaImage.renderAtLeast(targetWidth: Int, displayAspect: Float?): String? {
    if (sourceWidth <= 0 || sourceHeight <= 0) return null
    val sourceRatio = sourceWidth.toFloat() / sourceHeight
    return sizes.firstOrNull {
        it.usableWidthFor(displayAspect) >= targetWidth &&
            (it.matchesRatio(sourceRatio) || (displayAspect != null && it.matchesRatio(displayAspect)))
    }?.url
}

private fun ScaledSize.usableWidthFor(displayAspect: Float?): Int {
    if (displayAspect == null || height <= 0) return width
    return if (width.toFloat() / height > displayAspect) {
        (height * displayAspect).toInt()
    } else {
        width
    }
}

private fun ScaledSize.matchesRatio(ratio: Float): Boolean =
    height > 0 && abs(width.toFloat() / height - ratio) <= ratio * ASPECT_TOLERANCE

private const val ASPECT_TOLERANCE = 0.05f
internal const val MAX_HERO_RENDER_WIDTH_PX = 1024
