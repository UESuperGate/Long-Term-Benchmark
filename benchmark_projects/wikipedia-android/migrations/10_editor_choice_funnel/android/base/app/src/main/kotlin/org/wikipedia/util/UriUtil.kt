/* Port of util/UriUtil.kt (r/50610). */
package org.wikipedia.util

import java.net.URLEncoder
import org.wikipedia.WikipediaApp

object UriUtil {
    fun encodeURL(url: String): String {
        // Before returning, explicitly convert plus signs to encoded spaces, since URLEncoder does that for some reason.
        return URLEncoder.encode(url, "UTF-8").replace("+", "%20")
    }

    fun removeInternalLinkPrefix(link: String): String {
        return link.replaceFirst("/wiki/|/zh.*?/".toRegex(), "")
    }

    fun visitInExternalBrowser(uri: String) {
        WikipediaApp.instance.ui.visitInExternalBrowser(uri)
    }
}
