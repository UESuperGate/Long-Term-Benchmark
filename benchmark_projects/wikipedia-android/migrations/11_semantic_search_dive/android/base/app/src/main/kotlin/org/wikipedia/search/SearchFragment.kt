package org.wikipedia.search

import org.wikipedia.Constants
import org.wikipedia.WikipediaApp
import org.wikipedia.page.HistoryEntry
import org.wikipedia.page.PageActivity
import org.wikipedia.page.PageTitle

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
        activity.instrument?.submitInteraction("search_impression", actionSource = invokeSource.value)
        if (!query.isNullOrEmpty()) {
            startSearch(query, false)
        }
    }

    fun onQueryTextChange(queryText: String) {
        startSearch(queryText.trim(), false)
    }

    fun switchToSearch(text: String) {
        startSearch(text, true)
    }

    fun onLanguageTabSelected(selectedLanguageCode: String) {
        searchLanguageCode = selectedLanguageCode
        startSearch(query, false)
    }

    private fun startSearch(term: String?, force: Boolean) {
        if (term.isNullOrEmpty()) {
            searchResultsFragment.hide()
        } else {
            searchResultsFragment.show()
        }
        query = term
        if (term.isNullOrBlank() && !force) return
        if (searchResultsFragment.isShowing) {
            searchResultsFragment.startSearch(term, force)
        }
    }

    override fun navigateToTitle(item: PageTitle, inNewTab: Boolean, position: Int) {
        val pageActivity = PageActivity()
        val historyEntry = HistoryEntry(item, HistoryEntry.SOURCE_SEARCH)
        WikipediaApp.instance.activities.startHostedActivity(
            pageActivity,
            mapOf(
                PageActivity.ARG_TITLE to item,
                PageActivity.EXTRA_HISTORYENTRY to historyEntry
            )
        )
        pageActivity.startWithIntent(
            mapOf(
                PageActivity.ARG_TITLE to item,
                PageActivity.EXTRA_HISTORYENTRY to historyEntry
            )
        )
    }
}
