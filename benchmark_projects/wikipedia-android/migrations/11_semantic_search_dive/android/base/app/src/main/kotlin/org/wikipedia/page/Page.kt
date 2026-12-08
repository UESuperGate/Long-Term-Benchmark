package org.wikipedia.page

class HistoryEntry(val title: PageTitle, val source: Int) {
    companion object {
        const val SOURCE_SEARCH = 1
        const val SOURCE_INTERNAL_LINK = 2
    }
}

class Page(val title: PageTitle, val revision: Long, val isArticle: Boolean)
