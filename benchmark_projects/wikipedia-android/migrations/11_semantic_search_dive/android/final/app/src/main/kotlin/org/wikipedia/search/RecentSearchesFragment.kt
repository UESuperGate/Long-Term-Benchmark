package org.wikipedia.search

class RecentSearchesFragment(private val parentFragment: SearchFragment) {
    fun onItemClick(text: String) {
        parentFragment.switchToSearch(text)
    }
}
