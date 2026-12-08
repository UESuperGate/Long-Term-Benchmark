package org.wikipedia.settings.homefeed

enum class ForYouModuleType(
    val title: String,
    val subtitle: String
) {
    BASED_ON_INTEREST(
        title = "Based on your interests",
        subtitle = "Articles related to topics and articles you follow"
    ),
    BECAUSE_YOU_READ(
        title = "Because you read",
        subtitle = "Articles related to your reading history"
    ),
    CONTINUE_READING(
        title = "Continue reading",
        subtitle = "Articles you started reading or saved"
    );

    val key: String get() = name
}
