/* Port of stickers/manage/StickerManagementRepository (v8.33.2). Handles the retrieval and modification of sticker pack data. */
package org.thoughtcrime.securesms.stickers.manage

import org.thoughtcrime.securesms.database.DatabaseObserver
import org.thoughtcrime.securesms.database.SignalDatabase
import org.thoughtcrime.securesms.database.model.StickerPackId
import org.thoughtcrime.securesms.database.model.StickerPackKey
import org.thoughtcrime.securesms.database.model.StickerPackRecord
import org.thoughtcrime.securesms.dependencies.AppDependencies
import org.thoughtcrime.securesms.jobs.MultiDeviceStickerPackOperationJob
import org.thoughtcrime.securesms.jobs.StickerPackDownloadJob
import org.thoughtcrime.securesms.keyvalue.SignalStore
import org.thoughtcrime.securesms.stickers.BlessedPacks

fun interface Subscription {
    fun close()
}

object StickerManagementRepository {

    /** Emits the sticker packs along with any updates (on the main thread). */
    fun getStickerPacks(onResult: (StickerPacksResult) -> Unit): Subscription {
        val emit = {
            deleteOrphanedStickerPacks()
            val result = loadStickerPacks()
            AppDependencies.mainScheduler.post { onResult(result) }
        }
        val stickersDbObserver = DatabaseObserver.Observer { emit() }

        AppDependencies.databaseObserver.registerStickerPackObserver(stickersDbObserver)
        AppDependencies.backgroundExecutor.execute { emit() }
        return Subscription { AppDependencies.databaseObserver.unregisterObserver(stickersDbObserver) }
    }

    private fun loadStickerPacks(): StickerPacksResult {
        val installedPacks = mutableListOf<StickerPackRecord>()
        val availablePacks = mutableListOf<StickerPackRecord>()
        val blessedPacks = mutableListOf<StickerPackRecord>()
        val sortOrderById = mutableMapOf<StickerPackId, Int>()

        SignalDatabase.stickers.getAllStickerPacks().forEachIndexed { index, record ->
            when {
                BlessedPacks.contains(record.packId) -> blessedPacks.add(record)
                record.isInstalled -> installedPacks.add(record)
                !record.isHidden -> availablePacks.add(record)
            }
            sortOrderById[StickerPackId(record.packId)] = index
        }

        return StickerPacksResult(installedPacks, availablePacks, blessedPacks, sortOrderById)
    }

    fun deleteOrphanedStickerPacks() {
        SignalDatabase.stickers.deleteOrphanedPacks()
    }

    fun fetchUnretrievedReferencePacks() {
        SignalDatabase.attachments.getUnavailableStickerPacks().forEach { (packId, packKey) ->
            AppDependencies.jobManager.add(StickerPackDownloadJob.forReference(packId, packKey))
        }
    }

    fun uninstallStickerPacks(packKeysById: Map<StickerPackId, StickerPackKey>) {
        SignalDatabase.stickers.uninstallPacks(packIds = packKeysById.keys)

        if (SignalStore.account.isMultiDevice) {
            packKeysById.forEach { (packId, packKey) ->
                AppDependencies.jobManager.add(MultiDeviceStickerPackOperationJob(packId.value, packKey.value, MultiDeviceStickerPackOperationJob.Type.REMOVE))
            }
        }
    }

    fun hideStickerPack(packId: StickerPackId, packKey: StickerPackKey) {
        val uninstalled = SignalDatabase.stickers.hidePack(packId)

        if (uninstalled && SignalStore.account.isMultiDevice) {
            AppDependencies.jobManager.add(MultiDeviceStickerPackOperationJob(packId.value, packKey.value, MultiDeviceStickerPackOperationJob.Type.REMOVE))
        }
    }

    fun unhideStickerPack(packId: StickerPackId) {
        SignalDatabase.stickers.unhidePack(packId)
    }
}

data class StickerPacksResult(
    val installedPacks: List<StickerPackRecord>,
    val availablePacks: List<StickerPackRecord>,
    val blessedPacks: List<StickerPackRecord>,
    val sortOrderByPackId: Map<StickerPackId, Int>
)
