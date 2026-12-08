/*
 * Port of stickers/manage/StickerManagementViewModel (v8.33.2). Pack installation, reordering, search and copying are not
 * part of this slice.
 */
package org.thoughtcrime.securesms.stickers.manage

import org.signal.core.util.concurrent.SignalDispatchers
import org.thoughtcrime.securesms.database.model.StickerPackId
import org.thoughtcrime.securesms.database.model.StickerPackKey
import org.thoughtcrime.securesms.database.model.StickerPackRecord
import org.thoughtcrime.securesms.stickers.BlessedPacks
import org.thoughtcrime.securesms.stickers.manage.StickerPack.DownloadStatus

class StickerManagementViewModel {
    private val stickerManagementRepo = StickerManagementRepository

    var uiState: StickerManagementUiState = StickerManagementUiState()
        private set

    private var downloadStatusByPackId: Map<StickerPackId, DownloadStatus> = emptyMap()
    private var stickerPacksResult: StickerPacksResult? = null
    private var subscription: Subscription? = null

    init {
        SignalDispatchers.main {
            stickerManagementRepo.fetchUnretrievedReferencePacks()
            loadStickerPacks()
        }
    }

    fun onScreenVisible() {
        SignalDispatchers.io({ stickerManagementRepo.deleteOrphanedStickerPacks() }) { }
    }

    private fun loadStickerPacks() {
        subscription = stickerManagementRepo.getStickerPacks { result ->
            stickerPacksResult = result
            onPacksOrStatusesChanged()
        }
    }

    private fun onPacksOrStatusesChanged() {
        val stickerPacksResult = stickerPacksResult ?: return
        val downloadStatuses = downloadStatusByPackId

        val allRecords = stickerPacksResult.blessedPacks + stickerPacksResult.availablePacks + stickerPacksResult.installedPacks
        val installedPackIds = allRecords
            .filter { it.isInstalled }
            .map { StickerPackId(it.packId) }
            .filter { downloadStatuses.containsKey(it) }
            .toSet()
        if (installedPackIds.isNotEmpty()) {
            updateDownloadStatuses(downloadStatusByPackId - installedPackIds)
            return
        }

        val allPacks = allRecords
            .map { record ->
                val packId = StickerPackId(record.packId)
                StickerPack(
                    record = record,
                    isBlessed = BlessedPacks.contains(record.packId),
                    downloadStatus = if (record.isInstalled) DownloadStatus.Downloaded else downloadStatuses.getOrDefault(packId, DownloadStatus.NotDownloaded)
                )
            }
            .sortedBy { stickerPacksResult.sortOrderByPackId.getValue(it.id) }

        val (blessedPacks, notBlessedPacks) = allPacks.partition { it.isBlessed }
        val installedPacks = allPacks.filter { it.isInstalled }

        uiState = uiState.copy(
            blessedPacks = blessedPacks,
            notBlessedPacks = notBlessedPacks,
            installedPacks = installedPacks,
            multiSelectEnabled = if (installedPacks.isEmpty()) false else uiState.multiSelectEnabled
        )
    }

    private fun updateDownloadStatuses(statuses: Map<StickerPackId, DownloadStatus>) {
        downloadStatusByPackId = statuses
        onPacksOrStatusesChanged()
    }

    private fun updatePackDownloadStatus(packId: StickerPackId, newStatus: DownloadStatus?) {
        updateDownloadStatuses(if (newStatus == null) downloadStatusByPackId - packId else downloadStatusByPackId + (packId to newStatus))
    }

    fun onUninstallStickerPacksRequested(packIds: Set<StickerPackId>) {
        val installedPackIds = uiState.installedPacks.map { it.id }.filter { packIds.contains(it) }.toSet()

        if (installedPackIds.isEmpty()) {
            return
        }

        uiState = uiState.copy(userPrompt = StickerManagementPrompt.ConfirmRemovePacks(packIds = installedPackIds))
    }

    fun onUninstallStickerPacksConfirmed(packIds: Set<StickerPackId>) {
        uiState = uiState.copy(userPrompt = null)
        uninstallStickerPacks(packIds)
    }

    fun onUninstallStickerPacksCanceled() {
        uiState = uiState.copy(userPrompt = null)
    }

    private fun uninstallStickerPacks(packIds: Set<StickerPackId>) {
        val packsToUninstall = uiState.installedPacks.filter { packIds.contains(it.id) }
        SignalDispatchers.main {
            SignalDispatchers.io({ StickerManagementRepository.uninstallStickerPacks(packsToUninstall.associate { it.id to it.key }) }) {
                uiState = uiState.copy(
                    actionConfirmation = if (packsToUninstall.size == 1) {
                        StickerManagementConfirmation.UninstalledPack(packsToUninstall.single().record.title)
                    } else {
                        StickerManagementConfirmation.UninstalledPacks(packsToUninstall.size)
                    },
                    selectedPackIds = uiState.selectedPackIds - packIds
                )
            }
        }
    }

    fun onHideStickerPackRequested(pack: StickerPack) {
        uiState = uiState.copy(userPrompt = StickerManagementPrompt.ConfirmHidePack(pack = pack))
    }

    fun onHideStickerPackConfirmed(pack: StickerPack) {
        uiState = uiState.copy(userPrompt = null)
        hideStickerPack(pack)
    }

    fun onHideStickerPackCanceled() {
        uiState = uiState.copy(userPrompt = null)
    }

    private fun hideStickerPack(pack: StickerPack) {
        SignalDispatchers.main {
            SignalDispatchers.io({ StickerManagementRepository.hideStickerPack(packId = pack.id, packKey = pack.key) }) {
                updatePackDownloadStatus(pack.id, null)

                uiState = uiState.copy(
                    actionConfirmation = StickerManagementConfirmation.HiddenPack(pack.id),
                    selectedPackIds = uiState.selectedPackIds - pack.id
                )
            }
        }
    }

    fun unhideStickerPack(packId: StickerPackId) {
        uiState = uiState.copy(actionConfirmation = null)

        SignalDispatchers.main {
            SignalDispatchers.io({ StickerManagementRepository.unhideStickerPack(packId) }) { }
        }
    }

    fun toggleSelection(pack: StickerPack) {
        val wasItemSelected = uiState.selectedPackIds.contains(pack.id)
        val selectedPackIds = if (wasItemSelected) uiState.selectedPackIds - pack.id else uiState.selectedPackIds + pack.id

        uiState = uiState.copy(multiSelectEnabled = selectedPackIds.isNotEmpty(), selectedPackIds = selectedPackIds)
    }

    fun onSnackbarDismiss() {
        uiState = uiState.copy(actionConfirmation = null)
    }

    fun onCleared() {
        subscription?.close()
    }
}

data class StickerManagementUiState(
    val blessedPacks: List<StickerPack> = emptyList(),
    val notBlessedPacks: List<StickerPack> = emptyList(),
    val installedPacks: List<StickerPack> = emptyList(),
    val multiSelectEnabled: Boolean = false,
    val selectedPackIds: Set<StickerPackId> = emptySet(),
    val userPrompt: StickerManagementPrompt? = null,
    val actionConfirmation: StickerManagementConfirmation? = null
)

sealed interface StickerManagementPrompt {
    data class ConfirmRemovePacks(val packIds: Set<StickerPackId>) : StickerManagementPrompt
    data class ConfirmHidePack(val pack: StickerPack) : StickerManagementPrompt
}

sealed interface StickerManagementConfirmation {
    data class InstalledPack(val packTitle: String) : StickerManagementConfirmation
    data class UninstalledPack(val packTitle: String) : StickerManagementConfirmation
    data class UninstalledPacks(val numPacksUninstalled: Int) : StickerManagementConfirmation
    data class HiddenPack(val packId: StickerPackId) : StickerManagementConfirmation
    data object CopiedPack : StickerManagementConfirmation
}

data class StickerPack(
    val record: StickerPackRecord,
    val isBlessed: Boolean,
    val downloadStatus: DownloadStatus
) {
    val id = StickerPackId(record.packId)
    val key = StickerPackKey(record.packKey)
    val isInstalled = record.isInstalled

    sealed class DownloadStatus {
        data object NotDownloaded : DownloadStatus()
        data object InProgress : DownloadStatus()
        data object Downloaded : DownloadStatus()
    }
}
