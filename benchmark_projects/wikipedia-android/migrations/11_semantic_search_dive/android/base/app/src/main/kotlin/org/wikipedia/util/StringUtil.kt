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
}
