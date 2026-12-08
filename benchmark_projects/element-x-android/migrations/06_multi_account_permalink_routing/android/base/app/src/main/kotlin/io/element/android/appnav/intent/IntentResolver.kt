/*
 * Focused port of appnav/intent/IntentResolver.kt.
 */
package io.element.android.appnav.intent

import io.element.android.libraries.matrix.api.PermalinkData
import io.element.android.libraries.matrix.api.PermalinkParser

sealed interface ResolvedIntent {
    data class Permalink(val permalinkData: PermalinkData) : ResolvedIntent
}

class IntentResolver(
    private val permalinkParser: PermalinkParser,
) {
    fun resolve(actionViewData: String?): ResolvedIntent? {
        val permalinkData = actionViewData
            ?.let { permalinkParser.parse(it) }
            ?.takeIf { it !is PermalinkData.FallbackLink }
        if (permalinkData != null) return ResolvedIntent.Permalink(permalinkData)
        return null
    }
}
