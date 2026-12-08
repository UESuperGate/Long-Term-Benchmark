package org.wikipedia.search.semantic

import org.wikipedia.WikipediaApp
import org.wikipedia.analytics.ABTest
import org.wikipedia.sdk.Instrument
import org.wikipedia.settings.Prefs
import org.wikipedia.settings.RemoteConfig

class SemanticSearchAbTest : ABTest("semantic-search-phase-2", GROUP_SIZE_2) {
    override fun getGroupName(): String {
        return when (group) {
            GROUP_2 -> "treatment"
            else -> "control"
        }
    }

    private fun isTestActive(): Boolean {
        return Prefs.semanticSearchIsTestActive || (RemoteConfig.config.androidv1?.semanticSearchEnabledv2 ?: false)
    }

    private fun isTestGroupUser(): Boolean = group != GROUP_1

    private val supportedLanguages: List<String>
        get() = RemoteConfig.config.androidv1?.semanticSearchLanguagesv2.orEmpty()

    private fun isLanguageSupported(languageCode: String?): Boolean {
        return Prefs.semanticSearchLanguageOverride || supportedLanguages.any { it.equals(languageCode, ignoreCase = true) }
    }

    fun isSemanticSearchSettingVisible(): Boolean = isTestActive() && isTestGroupUser()

    fun isSemanticSearchEligible(languageCode: String?): Boolean = isTestActive() && isLanguageSupported(languageCode)

    fun isSemanticSearchEnabled(languageCode: String?): Boolean =
        isSemanticSearchEligible(languageCode) && isTestGroupUser() && Prefs.isSemanticSearchEnabled

    fun runIfEligible(function: () -> Unit) {
        if (WikipediaApp.instance.languageState.appLanguageCodes.any { isSemanticSearchEligible(it) }) {
            function()
        }
    }

    fun setExperimentIfEligible(instrument: Instrument) {
        runIfEligible {
            instrument.setExperiment(name, getGroupName())
        }
    }
}
