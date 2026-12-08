/* Stand-in for androidx.preference: the preferences of res/xml/preferences.xml (r/50610) shown by the settings screen. */
package org.wikipedia.settings

class Preference(val key: String, val title: String) {
    var isVisible = true
    var summary: String? = null
    var onPreferenceClickListener: ((Preference) -> Boolean)? = null

    fun performClick() {
        onPreferenceClickListener?.invoke(this)
    }
}

object PreferencesXml {
    /** The general preferences, in screen order. */
    fun inflate(): List<Preference> = listOf(
        Preference(PreferenceKeys.SYNC_READING_LISTS, "preference_title_sync_reading_lists_from_account"),
        Preference("appThemeChooser", "preference_title_app_theme"),
        Preference(PreferenceKeys.EDITOR_MODE_CHOICE, "editor_select_title_settings_screen"),
        Preference("selectedAppIcon", "settings_app_icon_title")
    )
}
