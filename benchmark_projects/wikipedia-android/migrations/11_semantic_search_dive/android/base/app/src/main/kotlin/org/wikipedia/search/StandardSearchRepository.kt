package org.wikipedia.search

import org.wikipedia.Constants
import org.wikipedia.WikipediaApp
import org.wikipedia.dataclient.WikiSite

data class StandardSearchResults(
    val results: List<SearchResult>,
    val continuation: Int? = null,
    val xSearchIdPrefix: String? = null,
    val xSearchIdFullText: String? = null
)

class StandardSearchRepository {
    fun search(
        searchTerm: String,
        languageCode: String,
        invokeSource: Constants.InvokeSource,
        continuation: Int?,
        batchSize: Int,
        isPrefixSearch: Boolean,
        countsPerLanguageCode: MutableList<Pair<String, Int>>,
        callback: (Result<StandardSearchResults>) -> Unit
    ) {
        val wikiSite = WikiSite.forLanguageCode(languageCode)
        val resultList = mutableListOf<SearchResult>()
        var lastXSearchIdPrefix: String? = null
        var lastXSearchIdFullText: String? = null
        var currentContinuation = continuation

        fun finishCountsIfEmpty() {
            if (resultList.isEmpty() && currentContinuation == null) {
                countsPerLanguageCode.clear()
                val langs = WikipediaApp.instance.languageState.appLanguageCodes
                var idx = 0
                fun nextLang() {
                    if (idx >= langs.size) {
                        callback(Result.success(StandardSearchResults(resultList.distinctBy { it.pageTitle.prefixedText }, currentContinuation, lastXSearchIdPrefix, lastXSearchIdFullText)))
                        return
                    }
                    val lang = langs[idx++]
                    if (lang == languageCode) {
                        countsPerLanguageCode.add(lang to 0)
                        nextLang()
                        return
                    }
                    WikipediaApp.instance.service.prefixSearch(lang, searchTerm, batchSize, 0) { prefixRes ->
                        val count = prefixRes.getOrNull()?.pages?.size ?: 0
                        if (count > 0) {
                            countsPerLanguageCode.add(lang to count)
                            nextLang()
                        } else {
                            WikipediaApp.instance.service.fullTextSearch(lang, searchTerm, batchSize, null, null) { ftRes ->
                                countsPerLanguageCode.add(lang to (ftRes.getOrNull()?.pages?.size ?: 0))
                                nextLang()
                            }
                        }
                    }
                }
                nextLang()
            } else {
                callback(Result.success(StandardSearchResults(resultList.distinctBy { it.pageTitle.prefixedText }, currentContinuation, lastXSearchIdPrefix, lastXSearchIdFullText)))
            }
        }

        fun runFullTextIfNeeded() {
            if (resultList.size < batchSize) {
                WikipediaApp.instance.service.fullTextSearch(languageCode, searchTerm, batchSize, currentContinuation, null) { ftResult ->
                    ftResult.onFailure {
                        callback(Result.failure(it))
                    }.onSuccess { resp ->
                        lastXSearchIdFullText = resp.xSearchId
                        currentContinuation = resp.continuationOffset
                        resultList.addAll(resp.pages.sortedBy { it.index }.map {
                            SearchResult(it, wikiSite, SearchResult.SearchResultType.FULL_TEXT, indexInApiCall = it.index)
                        })
                        finishCountsIfEmpty()
                    }
                }
            } else {
                finishCountsIfEmpty()
            }
        }

        if (isPrefixSearch) {
            WikipediaApp.instance.service.prefixSearch(languageCode, searchTerm, batchSize, 0) { prefixResult ->
                prefixResult.onFailure {
                    callback(Result.failure(it))
                }.onSuccess { resp ->
                    lastXSearchIdPrefix = resp.xSearchId
                    currentContinuation = 0
                    resultList.addAll(resp.pages.sortedBy { it.index }.map {
                        SearchResult(it, wikiSite, SearchResult.SearchResultType.PREFIX, indexInApiCall = it.index)
                    })
                    runFullTextIfNeeded()
                }
            }
        } else {
            runFullTextIfNeeded()
        }
    }
}
