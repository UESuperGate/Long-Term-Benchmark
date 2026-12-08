package org.wikipedia.dataclient

import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.FeedPageModel
import org.wikipedia.sdk.GeoPageModel
import org.wikipedia.sdk.OnThisDayResponse

class WikiSiteService(private val wikiSite: WikiSite) {
    fun getArticlesByTopic(topicId: String, limit: Int, callback: (Result<List<FeedPageModel>>) -> Unit) {
        WikipediaApp.instance.service.getArticlesByTopic(wikiSite.languageCode, topicId, limit, callback)
    }

    fun searchMoreLike(term: String, limit: Int, callback: (Result<List<FeedPageModel>>) -> Unit) {
        WikipediaApp.instance.service.searchMoreLike(wikiSite.languageCode, term, limit, callback)
    }

    fun getInfoWithExtractsByPageTitles(titles: String, callback: (Result<List<FeedPageModel>>) -> Unit) {
        WikipediaApp.instance.service.getInfoWithExtractsByPageTitles(wikiSite.languageCode, titles, callback)
    }

    fun getGeoSearchWithExtracts(
        coordinates: String,
        radiusMeters: Int,
        limit: Int,
        callback: (Result<List<GeoPageModel>>) -> Unit
    ) {
        WikipediaApp.instance.service.getGeoSearchWithExtracts(
            wikiSite.languageCode,
            coordinates,
            radiusMeters,
            limit,
            callback
        )
    }

    fun getOnThisDay(month: Int, day: Int, callback: (Result<OnThisDayResponse>) -> Unit) {
        WikipediaApp.instance.service.getOnThisDay(wikiSite.languageCode, month, day, callback)
    }
}

object ServiceFactory {
    fun get(wikiSite: WikiSite): WikiSiteService = WikiSiteService(wikiSite)
    fun getRest(wikiSite: WikiSite): WikiSiteService = WikiSiteService(wikiSite)
}
