package org.wikipedia.page

import org.wikipedia.dataclient.WikiSite

data class PageTitle(
    val text: String,
    val wiki: WikiSite,
    var thumbUrl: String? = null,
    var description: String? = null,
    var displayText: String = text,
    var extract: String? = null,
    var fragment: String? = null
) {
    val prefixedText: String get() = text.replace(" ", "_")
    val wikiSite: WikiSite get() = wiki
}
