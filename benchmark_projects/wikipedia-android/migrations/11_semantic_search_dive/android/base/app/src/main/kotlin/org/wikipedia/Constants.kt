package org.wikipedia

object Constants {
    const val INTENT_EXTRA_INVOKE_SOURCE = "invokeSource"

    enum class InvokeSource(val value: String) {
        SEARCH("search"),
        FEED_BAR("feed_bar"),
        PLACES("places"),
        VOICE("voice"),
        INTENT_SHARE("intent_share"),
        INTENT_PROCESS_TEXT("intent_process_text"),
        INTENT_UNKNOWN("intent_unknown"),
        PAGE_ACTIVITY("page_activity");

        companion object {
            fun fromValue(value: String?): InvokeSource {
                return entries.firstOrNull { it.value == value || it.name.equals(value, ignoreCase = true) } ?: SEARCH
            }
        }
    }
}
