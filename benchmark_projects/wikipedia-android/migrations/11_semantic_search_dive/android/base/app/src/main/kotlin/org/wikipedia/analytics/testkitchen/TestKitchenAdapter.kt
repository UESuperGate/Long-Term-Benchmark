package org.wikipedia.analytics.testkitchen

import org.wikipedia.WikipediaApp
import org.wikipedia.analytics.ABTest
import org.wikipedia.page.PageTitle
import org.wikipedia.sdk.TestKitchenClient

object TestKitchenAdapter {
    val client: TestKitchenClient get() = WikipediaApp.instance.testKitchenClient

    fun submitExperimentExposure(abTest: ABTest) {
        if (abTest.shouldInstrument()) {
            client.submitExperimentExposure(abTest.name, abTest.getGroupName(), WikipediaApp.instance.appInstallID)
        }
    }

    fun getPageData(pageTitle: PageTitle?): Map<String, Any?>? {
        if (pageTitle == null) return null
        return mapOf(
            "page_title" to pageTitle.prefixedText,
            "wiki_db" to pageTitle.wikiSite.dbName()
        )
    }
}
