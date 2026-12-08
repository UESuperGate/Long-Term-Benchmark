/*
 * Port of stickers/preview/StickerPreviewViewModel and StickerPreviewEvent (v8.33.2). The pack manifest load (for the
 * sheet's "view pack" button) is not part of this slice.
 */
package org.thoughtcrime.securesms.stickers.preview

import org.signal.core.util.concurrent.SignalDispatchers

sealed interface StickerPreviewEvent {
    data object Initialize : StickerPreviewEvent
    data object FavoriteClicked : StickerPreviewEvent
    data object RemoveFavoriteConfirmed : StickerPreviewEvent
    data object RemoveFavoriteCanceled : StickerPreviewEvent
}

data class StickerPreviewState(
    val isFavorite: Boolean? = null,
    val showRemoveFavoriteDialog: Boolean = false
)

sealed interface StickerPreviewAction {
    data object AddedToFavorites : StickerPreviewAction
    data object RemovedFromFavorites : StickerPreviewAction
    data object FavoritesLimitReached : StickerPreviewAction
}

class StickerPreviewViewModel(
    private val packId: String,
    private val packKey: String,
    private val stickerId: Int,
    private val onAction: (StickerPreviewAction) -> Unit
) {
    var state: StickerPreviewState = StickerPreviewState()
        private set

    init {
        onEvent(StickerPreviewEvent.Initialize)
    }

    fun onEvent(event: StickerPreviewEvent) {
        SignalDispatchers.main { processEvent(event) }
    }

    private fun processEvent(event: StickerPreviewEvent) {
        when (event) {
            StickerPreviewEvent.Initialize -> loadFavorited()

            StickerPreviewEvent.FavoriteClicked -> {
                when (state.isFavorite) {
                    true -> state = state.copy(showRemoveFavoriteDialog = true)
                    false -> setFavorite(true)
                    null -> Unit
                }
            }

            StickerPreviewEvent.RemoveFavoriteConfirmed -> {
                state = state.copy(showRemoveFavoriteDialog = false)
                setFavorite(false)
            }

            StickerPreviewEvent.RemoveFavoriteCanceled -> {
                state = state.copy(showRemoveFavoriteDialog = false)
            }
        }
    }

    private fun setFavorite(isFavorite: Boolean) {
        SignalDispatchers.io({ StickerFavoriteRepository.setFavorite(packId, packKey, stickerId, isFavorite) }) { result ->
            when (result) {
                StickerFavoriteRepository.SetFavoriteResult.SUCCESS -> {
                    state = state.copy(isFavorite = isFavorite)
                    onAction(if (isFavorite) StickerPreviewAction.AddedToFavorites else StickerPreviewAction.RemovedFromFavorites)
                }
                StickerFavoriteRepository.SetFavoriteResult.LIMIT_REACHED -> onAction(StickerPreviewAction.FavoritesLimitReached)
                StickerFavoriteRepository.SetFavoriteResult.FAILURE -> loadFavorited()
            }
        }
    }

    private fun loadFavorited() {
        SignalDispatchers.io({ StickerFavoriteRepository.isFavorite(packId, stickerId) }) { isFavorited ->
            state = state.copy(isFavorite = isFavorited)
        }
    }
}
