/* Port of feature/media-keyboard/.../{StickerKeyboardRepository,MediaKeyboardAction}.kt (v8.33.2). */
package org.signal.mediakeyboard.data

data class KeyboardSticker(
    val packId: String,
    val packKey: String?,
    val stickerId: Long,
    val emoji: String?,
    val isFavorite: Boolean = false
)

data class KeyboardStickerPack(
    val id: String,
    val packKey: String?,
    val title: String?,
    val stickers: List<KeyboardSticker>
) {
    val isEmptyFavorites: Boolean
        get() = id == StickerKeyboardRepository.FAVORITES_PACK_ID && stickers.isEmpty()
}

sealed interface MediaKeyboardAction {
    data class StickerSelected(val sticker: KeyboardSticker) : MediaKeyboardAction
    data class StickerSendClicked(val sticker: KeyboardSticker) : MediaKeyboardAction
    data class ViewStickerPackClicked(val packId: String, val packKey: String) : MediaKeyboardAction
    data class RemoveStickerPackConfirmed(val packId: String, val packKey: String) : MediaKeyboardAction
    data class AddStickerToFavoritesClicked(val sticker: KeyboardSticker) : MediaKeyboardAction
    data class RemoveStickerFromFavoritesConfirmed(val sticker: KeyboardSticker) : MediaKeyboardAction
    data class MoveFavoriteToTopClicked(val sticker: KeyboardSticker) : MediaKeyboardAction
    data object EmptyFavoritesClicked : MediaKeyboardAction
}

fun interface KeyboardSubscription {
    fun close()
}

interface StickerKeyboardRepository {
    val favoritesEnabled: Boolean

    fun observeStickerPacks(onPacks: (List<KeyboardStickerPack>) -> Unit): KeyboardSubscription
    fun searchStickerPacks(query: String): List<KeyboardStickerPack>
    fun onStickerUsed(sticker: KeyboardSticker)
    fun clearRecentStickers()

    companion object {
        const val RECENT_PACK_ID = "media-keyboard-recents"
        const val FAVORITES_PACK_ID = "media-keyboard-favorites"
        const val SEARCH_RESULTS_PACK_ID = "media-keyboard-search-results"
    }
}
