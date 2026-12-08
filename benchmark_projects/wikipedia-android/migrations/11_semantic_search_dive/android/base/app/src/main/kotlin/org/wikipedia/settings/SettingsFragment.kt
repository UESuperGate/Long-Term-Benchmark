package org.wikipedia.settings

class SettingsFragment {
    var preferences: List<Preference> = emptyList()
    private val preferenceLoader = SettingsPreferenceLoader(this)

    fun onCreate() {
        preferenceLoader.loadPreferences()
    }

    fun onResume() {
        // base has no semantic search preference updates
    }

    fun findPreference(key: String): Preference? = preferences.firstOrNull { it.key == key }
}
