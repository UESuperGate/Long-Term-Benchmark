package org.wikipedia.search

import org.wikipedia.Constants
import org.wikipedia.WikipediaApp
import org.wikipedia.analytics.testkitchen.TestKitchenAdapter
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.page.PageTitle

interface SearchResultCallback {
    fun navigateToTitle(item: PageTitle, inNewTab: Boolean, position: Int)
}

class SearchResultsFragment(private val parentFragment: SearchFragment) {
    val viewModel = SearchResultsViewModel()
    var isShowing: Boolean = false
        private set

    init {
        viewModel.onSearchTermForLogging = { query ->
            if (!query.isNullOrEmpty()) {
                parentFragment.activity.instrument?.submitInteraction(
                    "search_init",
                    actionContext = mapOf("query" to query)
                )
            }
        }
        viewModel.onLexicalResultsForLogging = { data ->
            if (data != null) {
                parentFragment.activity.instrument?.submitInteraction(
                    "show_search_result",
                    actionContext = viewModel.getStandardEventActionContext()
                )
            }
        }
    }

    val shouldShowNoResults: Boolean
        get() = !viewModel.isLoading && !viewModel.isError && !viewModel.searchTerm.isNullOrEmpty() && viewModel.lexicalResults.isEmpty()

    fun show() {
        isShowing = true
    }

    fun hide() {
        isShowing = false
    }

    fun startSearch(term: String?, force: Boolean) {
        if (!force && viewModel.searchTerm == term && viewModel.languageCode == parentFragment.searchLanguageCode) {
            return
        }
        parentFragment.activity.instrument?.setDefaultMediaWikiData(WikiSite.forLanguageCode(parentFragment.searchLanguageCode).dbName())
        viewModel.updateLanguageCode(parentFragment.searchLanguageCode)
        viewModel.updateSearchTerm(if (term.isNullOrBlank()) "" else term)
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
        parentFragment.navigateToTitle(result.pageTitle, false, index)
    }

    fun setInvokeSource(invokeSource: Constants.InvokeSource) {
        viewModel.invokeSource = invokeSource
    }
}
