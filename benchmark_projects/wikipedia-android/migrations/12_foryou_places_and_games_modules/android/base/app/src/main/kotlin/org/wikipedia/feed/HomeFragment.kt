package org.wikipedia.feed

import org.wikipedia.WikipediaApp
import org.wikipedia.analytics.testkitchen.TestKitchenAdapter
import org.wikipedia.feed.model.Card
import org.wikipedia.feed.model.ForYouCard
import org.wikipedia.history.HistoryEntry
import org.wikipedia.sdk.Cancellable
import org.wikipedia.util.FeedbackUtil

class HomeFragment(val viewModel: HomeViewModel = HomeViewModel()) {
    private val instrument = WikipediaApp.instance.testKitchenClient.getInstrument("apps-feed")
    private val cardImpressions = mutableSetOf<String>()
    private var observer: Cancellable? = null

    fun onStart() {
        observer = viewModel.observe { renderState(viewModel.forYouState) }
    }

    private fun renderState(state: ForYouContentState) {
        if (viewModel.selectedTab != HomeTab.FOR_YOU || state.isInitialLoading) return
        state.modules.forEachIndexed { index, module ->
            val firstCard = module.cards.firstOrNull()
            if (firstCard != null) {
                onCardImpression(firstCard, index)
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
