package org.wikipedia.bridge

import org.json.JSONObject

object JavaScriptActionHandler {
    fun prepareToScrollTo(anchor: String?, highlight: Boolean): String {
        val section = anchor?.let { JSONObject.quote(it) } ?: "null"
        return "pcs.c1.Scroll.prepareToScrollTo($section, $highlight)"
    }

    fun jumpToHighlightOrSection(headingId: String?, highlightText: String?, scroll: Boolean = true): String {
        val highlight = highlightText?.let { JSONObject.quote(it) } ?: "null"
        val section = headingId?.let { JSONObject.quote(it) } ?: "null"
        return "pcs.c1.Highlight.jumpToHighlightOrSection($highlight, $section, { scroll: $scroll })"
    }

    fun clearHighlight(): String {
        return "pcs.c1.Highlight.clearHighlight()"
    }
}
