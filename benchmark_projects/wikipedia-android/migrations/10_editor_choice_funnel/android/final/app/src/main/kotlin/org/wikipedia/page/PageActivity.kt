/*
 * Port of page/PageActivity.kt (r/50610), reduced to view intents, tabs, and the edit-section request and result.
 * Activity results come back through the ActivityHost leaf.
 */
package org.wikipedia.page

import android.content.Intent
import org.wikipedia.Constants.InvokeSource
import org.wikipedia.WikipediaApp
import org.wikipedia.analytics.testkitchen.TestKitchenAdapter
import org.wikipedia.dataclient.Service
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.edit.EDITOR_CHOICE_VE
import org.wikipedia.edit.EditHandler
import org.wikipedia.edit.EditSectionActivity
import org.wikipedia.edit.EditSectionViewModel
import org.wikipedia.edit.showEditorChoiceDialog
import org.wikipedia.sdk.HostedActivity
import org.wikipedia.settings.Prefs
import org.wikipedia.settings.RemoteConfig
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
            pageFragment.refreshPage()
        }
    }

    fun onNewIntent(intent: Intent) {
        handleIntent(intent)
    }

    private fun handleIntent(intent: Intent) {
        if (Intent.ACTION_VIEW == intent.action && intent.data != null) {
            var uri = intent.data!!

            // Push back if the user is still in the Visual Editor flow.
            uri.getQueryParameter("veaction")?.let {
                if (it == "edit") {
                    val title = PageTitle.titleForUri(uri, WikiSite(uri.authority.orEmpty()))
                    val sectionId = uri.getQueryParameter("section")?.toIntOrNull() ?: 0
                    // If the link is a VisualEditor edit link, then we should open it in an external browser.
                    openVisualEditorInExternalBrowser(title, sectionId)
                    return
                }
            }

            TestKitchenAdapter.client.getInstrument("apps-open")
                .submitInteraction(action = "app_open", actionSource = "external_link")

            if (uri.scheme == "wikipedia") {
                uri = uri.buildUpon().scheme(WikiSite.DEFAULT_SCHEME).build()
                uri.getQueryParameter("saved")?.let {
                    if (it == "true") {
                        val revision = uri.getQueryParameter("revision")?.toLongOrNull()
                        if (revision != null && pageFragment.title != null) {
                            val fragment = pageFragment
                            EditSectionViewModel.retryUntilNewRevision(fragment.title!!, revision) { result ->
                                result.onSuccess {
                                    pageFragment.refreshPage()
                                    FeedbackUtil.showMessage("edit_saved_successfully")
                                }
                            }
                        } else {
                            app.mainScheduler.post {
                                if (!isDestroyed) {
                                    FeedbackUtil.showMessage("edit_saved_successfully")
                                }
                            }
                        }
                    }
                }
            }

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
        val isVisualEditorEnabled = RemoteConfig.config.androidv1?.visualEditorEnabled ?: false
        val launchEditor = {
            if (Prefs.editorModeChoice == EDITOR_CHOICE_VE && isVisualEditorEnabled) {
                openVisualEditorInExternalBrowser(title, sectionId)
            } else {
                val extras = EditSectionActivity.newIntent(sectionId, sectionAnchor, title, InvokeSource.PAGE_ACTIVITY, highlightText)
                val activity = EditSectionActivity(extras, title.wikiSite)
                app.activities.startActivityForResult(activity, extras) { resultCode, _ -> onEditSectionResult(resultCode) }
                activity.onCreate(savedInstanceState = null)
            }
        }
        if (Prefs.editorModeChoiceShowDialog && isVisualEditorEnabled) {
            showEditorChoiceDialog(isSettingsScreen = false) { editorChoice, dontShowAgain ->
                Prefs.editorModeChoice = editorChoice
                Prefs.editorModeChoiceShowDialog = !dontShowAgain
                launchEditor()
            }
        } else {
            launchEditor()
        }
    }

    private fun openVisualEditorInExternalBrowser(title: PageTitle, sectionId: Int) {
        val appInstallId = app.appInstallID
        UriUtil.visitInExternalBrowser(title.getWebApiUrl("veaction=edit&section=$sectionId&returntoapp=1&appinstallid=$appInstallId"))
    }

    override fun onBackPressed() {
        finish()
    }

    private fun finish() {
        isDestroyed = true
        app.activities.finish(this, 0, emptyMap())
    }
}
