package org.wikipedia.search

import org.wikipedia.dataclient.WikiSite
import org.wikipedia.page.PageTitle
import org.wikipedia.sdk.SearchPageModel

data class SearchResult(
    val pageTitle: PageTitle,
    val redirectFrom: String? = null,
    val type: SearchResultType = SearchResultType.PREFIX,
    val snippet: String? = null,
    val indexInApiCall: Int = 0,
    val sectionTitle: String? = null,
    val editCounts: Int? = null,
    val referenceCounts: Int? = null,
    val lastUpdated: String? = null
) {
    enum class SearchResultType {
        PREFIX, FULL_TEXT, HISTORY, TAB_LIST, READING_LIST, SEMANTIC
    }

    constructor(
        page: SearchPageModel,
        wiki: WikiSite,
        type: SearchResultType = SearchResultType.PREFIX,
        indexInApiCall: Int = 0,
        editCounts: Int? = null,
        referenceCounts: Int? = null,
        lastUpdated: String? = null
    ) : this(
        pageTitle = PageTitle(
            text = page.title,
            wikiSite = wiki,
            thumbUrl = page.thumbUrl,
            description = page.description
        ),
        redirectFrom = page.redirectFrom,
        type = type,
        snippet = page.snippet,
        indexInApiCall = indexInApiCall,
        sectionTitle = page.sectionTitle,
        editCounts = editCounts,
        referenceCounts = referenceCounts,
        lastUpdated = lastUpdated
    )
}
