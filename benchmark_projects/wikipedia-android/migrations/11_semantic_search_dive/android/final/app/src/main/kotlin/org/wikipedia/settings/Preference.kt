package org.wikipedia.settings

open class Preference(val key: String, var isVisible: Boolean = true, var summary: String? = null) {
    var onPreferenceClickListener: ((Preference) -> Boolean)? = null
    var onPreferenceChangeListener: ((Preference, Any) -> Boolean)? = null
    var isChecked: Boolean = false

    fun performClick(): Boolean = onPreferenceClickListener?.invoke(this) ?: false
}

class SwitchPreference(key: String, defaultValue: Boolean = false) : Preference(key) {
    init {
        isChecked = defaultValue
    }

    fun setCheckedValue(newValue: Boolean) {
        val allowed = onPreferenceChangeListener?.invoke(this, newValue) ?: true
        if (allowed) {
            isChecked = newValue
            PrefsIoUtil.setBoolean(key, newValue)
        }
    }
}

object PreferencesXml {
    fun inflate(): List<Preference> = listOf(
        Preference(PreferenceKeys.SEMANTIC_SEARCH_SETTINGS_CATEGORY),
        SwitchPreference(PreferenceKeys.SEMANTIC_SEARCH_ENABLED, defaultValue = true),
        Preference(PreferenceKeys.SYNC_READING_LISTS)
    )
}
