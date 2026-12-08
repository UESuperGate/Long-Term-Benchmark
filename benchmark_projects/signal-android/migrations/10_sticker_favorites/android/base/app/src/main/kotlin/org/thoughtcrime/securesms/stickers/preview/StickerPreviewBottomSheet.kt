/* Port of stickers/preview/StickerPreviewBottomSheet (v8.30.3), before sticker favorites. */
package org.thoughtcrime.securesms.stickers.preview

import org.thoughtcrime.securesms.database.StickerLocator

class StickerPreviewBottomSheet private constructor(
    val sticker: StickerLocator,
    private val onDismissed: (StickerPreviewBottomSheet) -> Unit
) {
    companion object {
        fun show(stickerLocator: StickerLocator, onDismissed: (StickerPreviewBottomSheet) -> Unit): StickerPreviewBottomSheet =
            StickerPreviewBottomSheet(stickerLocator, onDismissed)
    }

    var isShowing: Boolean = true
        private set

    val viewModel = StickerPreviewViewModel(sticker.packId, sticker.packKey, sticker.stickerId)

    val shownFavorite: Boolean? = null
    val showRemoveFavoriteDialog: Boolean = false

    fun onFavoriteClick() = Unit
    fun onRemoveFavoriteConfirm() = Unit
    fun onRemoveFavoriteDeny() = Unit

    fun dismissAllowingStateLoss() {
        if (isShowing) {
            isShowing = false
            onDismissed(this)
        }
    }
}
