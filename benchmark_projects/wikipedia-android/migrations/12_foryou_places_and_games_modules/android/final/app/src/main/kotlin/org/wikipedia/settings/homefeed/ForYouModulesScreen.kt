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
    ),
    PLACES_OF_INTEREST(
        title = "Places of interest",
        subtitle = "Articles nearby your last location in Places"
    ),
    GAMES(
        title = "Games",
        subtitle = "Daily games based on Wikipedia content"
    );

    val key: String get() = name
}
