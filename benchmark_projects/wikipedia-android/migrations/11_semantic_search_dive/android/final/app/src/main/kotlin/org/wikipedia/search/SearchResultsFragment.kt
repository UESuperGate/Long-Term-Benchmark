package org.wikipedia.search

import org.wikipedia.Constants
import org.wikipedia.WikipediaApp
import org.wikipedia.analytics.ABTest
import org.wikipedia.analytics.testkitchen.TestKitchenAdapter
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.page.PageTitle
import org.wikipedia.search.semantic.SemanticSearchAbTest
import org.wikipedia.settings.Prefs
import org.wikipedia.util.FeedbackUtil

interface SearchResultCallback {
    fun navigateToTitle(
        item: PageTitle,
        inNewTab: Boolean,
        position: Int,
        showSemanticSearchFeedback: Boolean = false,
        highlightText: String? = null,
        semanticSearchId: String? = null
    )
    fun showSemanticSearchResultsDialog(query: String)
    fun showSemanticSearchInfoDialog()
    fun onSemanticSearchFeedbackShown()
    fun onSemanticSearchIdLoaded(searchId: String)
}

class SearchResultsFragment(private val parentFragment: SearchFragment) {
    val viewModel = SearchResultsViewModel()
    private val semanticSearchAbTest = SemanticSearchAbTest()
    var isShowing: Boolean = false
        private set

    init {
        viewModel.onSearchTermForLogging = { query ->
            if (!query.isNullOrEmpty()) {
                semanticSearchAbTest.runIfEligible {
                    val isFromRecentSearch = viewModel.isFromRecentSearch
                    parentFragment.activity.instrument?.submitInteraction(
                        action = "init",
                        actionSubtype = if (isFromRecentSearch) "recent_search" else null,
                        elementId = if (isFromRecentSearch) "search_result" else null,
                        actionContext = mapOf(
                            "query" to query,
                            "query_trunc" to (query.length > 256)
                        )
                    )
                }
            }
        }
        viewModel.onLexicalResultsForLogging = { data ->
            if (data != null) {
                parentFragment.activity.instrument?.submitInteraction(
                    "show_search_result",
                    actionContext = viewModel.getStandardEventActionContext()
                )
                submitSemanticLexicalResultEvent("impression")
            }
        }
    }

    val isSemanticSearchEffective: Boolean
        get() = viewModel.isSemanticSearchEnabled && viewModel.invokeSource != Constants.InvokeSource.PLACES

    val shouldShowSemanticSearchEntryPoint: Boolean
        get() = isShowing && isSemanticSearchEffective && !viewModel.searchTerm.isNullOrBlank() && !viewModel.isError

    val shouldShowNoResults: Boolean
        get() = !viewModel.isLoading && !viewModel.isError && !viewModel.searchTerm.isNullOrEmpty() &&
            viewModel.lexicalResults.isEmpty() && !isSemanticSearchEffective

    fun show() {
        isShowing = true
    }

    fun hide() {
        isShowing = false
    }

    fun startSearch(term: String?, force: Boolean, isFromRecentSearch: Boolean) {
        if (!force && viewModel.searchTerm == term && viewModel.languageCode == parentFragment.searchLanguageCode) {
            return
        }
        parentFragment.activity.instrument?.setDefaultMediaWikiData(WikiSite.forLanguageCode(parentFragment.searchLanguageCode).dbName())
        viewModel.updateLanguageCode(parentFragment.searchLanguageCode)
        viewModel.updateSearchTerm(if (term.isNullOrBlank()) "" else term)
        viewModel.isFromRecentSearch = isFromRecentSearch
        if (force) {
            viewModel.refreshSearchResults()
        }
    }

    fun clickResult(index: Int) {
        val result = viewModel.lexicalResults.getOrNull(index) ?: return
        parentFragment.activity.instrument?.submitInteraction(
            "search_result_click",
            pageData = TestKitchenAdapter.getPageData(result.pageTitle),
            actionContext = viewModel.getStandardEventActionContext(result)
        )
        submitSemanticLexicalResultEvent("click", result)
        parentFragment.navigateToTitle(result.pageTitle, false, index)
    }

    fun clickSemanticSearchEntryCard() {
        if (!shouldShowSemanticSearchEntryPoint) return
        val isFirstUse = viewModel.isSemanticSearchFirstUse
        if (isFirstUse) {
            Prefs.isSemanticSearchFirstUse = false
        }
        semanticSearchAbTest.runIfEligible {
            parentFragment.activity.instrument?.submitInteraction(
                action = "click",
                elementId = "enter_semantic_search"
            )
            if (isFirstUse) {
                parentFragment.activity.instrument?.submitInteraction(
                    action = "click",
                    elementId = "try_now_button"
                )
            }
        }
        viewModel.searchTerm?.let {
            parentFragment.showSemanticSearchResultsDialog(it)
        }
    }

    fun clickSemanticSearchInfo() {
        if (!shouldShowSemanticSearchEntryPoint) return
        semanticSearchAbTest.runIfEligible {
            parentFragment.activity.instrument?.submitInteraction(
                action = "click",
                elementId = "info_button"
            )
        }
        parentFragment.showSemanticSearchInfoDialog()
    }

    fun clickSemanticSearchClose() {
        if (!shouldShowSemanticSearchEntryPoint) return
        viewModel.disableSemanticSearch()
        semanticSearchAbTest.runIfEligible {
            parentFragment.activity.instrument?.submitInteraction(
                action = "click",
                elementId = "close_semantic_button"
            )
        }
        FeedbackUtil.showMessage(
            message = "semantic_search_snackbar_message",
            actionLabel = "semantic_search_snackbar_action_label"
        ) {
            WikipediaApp.instance.activities.startActivity("SettingsActivity", emptyMap())
        }
    }

    private fun submitSemanticLexicalResultEvent(action: String, result: SearchResult? = null) {
        semanticSearchAbTest.runIfEligible {
            val isTreatment = semanticSearchAbTest.group == ABTest.GROUP_2
            parentFragment.activity.instrument?.submitInteraction(
                action = action,
                elementId = "search_result",
                actionSubtype = "lexical_result",
                actionContext = if (isTreatment) viewModel.getSemanticEventActionContext(result) else viewModel.getStandardEventActionContext(result)
            )
        }
    }

    fun setInvokeSource(invokeSource: Constants.InvokeSource) {
        viewModel.invokeSource = invokeSource
    }

    fun setSemanticSearchId(searchId: String) {
        viewModel.lastXSearchIdSemantic = searchId
    }

    val isSemanticSearchFeedbackShown: Boolean get() = viewModel.isSemanticSearchFeedbackShown

    fun onSemanticSearchFeedbackShown() {
        viewModel.isSemanticSearchFeedbackShown = true
    }
}
