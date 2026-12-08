package org.wikipedia.util

import org.wikipedia.WikipediaApp

object UriUtil {
    fun visitInExternalBrowser(uri: String) {
        WikipediaApp.instance.ui.visitInExternalBrowser(uri)
    }
}
