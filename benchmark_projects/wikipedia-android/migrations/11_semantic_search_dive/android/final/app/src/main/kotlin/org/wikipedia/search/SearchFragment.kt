package org.wikipedia.search

import org.wikipedia.Constants
import org.wikipedia.WikipediaApp
import org.wikipedia.page.ExclusiveBottomSheetPresenter
import org.wikipedia.page.HistoryEntry
import org.wikipedia.page.PageActivity
import org.wikipedia.page.PageTitle
import org.wikipedia.search.semantic.SemanticSearchAbTest
import org.wikipedia.search.semantic.SemanticSearchInfoDialog
import org.wikipedia.search.semantic.SemanticSearchResultsDialog

class SearchFragment(
    val activity: SearchActivity,
    val invokeSource: Constants.InvokeSource,
    private var query: String? = null
) : SearchResultCallback {
    var searchLanguageCode: String = WikipediaApp.instance.languageState.appLanguageCode
        private set

    val recentSearchesFragment = RecentSearchesFragment(this)
    val searchResultsFragment = SearchResultsFragment(this)

    fun onCreateView() {
        searchResultsFragment.setInvokeSource(invokeSource)
        SemanticSearchAbTest().runIfEligible {
            activity.instrument?.submitInteraction(
                action = "impression",
                actionSubtype = invokeSource.value
            )
        }
        if (!query.isNullOrEmpty()) {
            startSearch(query, false)
        }
    }

    fun onQueryTextChange(queryText: String) {
        startSearch(queryText.trim(), false)
    }

    fun switchToSearch(text: String) {
        startSearch(text, force = true, isFromRecentSearch = true)
    }

    fun onLanguageTabSelected(selectedLanguageCode: String) {
        searchLanguageCode = selectedLanguageCode
        startSearch(query, false)
    }

    private fun startSearch(term: String?, force: Boolean, isFromRecentSearch: Boolean = false) {
        if (term.isNullOrEmpty()) {
            searchResultsFragment.hide()
        } else {
            searchResultsFragment.show()
        }
        query = term
        if (term.isNullOrBlank() && !force) return
        if (searchResultsFragment.isShowing) {
            searchResultsFragment.startSearch(term, force, isFromRecentSearch)
        }
    }

    override fun navigateToTitle(
        item: PageTitle,
        inNewTab: Boolean,
        position: Int,
        showSemanticSearchFeedback: Boolean,
        highlightText: String?,
        semanticSearchId: String?
    ) {
        val pageActivity = PageActivity()
        val historyEntry = HistoryEntry(item, HistoryEntry.SOURCE_SEARCH)
        val extras: Map<String, Any?> = mapOf(
            PageActivity.ARG_TITLE to item,
            PageActivity.EXTRA_HISTORYENTRY to historyEntry,
            PageActivity.EXTRA_SHOW_SEMANTIC_SEARCH_FEEDBACK to showSemanticSearchFeedback,
            PageActivity.EXTRA_SEMANTIC_SEARCH_ID to semanticSearchId,
            PageActivity.EXTRA_SEMANTIC_SEARCH_FUNNEL to activity.instrument?.funnel,
            PageActivity.EXTRA_HIGHLIGHT_TEXT to highlightText
        )
        WikipediaApp.instance.activities.startHostedActivity(pageActivity, extras)
        pageActivity.startWithIntent(extras)
    }

    override fun showSemanticSearchResultsDialog(query: String) {
        val dialog = SemanticSearchResultsDialog.newInstance(
            hostActivity = activity,
            callback = this,
            query = query,
            languageCode = searchLanguageCode,
            invokeSource = invokeSource,
            showFeedback = !searchResultsFragment.isSemanticSearchFeedbackShown
        )
        ExclusiveBottomSheetPresenter.show(dialog)
        dialog.onCreateView()
    }

    override fun showSemanticSearchInfoDialog() {
        val dialog = SemanticSearchInfoDialog.newInstance(activity, searchLanguageCode)
        ExclusiveBottomSheetPresenter.show(dialog)
        dialog.onCreateView()
    }

    override fun onSemanticSearchFeedbackShown() {
        searchResultsFragment.onSemanticSearchFeedbackShown()
    }

    override fun onSemanticSearchIdLoaded(searchId: String) {
        searchResultsFragment.setSemanticSearchId(searchId)
    }
}
