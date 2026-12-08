package org.wikipedia.util

object StringUtil {
    fun fromHtml(source: String?): String {
        if (source.isNullOrEmpty()) return ""
        return source
            .replace(Regex("<[^>]+>"), "")
            .replace("&amp;", "&")
            .replace("&lt;", "<")
            .replace("&gt;", ">")
            .replace("&quot;", "\"")
            .replace("&#39;", "'")
            .replace("&#039;", "'")
    }

    fun extractStringFromStyle(style: String, snippet: String?): String? {
        val searchString = Regex("""<span\s+class=["']$style["']\s*>(.*?)</span>""", RegexOption.DOT_MATCHES_ALL)
            .find(snippet.orEmpty())
            ?.groupValues
            ?.getOrNull(1)
            ?: return null
        return fromHtml(searchString)
    }
}
