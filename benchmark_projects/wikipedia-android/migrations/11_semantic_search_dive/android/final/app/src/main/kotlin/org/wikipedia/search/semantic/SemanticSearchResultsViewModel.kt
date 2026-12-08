package org.wikipedia.search.semantic

import org.wikipedia.Constants
import org.wikipedia.WikipediaApp
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.sdk.Cancellable
import org.wikipedia.search.SearchResult
import org.wikipedia.util.UiState

class SemanticSearchResultsViewModel(
    val searchQuery: String,
    languageCodeArg: String,
    val invokeSource: Constants.InvokeSource,
    private val showFeedback: Boolean
) {
    private val semanticBatchSize = 8
    val languageCode: String = languageCodeArg.ifEmpty { WikipediaApp.instance.languageState.appLanguageCode }

    var semanticSearchResultsState: UiState<List<SearchResult>> = UiState.Loading
        private set
    var feedbackState = FeedbackState()
        private set
    var lastXSearchIdSemantic: String = ""
    var isFeedbackPending: Boolean = false
        private set

    var onStateChanged: ((UiState<List<SearchResult>>) -> Unit)? = null
    var onFeedbackVisible: (() -> Unit)? = null
    private var feedbackTimer: Cancellable? = null

    init {
        loadSemanticSearchResults()
    }

    fun selectFeedbackRating(isPositive: Boolean) {
        feedbackState = feedbackState.copy(isPositive = isPositive)
    }

    fun submitFeedback() {
        feedbackState = feedbackState.copy(isVisible = false)
    }

    fun onFeedbackShown() {
        isFeedbackPending = false
    }

    fun suppressFeedback() {
        isFeedbackPending = false
        feedbackTimer?.cancel()
        feedbackTimer = null
        feedbackState = feedbackState.copy(isVisible = false)
    }

    fun deferFeedbackToArticle(): Boolean {
        if (!feedbackState.isVisible) {
            return false
        }
        feedbackState = feedbackState.copy(isVisible = false)
        return true
    }

    fun cancelTimers() {
        feedbackTimer?.cancel()
        feedbackTimer = null
    }

    fun loadSemanticSearchResults() {
        feedbackTimer?.cancel()
        feedbackTimer = null
        semanticSearchResultsState = UiState.Loading
        onStateChanged?.invoke(semanticSearchResultsState)

        if (searchQuery.isEmpty() || languageCode.isEmpty()) {
            semanticSearchResultsState = UiState.Success(emptyList())
            onStateChanged?.invoke(semanticSearchResultsState)
            return
        }

        val wikiSite = WikiSite.forLanguageCode(languageCode)
        WikipediaApp.instance.service.fullTextSearch(languageCode, searchQuery, semanticBatchSize, 0, "hl") { result ->
            result.onFailure { throwable ->
                semanticSearchResultsState = UiState.Error(throwable)
                onStateChanged?.invoke(semanticSearchResultsState)
            }.onSuccess { response ->
                lastXSearchIdSemantic = response.xSearchId.orEmpty()
                val pages = response.pages.sortedBy { it.index }
                val semanticResults = pages.map { page ->
                    SearchResult(
                        page = page,
                        wiki = wikiSite,
                        type = SearchResult.SearchResultType.SEMANTIC,
                        indexInApiCall = page.index
                    )
                }
                semanticSearchResultsState = UiState.Success(semanticResults)
                onStateChanged?.invoke(semanticSearchResultsState)

                semanticResults.forEach { sr ->
                    loadAttribution(wikiSite, sr)
                }
                initFeedbackState(semanticResults)
            }
        }
    }

    private fun initFeedbackState(semanticResults: List<SearchResult>) {
        if (showFeedback && semanticResults.isNotEmpty()) {
            isFeedbackPending = true
            feedbackTimer = WikipediaApp.instance.mainScheduler.postDelayed(FEEDBACK_DISPLAY_DELAY_MILLIS) {
                if (!isFeedbackPending) return@postDelayed
                feedbackState = feedbackState.copy(isVisible = true)
                onFeedbackVisible?.invoke()
            }
        }
    }

    private fun loadAttribution(wikiSite: WikiSite, searchResult: SearchResult) {
        WikipediaApp.instance.service.getAttribution(wikiSite.languageCode, searchResult.pageTitle.prefixedText) { result ->
            val attr = result.getOrNull() ?: return@getAttribution
            val current = semanticSearchResultsState as? UiState.Success ?: return@getAttribution
            semanticSearchResultsState = UiState.Success(current.data.map {
                if (it.pageTitle == searchResult.pageTitle) {
                    it.copy(
                        editCounts = attr.totalUnique,
                        referenceCounts = attr.referenceCount,
                        lastUpdated = attr.lastUpdated
                    )
                } else {
                    it
                }
            })
        }
    }

    data class FeedbackState(
        val isVisible: Boolean = false,
        val isPositive: Boolean? = null
    )

    companion object {
        private const val FEEDBACK_DISPLAY_DELAY_MILLIS = 3000L
        private val quotationMarks = mapOf(
            "ja" to "『",
            "ar" to "❞",
            "fr" to "«"
        )

        fun getQuotationMark(languageCode: String): String = quotationMarks[languageCode] ?: "«"
    }
}
