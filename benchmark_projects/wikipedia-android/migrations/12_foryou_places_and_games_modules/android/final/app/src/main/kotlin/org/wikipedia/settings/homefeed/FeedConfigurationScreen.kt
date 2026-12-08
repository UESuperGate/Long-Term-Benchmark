package org.wikipedia.settings.homefeed

enum class FeedConfigurationType {
    INTERESTS,
    LOCATION,
    READING_HISTORY,
    LANGUAGES
}

data class FeedConfigurationItem(
    val type: FeedConfigurationType,
    val title: String,
    val description: String
)

class FeedConfigurationScreen(
    private val viewModel: ModulesViewModel,
    private val onInterestsClick: () -> Unit = {},
    private val onLocationClick: () -> Unit = {},
    private val onReadingHistoryClick: () -> Unit = {},
    private val onLanguagesClick: () -> Unit = {}
) {
    val items: List<FeedConfigurationItem> get() = viewModel.feedConfigurationItems

    fun clickItem(type: FeedConfigurationType) {
        when (type) {
            FeedConfigurationType.INTERESTS -> onInterestsClick()
            FeedConfigurationType.LOCATION -> onLocationClick()
            FeedConfigurationType.READING_HISTORY -> onReadingHistoryClick()
            FeedConfigurationType.LANGUAGES -> onLanguagesClick()
        }
    }
}
