package org.wikipedia.settings

import org.wikipedia.analytics.testkitchen.TestKitchenAdapter
import org.wikipedia.search.semantic.SemanticSearchAbTest

internal class SettingsPreferenceLoader(private val fragment: SettingsFragment) {
    private fun findPreference(key: String): Preference = fragment.preferences.first { it.key == key }

    fun loadPreferences() {
        fragment.preferences = PreferencesXml.inflate()
        updateSemanticSearchPreference()
    }

    fun updateSemanticSearchPreference() {
        val semanticSearchPref = findPreference(PreferenceKeys.SEMANTIC_SEARCH_SETTINGS_CATEGORY)
        semanticSearchPref.isVisible = SemanticSearchAbTest().isSemanticSearchSettingVisible()
        val enabledPref = findPreference(PreferenceKeys.SEMANTIC_SEARCH_ENABLED)
        enabledPref.isVisible = semanticSearchPref.isVisible
        enabledPref.isChecked = Prefs.isSemanticSearchEnabled
        enabledPref.onPreferenceChangeListener = { _, newValue ->
            val isEnable = newValue as Boolean
            val semanticSearchAbTest = SemanticSearchAbTest()
            semanticSearchAbTest.runIfEligible {
                val experiment = TestKitchenAdapter.client.getInstrument("apps-search")
                    .setExperiment(semanticSearchAbTest.name, semanticSearchAbTest.getGroupName())
                experiment.submitInteraction(
                    action = if (isEnable) "enable" else "disable",
                    actionSource = "settings",
                    actionSubtype = "semantic_search"
                )
            }
            true
        }
    }
}
