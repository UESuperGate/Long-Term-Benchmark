package org.wikipedia.settings.homefeed

import org.wikipedia.database.AppDatabase
import org.wikipedia.settings.SettingsRepository

class ModulesViewModel {
    val hiddenModules: Set<String>
        get() = SettingsRepository.currentHiddenModules

    val feedConfigurationItems: List<FeedConfigurationItem>
        get() {
            val hasTopics = AppDatabase.instance.topicInterestDao().hasAnyTopics()
            return listOf(
                FeedConfigurationItem(
                    type = FeedConfigurationType.INTERESTS,
                    title = "Your interests",
                    description = if (hasTopics) "Manage topics and articles" else "Add interests"
                ),
                FeedConfigurationItem(
                    type = FeedConfigurationType.LOCATION,
                    title = "Your location",
                    description = "Update your location in Places to see articles nearby"
                ),
                FeedConfigurationItem(
                    type = FeedConfigurationType.READING_HISTORY,
                    title = "Reading history",
                    description = "Manage your reading history"
                ),
                FeedConfigurationItem(
                    type = FeedConfigurationType.LANGUAGES,
                    title = "Languages",
                    description = "Manage feed languages"
                )
            )
        }

    fun toggleModuleVisibility(moduleKey: String, isVisible: Boolean) {
        if (isVisible) {
            SettingsRepository.removeHiddenModule(moduleKey)
        } else {
            SettingsRepository.addHiddenModule(moduleKey)
        }
    }
}
