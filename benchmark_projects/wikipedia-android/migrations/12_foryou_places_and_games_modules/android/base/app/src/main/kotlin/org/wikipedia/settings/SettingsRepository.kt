package org.wikipedia.settings

import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.Cancellable

object SettingsRepository {
    private const val HIDDEN_MODULES_KEY = "hiddenModules"
    private val io get() = WikipediaApp.instance.prefsIo

    val currentHiddenModules: Set<String>
        get() = io.getStringSet(HIDDEN_MODULES_KEY, emptySet())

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
}
