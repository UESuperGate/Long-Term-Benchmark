package org.wikipedia.search

class RecentSearchesFragment(private val parentFragment: SearchFragment) {
    fun onItemClick(text: String) {
        parentFragment.activity.instrument?.submitInteraction(
            "click",
            elementId = "recent_search",
            actionContext = mapOf("query" to text)
        )
        parentFragment.switchToSearch(text)
    }
}
