package org.wikipedia.settings

class SettingsFragment {
    var preferences: List<Preference> = emptyList()
    private val preferenceLoader = SettingsPreferenceLoader(this)

    fun onCreate() {
        preferenceLoader.loadPreferences()
    }

    fun onResume() {
        preferenceLoader.updateSemanticSearchPreference()
    }

    fun findPreference(key: String): Preference? = preferences.firstOrNull { it.key == key }
}
