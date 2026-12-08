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
    val sidePanelHandler = SidePanelHandler()
    val executedJsCommands = mutableListOf<String>()

    fun loadPage(title: PageTitle, entry: HistoryEntry) {
        if (this.title == title && page != null) {
            if (!title.fragment.isNullOrEmpty()) {
                scrollToSection(title.fragment!!)
            }
            return
        }
        this.title = title
        this.page = null
        this.isLoading = true
        WikipediaApp.instance.service.getPage(title.wikiSite.languageCode, title.prefixedText) { result ->
            this.isLoading = false
            result.onSuccess { response ->
                this.page = Page(title, response.revision, response.isArticle)
                if (!title.fragment.isNullOrEmpty()) {
                    scrollToSection(title.fragment!!)
                }
                callback.onPageLoadComplete()
            }.onFailure {
                callback.onPageLoadError(title)
            }
        }
    }

    fun scrollToSection(sectionAnchor: String) {
        executedJsCommands += JavaScriptActionHandler.prepareToScrollTo(sectionAnchor, false)
    }
}
