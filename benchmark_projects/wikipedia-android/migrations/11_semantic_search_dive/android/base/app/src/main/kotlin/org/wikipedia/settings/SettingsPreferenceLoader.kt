package org.wikipedia.settings

internal class SettingsPreferenceLoader(private val fragment: SettingsFragment) {
    fun loadPreferences() {
        fragment.preferences = PreferencesXml.inflate()
    }
}
