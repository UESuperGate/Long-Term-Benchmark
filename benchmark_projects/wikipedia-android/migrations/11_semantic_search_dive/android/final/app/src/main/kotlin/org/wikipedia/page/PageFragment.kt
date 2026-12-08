package org.wikipedia.page

import org.wikipedia.WikipediaApp
import org.wikipedia.bridge.JavaScriptActionHandler

class SidePanelHandler {
    var isVisible: Boolean = false
}

class PageFragment(private val callback: Callback) {
    interface Callback {
        fun onPageLoadComplete()
        fun onPageLoadError(title: PageTitle)
    }

    var title: PageTitle? = null
        private set
    var page: Page? = null
        private set
    var isLoading: Boolean = false
        private set
    var pendingHighlightText: String? = null
    val sidePanelHandler = SidePanelHandler()
    val executedJsCommands = mutableListOf<String>()

    fun loadPage(title: PageTitle, entry: HistoryEntry, highlightText: String? = null) {
        if (this.title == title) {
            if (page == null) {
                if (!highlightText.isNullOrEmpty()) {
                    pendingHighlightText = highlightText
                }
                return
            } else {
                this.title?.fragment = title.fragment
                pendingHighlightText = highlightText
                jumpToHighlightOrSection(title.fragment, highlightText)
                return
            }
        }
        this.title = title
        this.pendingHighlightText = highlightText
        this.page = null
        this.isLoading = true
        WikipediaApp.instance.service.getPage(title.wikiSite.languageCode, title.prefixedText) { result ->
            this.isLoading = false
            result.onSuccess { response ->
                this.page = Page(title, response.revision, response.isArticle)
                if (!title.fragment.isNullOrEmpty() || !pendingHighlightText.isNullOrEmpty()) {
                    jumpToHighlightOrSection(title.fragment, pendingHighlightText)
                    pendingHighlightText = null
                }
                callback.onPageLoadComplete()
            }.onFailure {
                callback.onPageLoadError(title)
            }
        }
    }

    fun scrollToSection(sectionAnchor: String) {
        executedJsCommands += JavaScriptActionHandler.clearHighlight()
        executedJsCommands += JavaScriptActionHandler.prepareToScrollTo(sectionAnchor, false)
    }

    private fun jumpToHighlightOrSection(sectionAnchor: String?, highlightText: String?) {
        if (!highlightText.isNullOrEmpty()) {
            executedJsCommands += JavaScriptActionHandler.jumpToHighlightOrSection(sectionAnchor, highlightText)
        } else if (!sectionAnchor.isNullOrEmpty()) {
            scrollToSection(sectionAnchor)
        }
    }
}
