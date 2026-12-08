/*
 * Port of page/PageFragment.kt and PageFragmentLoadState.kt (r/50610), reduced to page loading, the edit pencils and the
 * edit funnel. The WebView/JavaScript bridge is replaced by [onBridgeMessage].
 */
package org.wikipedia.page

import org.json.JSONObject
import org.wikipedia.WikipediaApp
import org.wikipedia.analytics.eventplatform.EditAttemptStepEvent
import org.wikipedia.edit.EditHandler

class PageViewModel {
    var title: PageTitle? = null
    var page: Page? = null
    var curEntry: HistoryEntry? = null
}

class PageFragment(private val callback: Callback) {
    interface Callback {
        fun onPageRequestEditSection(sectionId: Int, sectionAnchor: String?, title: PageTitle, highlightText: String?)
    }

    val model = PageViewModel()
    private val editHandler = EditHandler(this)
    private var editCount = 0

    /** CommunicationBridge.isLoading: a page is being loaded. */
    var isLoading = false
        private set
    var loadError: String? = null
        private set

    val title: PageTitle? get() = model.title
    val page: Page? get() = model.page

    fun loadPage(title: PageTitle, entry: HistoryEntry, isRefresh: Boolean = false) {
        model.title = title
        model.curEntry = entry
        if (!isRefresh) {
            model.page = null
        }
        isLoading = true
        loadError = null
        WikipediaApp.instance.service.getPage(title.prefixedText) { result ->
            if (model.title != title) {
                return@getPage
            }
            isLoading = false
            result.onFailure { loadError = it.message }
            result.onSuccess { response ->
                val page = Page(PageTitle(response.title, title.wikiSite), response.revision, response.sections,
                    response.isArticle, response.descriptionEditable)
                model.page = page
                editHandler.setPage(page)
                val editCount = response.userEditCount ?: 0
                onPageMetadataLoaded(editCount = editCount)
            }
        }
    }

    fun onPageMetadataLoaded(redirectedFrom: String? = null, editCount: Int = -1) {
        this.editCount = editCount
    }

    fun refreshPage() {
        if (isLoading) {
            return
        }
        model.title?.let { title ->
            model.curEntry?.let { entry ->
                loadPage(title, entry, isRefresh = true)
            }
        }
    }

    /** A message from the page's JavaScript (`edit_section`, `add_title_description`). */
    fun onBridgeMessage(messageType: String, payload: JSONObject?) {
        editHandler.onMessage(messageType, payload)
    }

    fun onRequestEditSection(sectionId: Int, sectionAnchor: String?, title: PageTitle, highlightText: String?) {
        callback.onPageRequestEditSection(sectionId, sectionAnchor, title, highlightText)
    }

    /** The "Edit article" item of the page actions. */
    fun editArticle() {
        editHandler.startEditingArticle()
    }

    fun verifyBeforeEditingDescription(text: String?, invokeSource: String) {
        page?.let {
            WikipediaApp.instance.activities.startActivity("DescriptionEditActivity",
                mapOf("title" to it.title.prefixedText, "invokeSource" to invokeSource, "text" to text))
        }
    }

    fun dismissEditHandlerMenu(title: PageTitle?) {
        title?.let {
            EditAttemptStepEvent.logAbort(pageTitle = it, editCount = this.editCount)
        }
    }
}
