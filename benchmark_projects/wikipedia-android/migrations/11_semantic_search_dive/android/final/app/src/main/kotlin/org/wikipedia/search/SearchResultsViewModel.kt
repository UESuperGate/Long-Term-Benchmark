package org.wikipedia.search

import org.wikipedia.Constants
import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.Cancellable
import org.wikipedia.search.semantic.SemanticSearchAbTest
import org.wikipedia.settings.PreferenceKeys
import org.wikipedia.settings.Prefs

class SearchResultsViewModel {
    private val semanticSearchAbTest = SemanticSearchAbTest()
    private val batchSize = 10
    private val delayMillis = 200L
    val countsPerLanguageCode = mutableListOf<Pair<String, Int>>()
    var isSemanticSearchFeedbackShown = false
    var isFromRecentSearch = false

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
    var lastXSearchIdSemantic: String = ""
    private var isSemanticSearchExposureSent = false

    var isSemanticSearchEnabled: Boolean = semanticSearchAbTest.isSemanticSearchEnabled(languageCode)
        private set
    var isSemanticSearchFirstUse: Boolean = Prefs.isSemanticSearchFirstUse
        private set

    private var debounceTask: Cancellable? = null
    private var searchGeneration: Int = 0
    private var prefObserver: Cancellable? = null

    var onSearchTermForLogging: ((String?) -> Unit)? = null
    var onLexicalResultsForLogging: ((List<SearchResult>?) -> Unit)? = null

    init {
        prefObserver = Prefs.observeKeys(
            PreferenceKeys.SEMANTIC_SEARCH_ENABLED,
            PreferenceKeys.SEMANTIC_SEARCH_IS_TEST_ACTIVE,
            PreferenceKeys.SEMANTIC_SEARCH_OVERRIDE_LANGUAGE,
            PreferenceKeys.SEMANTIC_SEARCH_FIRST_USE
        ) {
            isSemanticSearchEnabled = semanticSearchAbTest.isSemanticSearchEnabled(languageCode)
            isSemanticSearchFirstUse = Prefs.isSemanticSearchFirstUse
        }
    }

    fun updateSearchTerm(term: String?) {
        if (searchTerm != term) {
            lastXSearchIdSemantic = ""
        }
        searchTerm = term
        scheduleSearch()
    }

    fun updateLanguageCode(code: String) {
        if (languageCode != code) {
            lastXSearchIdSemantic = ""
        }
        languageCode = code
        isSemanticSearchEnabled = semanticSearchAbTest.isSemanticSearchEnabled(code)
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
            if (!term.isNullOrBlank()) {
                maybeSendSemanticSearchExposure(lang)
            }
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

    fun getSemanticEventActionContext(result: SearchResult? = null): Map<String, Any> {
        return buildMap {
            put("search_id_pre", lastXSearchIdPrefix)
            put("search_id_ful", lastXSearchIdFullText)
            put("search_id_sem", lastXSearchIdSemantic)
            if (result != null) {
                put("position", result.indexInApiCall)
                put("type", result.type.name)
            }
        }
    }

    private fun maybeSendSemanticSearchExposure(languageCode: String) {
        if (isSemanticSearchExposureSent || invokeSource == Constants.InvokeSource.PLACES ||
            !Prefs.isSemanticSearchEnabled || !semanticSearchAbTest.isSemanticSearchEligible(languageCode)
        ) {
            return
        }
        isSemanticSearchExposureSent = true
        semanticSearchAbTest.maybeSendExposureEvent()
    }

    fun disableSemanticSearch() {
        Prefs.isSemanticSearchEnabled = false
    }

    fun cleanup() {
        debounceTask?.cancel()
        prefObserver?.cancel()
    }
}
