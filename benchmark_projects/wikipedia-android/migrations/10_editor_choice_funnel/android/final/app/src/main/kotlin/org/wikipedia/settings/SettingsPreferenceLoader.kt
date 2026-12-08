/* Port of settings/SettingsPreferenceLoader.kt (r/50610), reduced to the preferences of this slice. */
package org.wikipedia.settings

import org.wikipedia.edit.EDITOR_CHOICE_VE
import org.wikipedia.edit.showEditorChoiceDialog

internal class SettingsPreferenceLoader(private val fragment: SettingsFragment) {

    private fun findPreference(key: String): Preference = fragment.preferences.first { it.key == key }

    fun loadPreferences() {
        fragment.preferences = PreferencesXml.inflate()
        findPreference(PreferenceKeys.SYNC_READING_LISTS).summary = null
        findPreference(PreferenceKeys.EDITOR_MODE_CHOICE).let {
            val isVisualEditorEnabled = updateVisualEditorPreference(it)
            if (isVisualEditorEnabled) {
                it.onPreferenceClickListener = { prefs ->
                    showEditorChoiceDialog(isSettingsScreen = true) { editorChoice, _ ->
                        Prefs.editorModeChoice = editorChoice
                        prefs.summary = if (editorChoice == EDITOR_CHOICE_VE) "editor_select_dialog_ve_title" else "editor_select_dialog_source_title"
                    }
                    true
                }
            }
        }
        findPreference("selectedAppIcon").isVisible = false
    }

    fun updateVisualEditorPreference(visualEditorPref: Preference = findPreference(PreferenceKeys.EDITOR_MODE_CHOICE)): Boolean {
        val isVisualEditorEnabled = RemoteConfig.config.androidv1?.visualEditorEnabled ?: false
        if (!isVisualEditorEnabled) {
            visualEditorPref.isVisible = false
            return false
        }
        visualEditorPref.isVisible = true
        visualEditorPref.summary = if (Prefs.editorModeChoice == EDITOR_CHOICE_VE) "editor_select_dialog_ve_title" else "editor_select_dialog_source_title"
        return true
    }
}
