package org.wikipedia.feed.wikigames

import org.wikipedia.feed.model.GamesModulePromptCard
import org.wikipedia.feed.model.WikiGameCard

object GamesModule {
    const val PROMPT_TITLE = "Want to play more games?"
    const val PROMPT_SUBTITLE = "Go to the games hub"
    const val PROMPT_BUTTON_TEXT = "Games hub"

    fun buttonText(state: OnThisDayCardGameState): String = when (state) {
        is OnThisDayCardGameState.Preview -> "Play today's game"
        is OnThisDayCardGameState.InProgress -> "Continue today's game"
        is OnThisDayCardGameState.Completed -> "Review results"
    }

    fun stateKey(state: OnThisDayCardGameState): String = when (state) {
        is OnThisDayCardGameState.Preview -> "preview"
        is OnThisDayCardGameState.InProgress -> "in_progress"
        is OnThisDayCardGameState.Completed -> "completed"
    }

    fun clickGameEventCard(
        card: WikiGameCard,
        @Suppress("UNUSED_PARAMETER") eventIndex: Int,
        onActionClick: (WikiGame) -> Unit
    ) {
        onActionClick(card.wikiGame)
    }

    fun clickActionButton(card: WikiGameCard, onActionClick: (WikiGame) -> Unit) {
        onActionClick(card.wikiGame)
    }

    fun clickPromptButton(
        @Suppress("UNUSED_PARAMETER") card: GamesModulePromptCard,
        onGoToGamesHubClick: () -> Unit
    ) {
        onGoToGamesHubClick()
    }
}
