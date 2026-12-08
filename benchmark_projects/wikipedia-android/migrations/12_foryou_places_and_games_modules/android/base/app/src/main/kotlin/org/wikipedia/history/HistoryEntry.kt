package org.wikipedia.history

import org.wikipedia.page.PageTitle

data class HistoryEntry(
    val title: PageTitle,
    val source: String
) {
    companion object {
        const val SOURCE_HISTORY = "HISTORY"
        const val SOURCE_READING_LIST = "READING_LIST"
        const val SOURCE_FEED_PLACES = "FEED_PLACES"
        const val SOURCE_FEED_BASED_ON_INTEREST = "FEED_BASED_ON_INTEREST"
        const val SOURCE_FEED_BECAUSE_YOU_READ = "FEED_BECAUSE_YOU_READ"
        const val SOURCE_FEED_CONTINUE_READING = "FEED_CONTINUE_READING"
    }
}
