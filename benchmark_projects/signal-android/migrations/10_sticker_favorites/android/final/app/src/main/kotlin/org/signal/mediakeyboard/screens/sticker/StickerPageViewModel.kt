/* Port of feature/media-keyboard/.../screens/sticker/{StickerPageViewModel,StickerPageState,StickerPageScreenEvents}.kt (v8.33.2). */
package org.signal.mediakeyboard.screens.sticker

import org.signal.core.util.concurrent.SignalDispatchers
import org.signal.mediakeyboard.data.KeyboardSticker
import org.signal.mediakeyboard.data.KeyboardStickerPack
import org.signal.mediakeyboard.data.KeyboardSubscription
import org.signal.mediakeyboard.data.MediaKeyboardAction
import org.signal.mediakeyboard.data.StickerKeyboardRepository

data class ConfirmRemovePack(val packId: String, val packKey: String)

data class StickerPageState(
    val packs: List<KeyboardStickerPack> = emptyList(),
    val selectedPackId: String? = null,
    val favoritesEnabled: Boolean = true,
    val confirmRemovePack: ConfirmRemovePack? = null,
    val confirmRemoveFavorite: KeyboardSticker? = null,
    val searchQuery: String = ""
) {
    val hasNoSearchResults: Boolean
        get() = searchQuery.isNotEmpty() && packs.isEmpty()
}

sealed interface StickerPageScreenEvents {
    data class PacksUpdated(val packs: List<KeyboardStickerPack>, val searchQuery: String = "") : StickerPageScreenEvents
    data class PackSelected(val packId: String) : StickerPageScreenEvents
    data class StickerLongPressed(val sticker: KeyboardSticker) : StickerPageScreenEvents
    data class StickerSendClicked(val sticker: KeyboardSticker) : StickerPageScreenEvents
    data class SearchQueryChanged(val query: String) : StickerPageScreenEvents
    data class RemoveStickerPackClicked(val packId: String, val packKey: String) : StickerPageScreenEvents
    data object RemoveStickerPackConfirmed : StickerPageScreenEvents
    data object RemoveStickerPackCanceled : StickerPageScreenEvents
    data object ClearRecentStickersClicked : StickerPageScreenEvents
    data class AddStickerToFavoritesClicked(val sticker: KeyboardSticker) : StickerPageScreenEvents
    data class RemoveStickerFromFavoritesClicked(val sticker: KeyboardSticker) : StickerPageScreenEvents
    data object RemoveStickerFromFavoritesConfirmed : StickerPageScreenEvents
    data object RemoveStickerFromFavoritesCanceled : StickerPageScreenEvents
    data class MoveFavoriteToTopClicked(val sticker: KeyboardSticker) : StickerPageScreenEvents
}

class StickerPageViewModel(
    private val repository: StickerKeyboardRepository,
    private val emitAction: (MediaKeyboardAction) -> Unit
) {
    var state: StickerPageState = StickerPageState(favoritesEnabled = repository.favoritesEnabled)
        private set

    private var subscription: KeyboardSubscription? = null

    init {
        subscribePacks()
    }

    private fun subscribePacks() {
        subscription?.close()
        subscription = repository.observeStickerPacks { packs ->
            if (state.searchQuery.isEmpty()) {
                onEvent(StickerPageScreenEvents.PacksUpdated(packs))
            } else {
                refreshSearch(state.searchQuery)
            }
        }
    }

    private fun refreshSearch(trimmedQuery: String) {
        SignalDispatchers.io({ repository.searchStickerPacks(trimmedQuery) }) { packs ->
            if (state.searchQuery == trimmedQuery) {
                applyEvent(StickerPageScreenEvents.PacksUpdated(packs, trimmedQuery))
            }
        }
    }

    fun onEvent(event: StickerPageScreenEvents) {
        when (event) {
            is StickerPageScreenEvents.SearchQueryChanged -> {
                val trimmed = event.query.trim()
                if (trimmed.isEmpty()) {
                    state = state.copy(searchQuery = "")
                    subscribePacks()
                } else {
                    state = state.copy(searchQuery = trimmed)
                    refreshSearch(trimmed)
                }
            }
            else -> SignalDispatchers.main { applyEvent(event) }
        }
    }

    private fun applyEvent(event: StickerPageScreenEvents) {
        when (event) {
            is StickerPageScreenEvents.PacksUpdated -> {
                val selectable = event.packs.filterNot { it.isEmptyFavorites }
                val selected = state.selectedPackId?.takeIf { id -> selectable.any { it.id == id } }
                    ?: selectable.firstOrNull()?.id
                state = state.copy(
                    packs = event.packs,
                    selectedPackId = selected,
                    favoritesEnabled = repository.favoritesEnabled,
                    searchQuery = event.searchQuery
                )
            }

            is StickerPageScreenEvents.PackSelected -> {
                if (state.packs.any { it.id == event.packId && it.isEmptyFavorites }) {
                    emitAction(MediaKeyboardAction.EmptyFavoritesClicked)
                } else {
                    state = state.copy(selectedPackId = event.packId)
                }
            }

            is StickerPageScreenEvents.StickerLongPressed -> {
                emitAction(MediaKeyboardAction.StickerSelected(event.sticker))
            }

            is StickerPageScreenEvents.StickerSendClicked -> {
                repository.onStickerUsed(event.sticker)
                emitAction(MediaKeyboardAction.StickerSendClicked(event.sticker))
            }

            is StickerPageScreenEvents.RemoveStickerPackClicked -> {
                state = state.copy(confirmRemovePack = ConfirmRemovePack(event.packId, event.packKey))
            }

            StickerPageScreenEvents.RemoveStickerPackConfirmed -> {
                val pack = state.confirmRemovePack
                state = state.copy(confirmRemovePack = null)
                if (pack != null) {
                    emitAction(MediaKeyboardAction.RemoveStickerPackConfirmed(pack.packId, pack.packKey))
                }
            }

            StickerPageScreenEvents.RemoveStickerPackCanceled -> {
                state = state.copy(confirmRemovePack = null)
            }

            StickerPageScreenEvents.ClearRecentStickersClicked -> {
                repository.clearRecentStickers()
            }

            is StickerPageScreenEvents.AddStickerToFavoritesClicked -> {
                emitAction(MediaKeyboardAction.AddStickerToFavoritesClicked(event.sticker))
            }

            is StickerPageScreenEvents.RemoveStickerFromFavoritesClicked -> {
                state = state.copy(confirmRemoveFavorite = event.sticker)
            }

            StickerPageScreenEvents.RemoveStickerFromFavoritesConfirmed -> {
                val sticker = state.confirmRemoveFavorite
                state = state.copy(confirmRemoveFavorite = null)
                if (sticker != null) {
                    emitAction(MediaKeyboardAction.RemoveStickerFromFavoritesConfirmed(sticker))
                }
            }

            StickerPageScreenEvents.RemoveStickerFromFavoritesCanceled -> {
                state = state.copy(confirmRemoveFavorite = null)
            }

            is StickerPageScreenEvents.MoveFavoriteToTopClicked -> {
                emitAction(MediaKeyboardAction.MoveFavoriteToTopClicked(event.sticker))
            }

            is StickerPageScreenEvents.SearchQueryChanged -> Unit
        }
    }

    fun onCleared() {
        subscription?.close()
    }
}
