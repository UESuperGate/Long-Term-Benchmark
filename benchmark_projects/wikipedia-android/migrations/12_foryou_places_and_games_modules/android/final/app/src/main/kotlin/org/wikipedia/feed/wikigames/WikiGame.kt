package org.wikipedia.feed.wikigames

import org.wikipedia.games.WikiGames
import org.wikipedia.games.onthisday.OnThisDay

sealed class WikiGame {
    abstract val game: WikiGames

    data class OnThisDayGame(val state: OnThisDayCardGameState) : WikiGame() {
        override val game: WikiGames get() = WikiGames.WHICH_CAME_FIRST
    }
}

sealed class OnThisDayCardGameState {
    abstract val langCode: String
    abstract val event1: OnThisDay.Event
    abstract val event2: OnThisDay.Event

    data class Preview(
        override val langCode: String,
        override val event1: OnThisDay.Event,
        override val event2: OnThisDay.Event
    ) : OnThisDayCardGameState()

    data class InProgress(
        override val langCode: String,
        val currentQuestion: Int,
        override val event1: OnThisDay.Event = OnThisDay.Event(),
        override val event2: OnThisDay.Event = OnThisDay.Event()
    ) : OnThisDayCardGameState()

    data class Completed(
        override val langCode: String,
        val score: Int,
        val totalQuestions: Int,
        val currentStreak: Int = 0,
        override val event1: OnThisDay.Event = OnThisDay.Event(),
        override val event2: OnThisDay.Event = OnThisDay.Event()
    ) : OnThisDayCardGameState()
}
