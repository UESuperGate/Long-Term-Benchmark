/* Port of feature/media-keyboard/.../{StickerKeyboardRepository,MediaKeyboardAction}.kt (v8.30.3), before favorites. */
package org.signal.mediakeyboard.data

data class KeyboardSticker(
    val packId: String,
    val packKey: String?,
    val stickerId: Long,
    val emoji: String?
)

data class KeyboardStickerPack(
    val id: String,
    val packKey: String?,
    val title: String?,
    val stickers: List<KeyboardSticker>
)

sealed interface MediaKeyboardAction {
    data class StickerSelected(val sticker: KeyboardSticker) : MediaKeyboardAction
    data class StickerSendClicked(val sticker: KeyboardSticker) : MediaKeyboardAction
    data class ViewStickerPackClicked(val packId: String, val packKey: String) : MediaKeyboardAction
    data class RemoveStickerPackConfirmed(val packId: String, val packKey: String) : MediaKeyboardAction
}

fun interface KeyboardSubscription {
    fun close()
}

interface StickerKeyboardRepository {
    fun observeStickerPacks(onPacks: (List<KeyboardStickerPack>) -> Unit): KeyboardSubscription
    fun searchStickerPacks(query: String): List<KeyboardStickerPack>
    fun onStickerUsed(sticker: KeyboardSticker)
    fun clearRecentStickers()

    companion object {
        const val RECENT_PACK_ID = "media-keyboard-recents"
    }
}
