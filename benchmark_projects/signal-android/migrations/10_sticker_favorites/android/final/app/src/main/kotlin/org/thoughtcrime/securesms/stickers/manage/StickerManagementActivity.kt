/*
 * Port of stickers/manage/StickerManagementActivity, StickerManagementScreen and StickerPackListItems (v8.33.2): the
 * sticker management screen without its Compose layout — the pack menus, the confirmation dialogs and the snackbar.
 */
package org.thoughtcrime.securesms.stickers.manage

import org.thoughtcrime.securesms.database.model.StickerPackId
import org.thoughtcrime.securesms.stickers.manage.StickerPack.DownloadStatus
import org.thoughtcrime.securesms.util.RemoteConfig

/** A dialog of the screen: title, body and confirm button by string resource key (with its format args). */
data class ScreenDialog(val title: String, val titleArgs: List<Any>, val body: String, val confirm: String)

/** The snackbar shown for the last action confirmation. */
data class ScreenSnackbar(val message: String, val args: List<Any>, val actionLabel: String?)

class StickerManagementActivity {
    val viewModel = StickerManagementViewModel()

    fun onCreate() = Unit

    fun onResume() {
        viewModel.onScreenVisible()
    }

    fun onDestroy() {
        viewModel.onCleared()
    }

    private fun findPack(packId: StickerPackId): StickerPack? {
        val state = viewModel.uiState
        return (state.blessedPacks + state.notBlessedPacks + state.installedPacks).firstOrNull { it.id == packId }
    }

    /** The overflow menu of a pack row, by string resource key, in display order. */
    fun menuItems(pack: StickerPack): List<String> {
        val items = mutableListOf("StickerManagement_menu_send_pack", "StickerManagement_menu_copy_pack")
        if (pack.downloadStatus == DownloadStatus.NotDownloaded) {
            items += "StickerManagement_menu_install_pack"
        }
        if (!pack.isBlessed && pack.downloadStatus != DownloadStatus.InProgress && RemoteConfig.internalUser) {
            items += "StickerManagement_menu_hide_pack"
        }
        if (pack.isInstalled) {
            items += "StickerManagement_menu_remove_pack"
        }
        return items
    }

    /** A pack row's menu item was clicked. */
    fun onMenuItemClick(packId: StickerPackId, item: String) {
        val pack = findPack(packId) ?: return
        require(item in menuItems(pack)) { "menu item $item is not shown for ${packId.value}" }
        when (item) {
            "StickerManagement_menu_hide_pack" -> viewModel.onHideStickerPackRequested(pack)
            "StickerManagement_menu_remove_pack" -> viewModel.onUninstallStickerPacksRequested(setOf(pack.id))
            else -> error("menu item $item is not part of this slice")
        }
    }

    val dialog: ScreenDialog?
        get() = when (val prompt = viewModel.uiState.userPrompt) {
            is StickerManagementPrompt.ConfirmRemovePacks -> ScreenDialog(
                "StickerManagement_delete_n_packs_confirmation", listOf(prompt.packIds.size),
                "StickerManagement_delete_n_packs_confirmation_body", "StickerManagement_menu_remove_pack"
            )
            is StickerManagementPrompt.ConfirmHidePack -> ScreenDialog(
                "StickerManagement_hide_pack_confirmation", emptyList(),
                if (prompt.pack.isInstalled) "StickerManagement_hide_installed_pack_confirmation_body" else "StickerManagement_hide_pack_confirmation_body",
                "StickerManagement_menu_hide_pack"
            )
            null -> null
        }

    fun onDialogConfirm() {
        when (val prompt = viewModel.uiState.userPrompt) {
            is StickerManagementPrompt.ConfirmRemovePacks -> viewModel.onUninstallStickerPacksConfirmed(prompt.packIds)
            is StickerManagementPrompt.ConfirmHidePack -> viewModel.onHideStickerPackConfirmed(prompt.pack)
            null -> error("no dialog is shown")
        }
    }

    fun onDialogDeny() {
        when (viewModel.uiState.userPrompt) {
            is StickerManagementPrompt.ConfirmRemovePacks -> viewModel.onUninstallStickerPacksCanceled()
            is StickerManagementPrompt.ConfirmHidePack -> viewModel.onHideStickerPackCanceled()
            null -> error("no dialog is shown")
        }
    }

    val snackbar: ScreenSnackbar?
        get() = when (val confirmation = viewModel.uiState.actionConfirmation) {
            is StickerManagementConfirmation.InstalledPack -> ScreenSnackbar("StickerManagement_installed_pack_s", listOf(confirmation.packTitle), null)
            is StickerManagementConfirmation.UninstalledPack -> ScreenSnackbar("StickerManagement_deleted_pack_s", listOf(confirmation.packTitle), null)
            is StickerManagementConfirmation.UninstalledPacks -> ScreenSnackbar("StickerManagement_deleted_n_packs", listOf(confirmation.numPacksUninstalled), null)
            is StickerManagementConfirmation.HiddenPack -> ScreenSnackbar("StickerManagement_hidden_pack", emptyList(), "StickerManagement_undo")
            is StickerManagementConfirmation.CopiedPack -> ScreenSnackbar("StickerManagement_copied", emptyList(), null)
            null -> null
        }

    /** The snackbar's action was performed. */
    fun onSnackbarAction() {
        val confirmation = viewModel.uiState.actionConfirmation
        if (confirmation is StickerManagementConfirmation.HiddenPack) {
            viewModel.unhideStickerPack(confirmation.packId)
        }
    }

    /** The snackbar went away without its action. */
    fun onSnackbarDismissed() {
        viewModel.onSnackbarDismiss()
    }
}
