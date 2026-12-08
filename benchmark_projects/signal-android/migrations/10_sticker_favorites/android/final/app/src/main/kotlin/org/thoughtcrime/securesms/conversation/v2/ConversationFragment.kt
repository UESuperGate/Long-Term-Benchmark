/* Port of conversation/v2/ConversationFragment (v8.33.2), reduced to sticker keyboard and preview sheet interactions. */
package org.thoughtcrime.securesms.conversation.v2

import org.signal.core.util.concurrent.SignalDispatchers
import org.signal.mediakeyboard.data.MediaKeyboardAction
import org.signal.mediakeyboard.screens.sticker.StickerPageViewModel
import org.thoughtcrime.securesms.database.StickerLocator
import org.thoughtcrime.securesms.database.StickerTables
import org.thoughtcrime.securesms.database.model.StickerPackId
import org.thoughtcrime.securesms.database.model.StickerPackKey
import org.thoughtcrime.securesms.dependencies.AppDependencies
import org.thoughtcrime.securesms.mediakeyboard.SignalStickerKeyboardRepository
import org.thoughtcrime.securesms.stickers.manage.StickerManagementRepository
import org.thoughtcrime.securesms.stickers.preview.StickerFavoriteRepository
import org.thoughtcrime.securesms.stickers.preview.StickerFavoriteRepository.SetFavoriteResult
import org.thoughtcrime.securesms.stickers.preview.StickerPreviewBottomSheet

class ConversationFragment {
    var keyboard: StickerPageViewModel? = null
        private set
    var previewSheet: StickerPreviewBottomSheet? = null
        private set

    fun openStickerKeyboard() {
        if (keyboard != null) return
        keyboard = StickerPageViewModel(SignalStickerKeyboardRepository(), ::onMediaKeyboardAction)
    }

    fun closeStickerKeyboard() {
        keyboard?.onCleared()
        keyboard = null
    }

    fun openStickerPreview(locator: StickerLocator) {
        previewSheet?.dismissAllowingStateLoss()
        previewSheet = StickerPreviewBottomSheet.show(locator) { dismissed ->
            if (previewSheet === dismissed) {
                previewSheet = null
            }
        }
    }

    private fun onMediaKeyboardAction(action: MediaKeyboardAction) {
        when (action) {
            is MediaKeyboardAction.StickerSelected -> {
                val packKey = action.sticker.packKey ?: return
                openStickerPreview(
                    StickerLocator(
                        action.sticker.packId,
                        packKey,
                        action.sticker.stickerId.toInt(),
                        action.sticker.emoji ?: ""
                    )
                )
            }

            is MediaKeyboardAction.StickerSendClicked -> {
                val packKey = action.sticker.packKey ?: return
                AppDependencies.messageSender.sendSticker(
                    action.sticker.packId,
                    packKey,
                    action.sticker.stickerId.toInt(),
                    action.sticker.emoji ?: ""
                )
            }

            is MediaKeyboardAction.ViewStickerPackClicked -> {
                AppDependencies.platformUi.startActivity(
                    "StickerPackPreviewActivityV2",
                    mapOf("packId" to action.packId, "packKey" to action.packKey)
                )
            }

            is MediaKeyboardAction.RemoveStickerPackConfirmed -> {
                SignalDispatchers.main {
                    SignalDispatchers.io({
                        StickerManagementRepository.uninstallStickerPacks(
                            mapOf(StickerPackId(action.packId) to StickerPackKey(action.packKey))
                        )
                    }) { }
                }
            }

            is MediaKeyboardAction.AddStickerToFavoritesClicked -> {
                val packKey = action.sticker.packKey ?: return
                SignalDispatchers.main {
                    SignalDispatchers.io({
                        StickerFavoriteRepository.setFavorite(
                            action.sticker.packId,
                            packKey,
                            action.sticker.stickerId.toInt(),
                            favorited = true
                        )
                    }) { result ->
                        when (result) {
                            SetFavoriteResult.SUCCESS -> AppDependencies.platformUi.showSnackbar("StickerFavorites__added_to_favorites", emptyList())
                            SetFavoriteResult.LIMIT_REACHED -> AppDependencies.platformUi.showSnackbar("StickerFavorites__favorites_limit_reached", listOf(StickerTables.MAX_FAVORITES))
                            SetFavoriteResult.FAILURE -> AppDependencies.platformUi.showSnackbar("StickerFavorites__unknown_error", emptyList())
                        }
                    }
                }
            }

            is MediaKeyboardAction.RemoveStickerFromFavoritesConfirmed -> {
                val packKey = action.sticker.packKey ?: return
                SignalDispatchers.main {
                    SignalDispatchers.io({
                        StickerFavoriteRepository.setFavorite(
                            action.sticker.packId,
                            packKey,
                            action.sticker.stickerId.toInt(),
                            favorited = false
                        )
                    }) { result ->
                        when (result) {
                            SetFavoriteResult.SUCCESS -> AppDependencies.platformUi.showSnackbar("StickerFavorites__removed_from_favorites", emptyList())
                            SetFavoriteResult.LIMIT_REACHED -> Unit
                            SetFavoriteResult.FAILURE -> AppDependencies.platformUi.showSnackbar("StickerFavorites__unknown_error", emptyList())
                        }
                    }
                }
            }

            is MediaKeyboardAction.MoveFavoriteToTopClicked -> {
                val packKey = action.sticker.packKey ?: return
                SignalDispatchers.main {
                    SignalDispatchers.io({
                        StickerFavoriteRepository.setFavorite(
                            action.sticker.packId,
                            packKey,
                            action.sticker.stickerId.toInt(),
                            favorited = true
                        )
                    }) { }
                }
            }

            MediaKeyboardAction.EmptyFavoritesClicked -> {
                AppDependencies.platformUi.showSnackbar(
                    "ConversationFragment__press_and_hold_a_sticker_to_add_to_favorites",
                    emptyList()
                )
            }
        }
    }
}
