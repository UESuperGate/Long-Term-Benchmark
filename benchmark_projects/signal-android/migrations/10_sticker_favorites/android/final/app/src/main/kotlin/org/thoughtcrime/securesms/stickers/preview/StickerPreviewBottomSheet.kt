/*
 * Port of stickers/preview/StickerPreviewBottomSheet (v8.33.2): the sheet for a single sticker of a message, with the
 * option to send it and, for internal users, to add it to or remove it from favorites.
 */
package org.thoughtcrime.securesms.stickers.preview

import org.thoughtcrime.securesms.database.StickerLocator
import org.thoughtcrime.securesms.database.StickerTables
import org.thoughtcrime.securesms.dependencies.AppDependencies
import org.thoughtcrime.securesms.util.RemoteConfig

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

    val viewModel = StickerPreviewViewModel(sticker.packId, sticker.packKey, sticker.stickerId, ::handleAction)

    /** The favorite state shown on the sheet; null when the favorite row is not shown. */
    val shownFavorite: Boolean?
        get() = viewModel.state.isFavorite.takeIf { RemoteConfig.internalUser }

    val showRemoveFavoriteDialog: Boolean
        get() = viewModel.state.showRemoveFavoriteDialog

    fun onFavoriteClick() = viewModel.onEvent(StickerPreviewEvent.FavoriteClicked)

    /** The remove-from-favorites dialog: title `StickerFavorites__remove_from_favorites_question`. */
    fun onRemoveFavoriteConfirm() = viewModel.onEvent(StickerPreviewEvent.RemoveFavoriteConfirmed)

    fun onRemoveFavoriteDeny() = viewModel.onEvent(StickerPreviewEvent.RemoveFavoriteCanceled)

    private fun handleAction(action: StickerPreviewAction) {
        when (action) {
            StickerPreviewAction.AddedToFavorites -> showSnackbar("StickerFavorites__added_to_favorites")
            StickerPreviewAction.RemovedFromFavorites -> showSnackbar("StickerFavorites__removed_from_favorites")
            StickerPreviewAction.FavoritesLimitReached -> showSnackbar("StickerFavorites__favorites_limit_reached", StickerTables.MAX_FAVORITES)
        }
    }

    private fun showSnackbar(message: String, vararg args: Any) {
        AppDependencies.platformUi.showSnackbar(message, args.toList())
        dismissAllowingStateLoss()
    }

    fun dismissAllowingStateLoss() {
        if (isShowing) {
            isShowing = false
            onDismissed(this)
        }
    }
}
