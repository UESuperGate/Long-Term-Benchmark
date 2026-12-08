package org.wikipedia.bridge

import org.json.JSONObject

object JavaScriptActionHandler {
    fun prepareToScrollTo(anchor: String?, highlight: Boolean): String {
        val section = anchor?.let { JSONObject.quote(it) } ?: "null"
        return "pcs.c1.Scroll.prepareToScrollTo($section, $highlight)"
    }
}
