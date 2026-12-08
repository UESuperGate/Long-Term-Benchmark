/* Port of stickers/manage/StickerManagementActivity (v8.30.3), before hiding packs. */
package org.thoughtcrime.securesms.stickers.manage

import org.thoughtcrime.securesms.database.model.StickerPackId
import org.thoughtcrime.securesms.stickers.manage.StickerPack.DownloadStatus

data class ScreenDialog(val title: String, val titleArgs: List<Any>, val body: String, val confirm: String)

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

    fun menuItems(pack: StickerPack): List<String> {
        val items = mutableListOf("StickerManagement_menu_send_pack", "StickerManagement_menu_copy_pack")
        if (pack.downloadStatus == DownloadStatus.NotDownloaded) {
            items += "StickerManagement_menu_install_pack"
        }
        if (pack.isInstalled) {
            items += "StickerManagement_menu_remove_pack"
        }
        return items
    }

    fun onMenuItemClick(packId: StickerPackId, item: String) {
        val pack = findPack(packId) ?: return
        when (item) {
            "StickerManagement_menu_remove_pack" -> viewModel.onUninstallStickerPacksRequested(setOf(pack.id))
            else -> Unit
        }
    }

    val dialog: ScreenDialog?
        get() = when (val prompt = viewModel.uiState.userPrompt) {
            is StickerManagementPrompt.ConfirmRemovePacks -> ScreenDialog(
                "StickerManagement_delete_n_packs_confirmation", listOf(prompt.packIds.size),
                "StickerManagement_delete_n_packs_confirmation_body", "StickerManagement_menu_remove_pack"
            )
            null -> null
        }

    fun onDialogConfirm() {
        when (val prompt = viewModel.uiState.userPrompt) {
            is StickerManagementPrompt.ConfirmRemovePacks -> viewModel.onUninstallStickerPacksConfirmed(prompt.packIds)
            null -> error("no dialog is shown")
        }
    }

    fun onDialogDeny() {
        when (viewModel.uiState.userPrompt) {
            is StickerManagementPrompt.ConfirmRemovePacks -> viewModel.onUninstallStickerPacksCanceled()
            null -> error("no dialog is shown")
        }
    }

    val snackbar: ScreenSnackbar?
        get() = when (val confirmation = viewModel.uiState.actionConfirmation) {
            is StickerManagementConfirmation.InstalledPack -> ScreenSnackbar("StickerManagement_installed_pack_s", listOf(confirmation.packTitle), null)
            is StickerManagementConfirmation.UninstalledPack -> ScreenSnackbar("StickerManagement_deleted_pack_s", listOf(confirmation.packTitle), null)
            is StickerManagementConfirmation.UninstalledPacks -> ScreenSnackbar("StickerManagement_deleted_n_packs", listOf(confirmation.numPacksUninstalled), null)
            is StickerManagementConfirmation.CopiedPack -> ScreenSnackbar("StickerManagement_copied", emptyList(), null)
            null -> null
        }

    fun onSnackbarAction() = Unit

    fun onSnackbarDismissed() {
        viewModel.onSnackbarDismiss()
    }
}
