package org.wikipedia.feed

import org.wikipedia.Constants
import org.wikipedia.WikipediaApp
import org.wikipedia.analytics.testkitchen.TestKitchenAdapter
import org.wikipedia.feed.model.Card
import org.wikipedia.feed.model.ForYouCard
import org.wikipedia.feed.model.GamesModulePromptCard
import org.wikipedia.feed.model.PlacesOfInterestLocationPromptCard
import org.wikipedia.feed.model.WikiGameCard
import org.wikipedia.feed.wikigames.OnThisDayCardGameState
import org.wikipedia.feed.wikigames.WikiGame
import org.wikipedia.games.db.DailyGameHistory
import org.wikipedia.history.HistoryEntry
import org.wikipedia.sdk.Cancellable
import org.wikipedia.util.FeedbackUtil

class HomeFragment(val viewModel: HomeViewModel = HomeViewModel()) {
    private val instrument = WikipediaApp.instance.testKitchenClient.getInstrument("apps-feed")
    private val cardImpressions = mutableSetOf<String>()
    private var observer: Cancellable? = null
    private var isResumed: Boolean = false

    fun onStart() {
        isResumed = true
        observer = viewModel.observe { renderState(viewModel.forYouState) }
    }

    fun onResume() {
        isResumed = true
        renderState(viewModel.forYouState)
    }

    fun onPause() {
        isResumed = false
    }

    private fun renderState(state: ForYouContentState) {
        if (!isResumed || viewModel.selectedTab != HomeTab.FOR_YOU || state.isInitialLoading) return
        state.modules.forEachIndexed { index, module ->
            when (module) {
                is ForYouModule.PlacesOfInterest -> {
                    if (module.isLoading) return@forEachIndexed
                    if (!module.hasLocationPermission) {
                        onCardImpression(PlacesOfInterestLocationPromptCard(), index)
                    } else {
                        module.cards.firstOrNull()?.let { onCardImpression(it, index) }
                    }
                }
                is ForYouModule.Games -> {
                    if (module.isLoading) return@forEachIndexed
                    val firstCard = module.cards.firstOrNull()
                    if (firstCard is WikiGameCard) {
                        onCardImpression(firstCard, index)
                    }
                }
                else -> {
                    module.cards.firstOrNull()?.let { onCardImpression(it, index) }
                }
            }
        }
    }

    fun onCardImpression(card: Card, index: Int) {
        if (cardImpressions.add(card.hideKey)) {
            instrument.submitInteraction(
                action = "impression",
                actionSource = card.javaClass.simpleName,
                actionContext = mapOf("card_index" to index)
            )
        }
    }

    fun selectLanguage(langCode: String) {
        instrument.submitInteraction(
            action = "click",
            actionSource = "language_menu",
            elementId = "language_change",
            actionContext = mapOf(
                "selected_tab" to viewModel.selectedTab.name,
                "language_code" to langCode
            )
        )
        viewModel.updateLanguage(langCode)
    }

    fun onPlacesTeaserClick() {
        instrument.submitInteraction(
            action = "click",
            actionSource = PlacesOfInterestLocationPromptCard::class.java.simpleName,
            elementId = "go_to_places"
        )
        WikipediaApp.instance.activities.startActivity("PlacesActivity")
    }

    fun onPageClick(card: Card, historyEntry: HistoryEntry) {
        instrument.submitInteraction(
            action = "click",
            actionSource = card.javaClass.simpleName,
            elementId = "article_open",
            pageData = TestKitchenAdapter.getPageData(historyEntry.title)
        )
        WikipediaApp.instance.activities.startActivity(
            "PageActivity",
            mapOf(
                "title" to historyEntry.title.text,
                "language" to historyEntry.title.wikiSite.languageCode,
                "source" to historyEntry.source
            )
        )
    }

    fun onGameActionClick(wikiGame: WikiGame) {
        when (wikiGame) {
            is WikiGame.OnThisDayGame -> {
                val gameStatus = when (wikiGame.state) {
                    is OnThisDayCardGameState.Completed -> DailyGameHistory.GAME_COMPLETED
                    is OnThisDayCardGameState.InProgress,
                    is OnThisDayCardGameState.Preview -> DailyGameHistory.GAME_IN_PROGRESS
                }
                val elementId = when (wikiGame.state) {
                    is OnThisDayCardGameState.Preview -> "play_click"
                    is OnThisDayCardGameState.InProgress -> "continue_click"
                    is OnThisDayCardGameState.Completed -> "review_click"
                }
                instrument.submitInteraction(
                    action = "click",
                    actionSource = WikiGameCard::class.java.simpleName,
                    elementId = elementId,
                    actionContext = mapOf("game" to wikiGame.game.name)
                )
                WikipediaApp.instance.activities.startActivity(
                    "OnThisDayGameActivity",
                    mapOf(
                        "invokeSource" to Constants.InvokeSource.FEED.value,
                        "language" to viewModel.wikiSite.languageCode,
                        "gameStatus" to gameStatus
                    )
                )
            }
        }
    }

    fun onGoToGamesHubClick() {
        instrument.submitInteraction(
            action = "click",
            actionSource = GamesModulePromptCard::class.java.simpleName,
            elementId = "go_to_games_hub"
        )
        WikipediaApp.instance.activities.startActivity("GamesHubActivity")
    }

    fun onHideForYouCard(card: ForYouCard) {
        instrument.submitInteraction(
            action = "click",
            actionSource = card.javaClass.simpleName,
            actionSubtype = "feed_overflow",
            elementId = "card_hide"
        )
        viewModel.hideForYouCard(card)
        FeedbackUtil.makeSnackbar("menu_feed_card_dismissed")
            .setAction("explore_feed_header_overflow_hide_module_message_action") {
                instrument.submitInteraction(
                    action = "click",
                    actionSource = card.javaClass.simpleName,
                    actionSubtype = "feed_overflow",
                    elementId = "undo_card_hide"
                )
                viewModel.restoreForYouCard(card)
            }
            .show()
    }

    fun onHideModule(moduleKey: String) {
        instrument.submitInteraction(
            action = "click",
            actionSource = moduleKey,
            actionSubtype = "feed_overflow",
            elementId = "module_hide"
        )
        viewModel.hideModule(moduleKey)
        FeedbackUtil.makeSnackbar("explore_feed_header_overflow_hide_module_message")
            .setAction("explore_feed_header_overflow_hide_module_message_action") {
                instrument.submitInteraction(
                    action = "click",
                    actionSource = moduleKey,
                    actionSubtype = "feed_overflow",
                    elementId = "undo_module_hide"
                )
                viewModel.restoreModule(moduleKey)
            }
            .show()
    }

    fun onDestroy() {
        observer?.cancel()
        viewModel.cleanup()
    }
}
