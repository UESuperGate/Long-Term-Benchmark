/*
 * Port of database/DatabaseObserver (v8.33.2), reduced to the sticker and sticker pack observers. Observers are
 * notified on a background thread.
 */
package org.thoughtcrime.securesms.database

import org.thoughtcrime.securesms.sdk.BackgroundExecutor

class DatabaseObserver(private val executor: BackgroundExecutor) {

    fun interface Observer {
        fun onChanged()
    }

    private val stickerObservers = linkedSetOf<Observer>()
    private val stickerPackObservers = linkedSetOf<Observer>()

    fun registerStickerObserver(listener: Observer) {
        stickerObservers += listener
    }

    fun registerStickerPackObserver(listener: Observer) {
        stickerPackObservers += listener
    }

    fun unregisterObserver(listener: Observer) {
        stickerObservers -= listener
        stickerPackObservers -= listener
    }

    fun notifyStickerObservers() {
        stickerObservers.toList().forEach { executor.execute { it.onChanged() } }
    }

    fun notifyStickerPackObservers() {
        stickerPackObservers.toList().forEach { executor.execute { it.onChanged() } }
    }
}
