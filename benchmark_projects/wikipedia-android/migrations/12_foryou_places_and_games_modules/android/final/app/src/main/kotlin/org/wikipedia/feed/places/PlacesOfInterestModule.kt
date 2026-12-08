package org.wikipedia.feed.places

import org.wikipedia.feed.model.PlacesOfInterestCard
import org.wikipedia.history.HistoryEntry

object PlacesOfInterestLocationPromptModule {
    const val TITLE = "Stories from places you love"
    const val DESCRIPTION = "Articles will appear based on your last viewed place. Visit the Places tab and select a location."
    const val BUTTON_TEXT = "Go to Places"
}

object PlacesOfInterestArticlesModule {
    fun footerText(card: PlacesOfInterestCard): String =
        "${card.distance} • Based on your location in Places"

    fun historyEntry(card: PlacesOfInterestCard): HistoryEntry =
        HistoryEntry(card.title, HistoryEntry.SOURCE_FEED_PLACES)
}
