package org.wikipedia.search

import org.wikipedia.Constants
import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.Cancellable

class SearchResultsViewModel {
    private val batchSize = 10
    private val delayMillis = 200L
    val countsPerLanguageCode = mutableListOf<Pair<String, Int>>()
    lateinit var invokeSource: Constants.InvokeSource

    var searchTerm: String? = null
        private set
    var languageCode: String = WikipediaApp.instance.languageState.appLanguageCode
        private set
    var lexicalResults: List<SearchResult> = emptyList()
        private set
    var isLoading: Boolean = false
        private set
    var isError: Boolean = false
        private set

    private var lastXSearchIdPrefix: String = ""
    private var lastXSearchIdFullText: String = ""
    private var debounceTask: Cancellable? = null
    private var searchGeneration: Int = 0

    var onSearchTermForLogging: ((String?) -> Unit)? = null
    var onLexicalResultsForLogging: ((List<SearchResult>?) -> Unit)? = null

    fun updateSearchTerm(term: String?) {
        searchTerm = term
        scheduleSearch()
    }

    fun updateLanguageCode(code: String) {
        languageCode = code
    }

    fun refreshSearchResults() {
        scheduleSearch()
    }

    private fun scheduleSearch() {
        debounceTask?.cancel()
        val generation = ++searchGeneration
        val term = searchTerm
        val lang = languageCode
        debounceTask = WikipediaApp.instance.mainScheduler.postDelayed(delayMillis) {
            if (generation != searchGeneration) return@postDelayed
            onSearchTermForLogging?.invoke(term)
            if (term.isNullOrEmpty() || lang.isEmpty()) {
                isLoading = false
                isError = false
                lexicalResults = emptyList()
                return@postDelayed
            }
            isLoading = true
            isError = false
            StandardSearchRepository().search(
                searchTerm = term,
                languageCode = lang,
                invokeSource = invokeSource,
                continuation = null,
                batchSize = batchSize,
                isPrefixSearch = true,
                countsPerLanguageCode = countsPerLanguageCode
            ) { result ->
                if (generation != searchGeneration) return@search
                isLoading = false
                result.onSuccess { res ->
                    isError = false
                    lastXSearchIdPrefix = res.xSearchIdPrefix.orEmpty()
                    lastXSearchIdFullText = res.xSearchIdFullText.orEmpty()
                    lexicalResults = res.results
                    onLexicalResultsForLogging?.invoke(res.results)
                }.onFailure {
                    isError = true
                    lexicalResults = emptyList()
                }
            }
        }
    }

    fun getStandardEventActionContext(result: SearchResult? = null): Map<String, Any> {
        return buildMap {
            put("search_id_pre", lastXSearchIdPrefix)
            put("search_id_ful", lastXSearchIdFullText)
            if (result != null) {
                put("position", result.indexInApiCall)
                put("type", result.type.name)
            }
        }
    }
}
