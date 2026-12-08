/* Port of mediakeyboard/SignalStickerKeyboardRepository (v8.30.3), before favorites. */
package org.thoughtcrime.securesms.mediakeyboard

import org.signal.core.models.database.StickerRecord
import org.signal.core.util.concurrent.SignalExecutors
import org.signal.mediakeyboard.data.KeyboardSticker
import org.signal.mediakeyboard.data.KeyboardStickerPack
import org.signal.mediakeyboard.data.KeyboardSubscription
import org.signal.mediakeyboard.data.StickerKeyboardRepository
import org.thoughtcrime.securesms.database.DatabaseObserver
import org.thoughtcrime.securesms.database.SignalDatabase
import org.thoughtcrime.securesms.database.model.StickerPackRecord
import org.thoughtcrime.securesms.dependencies.AppDependencies

class SignalStickerKeyboardRepository : StickerKeyboardRepository {

    companion object {
        private const val RECENT_LIMIT = 24
    }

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
        val recentStickers = stickerTable.getRecentlyUsedStickers(RECENT_LIMIT)
        if (recentStickers.isEmpty()) return packs

        val recentPack = KeyboardStickerPack(
            id = StickerKeyboardRepository.RECENT_PACK_ID,
            packKey = null,
            title = "StickerKeyboard__recently_used",
            stickers = recentStickers.map { it.toKeyboardSticker() }
        )
        return listOf(recentPack) + packs
    }

    override fun searchStickerPacks(query: String): List<KeyboardStickerPack> {
        val stickerTable = SignalDatabase.stickers
        val matchingStickers = stickerTable.getStickersByEmoji(query)
        val matchingPacks = stickerTable.getInstalledStickerPacks()
            .filter { it.title.contains(query, ignoreCase = true) || it.author.contains(query, ignoreCase = true) }
            .map { it.toKeyboardStickerPack() }
        if (matchingStickers.isEmpty()) return matchingPacks
        return listOf(
            KeyboardStickerPack(
                id = "search-legacy",
                packKey = null,
                title = null,
                stickers = matchingStickers.map { it.toKeyboardSticker() }
            )
        ) + matchingPacks
    }

    private fun StickerPackRecord.toKeyboardStickerPack(): KeyboardStickerPack {
        val stickers = SignalDatabase.stickers.getStickersForPack(packId).map { it.toKeyboardSticker() }
        return KeyboardStickerPack(id = packId, packKey = packKey, title = title.ifBlank { null }, stickers = stickers)
    }

    private fun StickerRecord.toKeyboardSticker(): KeyboardSticker = KeyboardSticker(
        packId = packId,
        packKey = packKey,
        stickerId = stickerId.toLong(),
        emoji = emoji.ifBlank { null }
    )
}
