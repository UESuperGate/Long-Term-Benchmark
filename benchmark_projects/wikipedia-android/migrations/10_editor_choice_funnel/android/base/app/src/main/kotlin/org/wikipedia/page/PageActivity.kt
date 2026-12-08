/*
 * Port of page/PageActivity.kt (r/50600), reduced to view intents, tabs, and the edit-section request and result.
 * Activity results come back through the ActivityHost leaf.
 */
package org.wikipedia.page

import android.content.Intent
import org.wikipedia.Constants.InvokeSource
import org.wikipedia.WikipediaApp
import org.wikipedia.analytics.testkitchen.TestKitchenAdapter
import org.wikipedia.dataclient.Service
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.edit.EditHandler
import org.wikipedia.edit.EditSectionActivity
import org.wikipedia.sdk.HostedActivity
import org.wikipedia.util.FeedbackUtil
import org.wikipedia.util.UriUtil

class PageActivity : HostedActivity, PageFragment.Callback {
    override val activityName = "PageActivity"

    private val app get() = WikipediaApp.instance
    val tabs = mutableListOf<PageFragment>()
    private var currentTab = -1
    var isDestroyed = false
        private set

    val pageFragment: PageFragment
        get() {
            if (currentTab < 0) {
                tabs += PageFragment(this)
                currentTab = 0
            }
            return tabs[currentTab]
        }

    private fun onEditSectionResult(resultCode: Int) {
        if (resultCode == EditHandler.RESULT_REFRESH_PAGE) {
            FeedbackUtil.showMessage("edit_saved_successfully")

            // and reload the page...
            pageFragment.model.title?.let { title ->
                pageFragment.model.curEntry?.let { entry ->
                    pageFragment.loadPage(title, entry, isRefresh = true)
                }
            }
        }
    }

    fun onNewIntent(intent: Intent) {
        handleIntent(intent)
    }

    private fun handleIntent(intent: Intent) {
        if (Intent.ACTION_VIEW == intent.action && intent.data != null) {
            TestKitchenAdapter.client.getInstrument("apps-open")
                .submitInteraction(action = "app_open", actionSource = "external_link")
            var uri = intent.data!!
            if (uri.scheme != null && uri.scheme == "http") {
                // For external links, ensure that they're using https.
                uri = uri.buildUpon().scheme(WikiSite.DEFAULT_SCHEME).build()
            }
            if (!Service.isWikimediaAuthority(uri.authority)) {
                UriUtil.visitInExternalBrowser(uri.toString())
                finish()
                return
            }
            val wiki = WikiSite(uri.authority!!)
            val title = PageTitle.titleForUri(uri, wiki)
            val historyEntry = HistoryEntry(title, HistoryEntry.SOURCE_EXTERNAL_LINK)
            loadPage(title, historyEntry, TabPosition.NEW_TAB_FOREGROUND)
        }
    }

    fun loadPage(title: PageTitle, entry: HistoryEntry, position: TabPosition) {
        if (position == TabPosition.NEW_TAB_FOREGROUND && currentTab >= 0 && pageFragment.title != null) {
            tabs += PageFragment(this)
            currentTab = tabs.size - 1
        }
        pageFragment.loadPage(title, entry)
    }

    override fun onPageRequestEditSection(sectionId: Int, sectionAnchor: String?, title: PageTitle, highlightText: String?) {
        val extras = EditSectionActivity.newIntent(sectionId, sectionAnchor, title, InvokeSource.PAGE_ACTIVITY, highlightText)
        val activity = EditSectionActivity(extras, title.wikiSite)
        app.activities.startActivityForResult(activity, extras) { resultCode, _ -> onEditSectionResult(resultCode) }
        activity.onCreate(savedInstanceState = null)
    }

    override fun onBackPressed() {
        finish()
    }

    private fun finish() {
        isDestroyed = true
        app.activities.finish(this, 0, emptyMap())
    }
}
