/* Port of conversation/v2/ConversationFragment (v8.30.3), before sticker favorites. */
package org.thoughtcrime.securesms.conversation.v2

import org.signal.core.util.concurrent.SignalDispatchers
import org.signal.mediakeyboard.data.MediaKeyboardAction
import org.signal.mediakeyboard.screens.sticker.StickerPageViewModel
import org.thoughtcrime.securesms.database.StickerLocator
import org.thoughtcrime.securesms.database.model.StickerPackId
import org.thoughtcrime.securesms.database.model.StickerPackKey
import org.thoughtcrime.securesms.dependencies.AppDependencies
import org.thoughtcrime.securesms.mediakeyboard.SignalStickerKeyboardRepository
import org.thoughtcrime.securesms.stickers.manage.StickerManagementRepository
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
        }
    }
}
