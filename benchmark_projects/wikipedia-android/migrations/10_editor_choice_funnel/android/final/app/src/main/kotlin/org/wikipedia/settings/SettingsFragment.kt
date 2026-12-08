/* Port of settings/SettingsFragment.kt (r/50610), reduced to creating and resuming the preferences. */
package org.wikipedia.settings

class SettingsFragment {
    var preferences: List<Preference> = emptyList()
    private val preferenceLoader = SettingsPreferenceLoader(this)

    fun onCreate() {
        preferenceLoader.loadPreferences()
    }

    fun onResume() {
        preferenceLoader.updateVisualEditorPreference()
    }

    fun findPreference(key: String): Preference? = preferences.firstOrNull { it.key == key }
}
