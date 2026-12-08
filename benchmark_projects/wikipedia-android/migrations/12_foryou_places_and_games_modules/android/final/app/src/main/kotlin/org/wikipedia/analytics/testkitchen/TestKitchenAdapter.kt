package org.wikipedia.analytics.testkitchen

import org.wikipedia.page.PageTitle

object TestKitchenAdapter {
    fun getPageData(pageTitle: PageTitle): Map<String, Any?> = mapOf(
        "title" to pageTitle.text,
        "language" to pageTitle.wikiSite.languageCode
    )
}
