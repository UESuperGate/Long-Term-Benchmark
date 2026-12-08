package org.wikipedia.page

import org.wikipedia.dataclient.WikiSite

class PageTitle(
    val text: String,
    val wikiSite: WikiSite,
    var thumbUrl: String? = null,
    var description: String? = null,
    var fragment: String? = null
) {
    val prefixedText: String get() = text.replace(" ", "_")
    val displayText: String get() = text.replace("_", " ")

    override fun equals(other: Any?): Boolean =
        other is PageTitle && other.prefixedText == prefixedText && other.wikiSite == wikiSite

    override fun hashCode(): Int = 31 * prefixedText.hashCode() + wikiSite.hashCode()
}
