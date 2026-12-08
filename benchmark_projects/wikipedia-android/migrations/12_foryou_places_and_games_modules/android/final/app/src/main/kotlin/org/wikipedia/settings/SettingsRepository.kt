package org.wikipedia.settings

import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.Cancellable

object SettingsRepository {
    private const val MAX_HIDDEN_CARDS = 100
    private const val HIDDEN_MODULES_KEY = "hiddenModules"
    private const val HIDDEN_CARDS_KEY = "hiddenCards"
    private val io get() = WikipediaApp.instance.prefsIo

    val currentHiddenModules: Set<String>
        get() = io.getStringSet(HIDDEN_MODULES_KEY, emptySet())

    val currentHiddenCards: Set<String>
        get() = io.getStringSet(HIDDEN_CARDS_KEY, emptySet())

    fun addHiddenModule(moduleKey: String) {
        io.setStringSet(HIDDEN_MODULES_KEY, currentHiddenModules + moduleKey)
    }

    fun removeHiddenModule(moduleKey: String) {
        io.setStringSet(HIDDEN_MODULES_KEY, currentHiddenModules - moduleKey)
    }

    fun observeHiddenModules(listener: (Set<String>) -> Unit): Cancellable {
        listener(currentHiddenModules)
        return io.observeKeys(listOf(HIDDEN_MODULES_KEY)) {
            listener(currentHiddenModules)
        }
    }

    fun addHiddenCard(cardKey: String) {
        val current = currentHiddenCards
        val trimmed = if (current.size >= MAX_HIDDEN_CARDS) current.drop(1).toSet() else current
        io.setStringSet(HIDDEN_CARDS_KEY, trimmed + cardKey)
    }

    fun removeHiddenCard(cardKey: String) {
        io.setStringSet(HIDDEN_CARDS_KEY, currentHiddenCards - cardKey)
    }

    fun observeHiddenCards(listener: (Set<String>) -> Unit): Cancellable {
        listener(currentHiddenCards)
        return io.observeKeys(listOf(HIDDEN_CARDS_KEY)) {
            listener(currentHiddenCards)
        }
    }

    fun migrateLegacyHiddenCards() {
        val legacy = Prefs.hiddenCards
        if (legacy.isEmpty()) return
        val merged = (currentHiddenCards + legacy).toList().takeLast(MAX_HIDDEN_CARDS).toSet()
        io.setStringSet(HIDDEN_CARDS_KEY, merged)
        Prefs.hiddenCards = emptyList()
    }
}
