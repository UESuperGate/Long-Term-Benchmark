package org.wikipedia.page

import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.HostedActivity

class PageActivity : HostedActivity, PageFragment.Callback {
    override val activityName: String = "PageActivity"
    override var isResumed: Boolean = false
        private set
    override var isFinishing: Boolean = false
        private set
    override var isChangingConfigurations: Boolean = false
        private set
    var isCabOpen: Boolean = false

    val pageFragment = PageFragment(this)

    fun startWithIntent(extras: Map<String, Any?>) {
        val title = extras[ARG_TITLE] as? PageTitle ?: return
        val entry = extras[EXTRA_HISTORYENTRY] as? HistoryEntry ?: HistoryEntry(title, HistoryEntry.SOURCE_SEARCH)
        pageFragment.loadPage(title, entry)
    }

    fun loadPage(title: PageTitle, entry: HistoryEntry) {
        pageFragment.loadPage(title, entry)
    }

    override fun onPageLoadComplete() {
        // base has no semantic search feedback scheduling
    }

    override fun onPageLoadError(title: PageTitle) {
        // base has no semantic search feedback scheduling
    }

    override fun onResume() {
        isResumed = true
    }

    override fun onPause() {
        isResumed = false
    }

    override fun onBackPressed() {
        isFinishing = true
        WikipediaApp.instance.activities.finish(this)
    }

    override fun onDestroy() {
        // base cleanup
    }

    companion object {
        const val ARG_TITLE = "title"
        const val EXTRA_HISTORYENTRY = "org.wikipedia.history.historyentry"
    }
}
