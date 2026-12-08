/* Port of page/PageTitle.kt (r/50610), reduced to main-namespace titles. */
package org.wikipedia.page

import android.net.Uri
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.util.UriUtil

class PageTitle(text: String, val wikiSite: WikiSite) {
    val text: String = text.replace(" ", "_")

    val prefixedText: String get() = text

    /** Namespace code of the title (main namespace). */
    fun namespaceCode(): Int = 0

    fun getWebApiUrl(fragment: String?): String {
        return String.format("%1\$s://%2\$s/w/index.php?title=%3\$s&%4\$s",
            wikiSite.scheme(), wikiSite.authority(), UriUtil.encodeURL(prefixedText), fragment)
    }

    override fun equals(other: Any?) = other is PageTitle && other.text == text && other.wikiSite.authority == wikiSite.authority

    override fun hashCode() = text.hashCode()

    companion object {
        fun titleForInternalLink(internalLink: String?, wiki: WikiSite): PageTitle {
            // Strip the /wiki/ from the href
            return PageTitle(UriUtil.removeInternalLinkPrefix(internalLink.orEmpty()), wiki)
        }

        fun titleForUri(uri: Uri, wiki: WikiSite): PageTitle {
            var path = uri.path
            if (!uri.fragment.isNullOrEmpty()) {
                path += "#" + uri.fragment
            }
            return titleForInternalLink(path, wiki)
        }
    }
}
