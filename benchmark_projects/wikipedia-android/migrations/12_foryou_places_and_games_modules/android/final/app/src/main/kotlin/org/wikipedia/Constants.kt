package org.wikipedia

object Constants {
    const val SUGGESTION_REQUEST_ITEMS = 4
    const val PLACES_ARTICLES_REQUEST_LIMIT = 10
    const val PLACES_SEARCH_RADIUS_METERS = 10000

    enum class InvokeSource(val value: String) {
        FEED("FEED"),
        PLACES("PLACES"),
        GAME("GAME")
    }
}
