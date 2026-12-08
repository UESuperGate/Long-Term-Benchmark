/* Port of settings/SettingsFragment.kt (r/50600), reduced to creating and resuming the preferences. */
package org.wikipedia.settings

class SettingsFragment {
    var preferences: List<Preference> = emptyList()
    private val preferenceLoader = SettingsPreferenceLoader(this)

    fun onCreate() {
        preferenceLoader.loadPreferences()
    }

    fun onResume() {
    }

    fun findPreference(key: String): Preference? = preferences.firstOrNull { it.key == key }
}
