/* Port of mediakeyboard/SignalStickerKeyboardRepository and keyboard/sticker/StickerSearchRepository (v8.33.2). */
package org.thoughtcrime.securesms.mediakeyboard

import org.signal.core.models.database.StickerRecord
import org.signal.core.util.concurrent.SignalDispatchers
import org.signal.core.util.concurrent.SignalExecutors
import org.signal.mediakeyboard.data.KeyboardSticker
import org.signal.mediakeyboard.data.KeyboardStickerPack
import org.signal.mediakeyboard.data.KeyboardSubscription
import org.signal.mediakeyboard.data.StickerKeyboardRepository
import org.thoughtcrime.securesms.database.DatabaseObserver
import org.thoughtcrime.securesms.database.SignalDatabase
import org.thoughtcrime.securesms.database.model.StickerPackRecord
import org.thoughtcrime.securesms.dependencies.AppDependencies
import org.thoughtcrime.securesms.util.RemoteConfig

class SignalStickerKeyboardRepository : StickerKeyboardRepository {

    companion object {
        private const val RECENT_LIMIT = 24
    }

    override val favoritesEnabled: Boolean
        get() = RemoteConfig.internalUser

    override fun observeStickerPacks(onPacks: (List<KeyboardStickerPack>) -> Unit): KeyboardSubscription {
        val emit = {
            val packs = loadStickerPacks()
            AppDependencies.mainScheduler.post { onPacks(packs) }
        }
        val observer = DatabaseObserver.Observer { emit() }
        AppDependencies.databaseObserver.registerStickerObserver(observer)
        AppDependencies.databaseObserver.registerStickerPackObserver(observer)
        AppDependencies.backgroundExecutor.execute { emit() }
        return KeyboardSubscription { AppDependencies.databaseObserver.unregisterObserver(observer) }
    }

    override fun onStickerUsed(sticker: KeyboardSticker) {
        SignalExecutors.BOUNDED_IO.execute {
            SignalDatabase.stickers.updateStickerLastUsedTime(
                sticker.packId,
                sticker.stickerId.toInt(),
                AppDependencies.clock.currentTimeMillis()
            )
        }
    }

    override fun clearRecentStickers() {
        SignalExecutors.BOUNDED_IO.execute {
            SignalDatabase.stickers.clearRecentlyUsedStickers()
        }
    }

    private fun loadStickerPacks(): List<KeyboardStickerPack> {
        val stickerTable = SignalDatabase.stickers
        val packs = stickerTable.getInstalledStickerPacks().map { it.toKeyboardStickerPack() }

        val favoritesPack = if (favoritesEnabled) {
            val favoriteStickers = stickerTable.getFavoriteStickers()
            KeyboardStickerPack(
                id = StickerKeyboardRepository.FAVORITES_PACK_ID,
                packKey = null,
                title = null,
                stickers = favoriteStickers.map { it.toKeyboardSticker() }
            )
        } else {
            null
        }

        val recentStickers = stickerTable.getRecentlyUsedStickers(RECENT_LIMIT)
        if (recentStickers.isEmpty()) {
            return listOfNotNull(favoritesPack) + packs
        }

        val recentPack = KeyboardStickerPack(
            id = StickerKeyboardRepository.RECENT_PACK_ID,
            packKey = null,
            title = "StickerKeyboard__recently_used",
            stickers = recentStickers.map { it.toKeyboardSticker() }
        )

        return listOfNotNull(favoritesPack, recentPack) + packs
    }

    override fun searchStickerPacks(query: String): List<KeyboardStickerPack> {
        val stickerTable = SignalDatabase.stickers
        val matchingStickers = stickerTable.getStickersByEmoji(query)
        val resultsPack = if (matchingStickers.isNotEmpty()) {
            KeyboardStickerPack(
                id = StickerKeyboardRepository.SEARCH_RESULTS_PACK_ID,
                packKey = null,
                title = null,
                stickers = matchingStickers.map { it.toKeyboardSticker() }
            )
        } else {
            null
        }

        val matchingPacks = stickerTable.getInstalledStickerPacks()
            .filter { it.title.contains(query, ignoreCase = true) || it.author.contains(query, ignoreCase = true) }
            .map { it.toKeyboardStickerPack() }

        return listOfNotNull(resultsPack) + matchingPacks
    }

    private fun StickerPackRecord.toKeyboardStickerPack(): KeyboardStickerPack {
        val stickers = SignalDatabase.stickers.getStickersForPack(packId).map { it.toKeyboardSticker() }
        return KeyboardStickerPack(
            id = packId,
            packKey = packKey,
            title = title.ifBlank { null },
            stickers = stickers
        )
    }

    private fun StickerRecord.toKeyboardSticker(): KeyboardSticker = KeyboardSticker(
        packId = packId,
        packKey = packKey,
        stickerId = stickerId.toLong(),
        emoji = emoji.ifBlank { null },
        isFavorite = isFavorite
    )
}
