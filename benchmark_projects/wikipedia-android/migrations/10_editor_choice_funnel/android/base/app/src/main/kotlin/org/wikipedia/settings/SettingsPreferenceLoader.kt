/* Port of settings/SettingsPreferenceLoader.kt (r/50600), reduced to the preferences of this slice. */
package org.wikipedia.settings

internal class SettingsPreferenceLoader(private val fragment: SettingsFragment) {

    private fun findPreference(key: String): Preference = fragment.preferences.first { it.key == key }

    fun loadPreferences() {
        fragment.preferences = PreferencesXml.inflate()
        findPreference(PreferenceKeys.SYNC_READING_LISTS).summary = null
        findPreference("selectedAppIcon").isVisible = false
    }
}
