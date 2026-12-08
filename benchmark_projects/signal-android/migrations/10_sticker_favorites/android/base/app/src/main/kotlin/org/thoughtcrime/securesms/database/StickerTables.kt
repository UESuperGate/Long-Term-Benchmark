/* Port of database/StickerTables (v8.30.3), before sticker favorites and hidden packs. */
package org.thoughtcrime.securesms.database

import org.signal.core.models.database.StickerRecord
import org.thoughtcrime.securesms.database.model.InstalledStickerPackSyncRecord
import org.thoughtcrime.securesms.database.model.StickerPackId
import org.thoughtcrime.securesms.database.model.StickerPackKey
import org.thoughtcrime.securesms.database.model.StickerPackRecord
import org.thoughtcrime.securesms.dependencies.AppDependencies
import org.thoughtcrime.securesms.sdk.SqlDatabase
import org.thoughtcrime.securesms.stickers.BlessedPacks
import org.thoughtcrime.securesms.storage.StorageSyncHelper

typealias Row = MutableMap<String, Any?>

class StickerTables(private val database: SqlDatabase) {

    object Sticker {
        const val TABLE_NAME: String = "sticker"
        const val ID: String = "_id"
        const val PACK_ID: String = "pack_id"
        const val STICKER_ID = "sticker_id"
        const val EMOJI: String = "emoji"
        const val CONTENT_TYPE: String = "content_type"
        const val COVER: String = "cover"
        const val LAST_USED = "last_used"
        const val FILE_PATH: String = "file_path"
    }

    object Pack {
        const val TABLE_NAME: String = "sticker_pack"
        const val ID: String = "_id"
        const val PACK_ID: String = "pack_id"
        const val PACK_KEY: String = "pack_key"
        const val PACK_TITLE: String = "pack_title"
        const val PACK_AUTHOR: String = "pack_author"
        const val INSTALLED: String = "installed"
        const val POSITION: String = "position"
        const val STORAGE_SERVICE_ID: String = "storage_service_id"
        const val DELETED_TIMESTAMP_MS: String = "deleted_timestamp_ms"
    }

    private val stickers get() = database.table(Sticker.TABLE_NAME)
    private val packs get() = database.table(Pack.TABLE_NAME)

    private fun Map<String, Any?>.long(column: String): Long = (this[column] as? Number)?.toLong() ?: 0L
    private fun Map<String, Any?>.int(column: String): Int = (this[column] as? Number)?.toInt() ?: 0
    private fun Map<String, Any?>.str(column: String): String? = this[column] as? String

    private fun packRow(packId: String): Row? = packs.rows.firstOrNull { it[Pack.PACK_ID] == packId }
    private fun stickerRows(packId: String) = stickers.rows.filter { it[Sticker.PACK_ID] == packId }
    private fun stickerRow(packId: String, stickerId: Int, cover: Boolean): Row? =
        stickers.rows.firstOrNull { it[Sticker.PACK_ID] == packId && it.int(Sticker.STICKER_ID) == stickerId && it.int(Sticker.COVER) == (if (cover) 1 else 0) }

    private fun now(): Long = AppDependencies.clock.currentTimeMillis()

    private fun Map<String, Any?>.readStickerRecord(): StickerRecord {
        val pack = packRow(str(Sticker.PACK_ID)!!)
        return StickerRecord(
            rowId = long(Sticker.ID),
            packId = str(Sticker.PACK_ID)!!,
            packKey = pack?.str(Pack.PACK_KEY) ?: "",
            stickerId = int(Sticker.STICKER_ID),
            emoji = str(Sticker.EMOJI) ?: "",
            contentType = str(Sticker.CONTENT_TYPE) ?: "",
            isCover = int(Sticker.COVER) == 1
        )
    }

    private fun Map<String, Any?>.readStickerPackRecord(): StickerPackRecord {
        val pack = packRow(str(Sticker.PACK_ID)!!)!!
        return StickerPackRecord(
            packId = pack.str(Pack.PACK_ID)!!,
            packKey = pack.str(Pack.PACK_KEY) ?: "",
            title = pack.str(Pack.PACK_TITLE) ?: "",
            author = pack.str(Pack.PACK_AUTHOR) ?: "",
            cover = readStickerRecord(),
            isInstalled = pack.int(Pack.INSTALLED) == 1
        )
    }

    private fun isInstalled(row: Map<String, Any?>): Boolean =
        packRow(row.str(Sticker.PACK_ID)!!)?.int(Pack.INSTALLED) == 1

    private fun coverRows(where: (Row, Row) -> Boolean): List<StickerPackRecord> {
        return stickers.rows
            .filter { it.int(Sticker.COVER) == 1 }
            .mapNotNull { cover -> packRow(cover.str(Sticker.PACK_ID)!!)?.let { pack -> cover to pack } }
            .filter { (cover, pack) -> where(cover, pack) }
            .distinctBy { (cover, _) -> cover.str(Sticker.PACK_ID) }
            .sortedWith(compareBy({ it.second.int(Pack.POSITION) }, { it.second.str(Pack.PACK_ID) }))
            .map { (cover, _) -> cover.readStickerPackRecord() }
    }

    fun getStickerPack(packId: String): StickerPackRecord? =
        stickerRows(packId).firstOrNull { it.int(Sticker.COVER) == 1 }?.takeIf { packRow(packId) != null }?.readStickerPackRecord()

    fun getInstalledStickerPacks(): List<StickerPackRecord> = coverRows { _, pack -> pack.int(Pack.INSTALLED) == 1 }

    fun getAllStickerPacks(): List<StickerPackRecord> = coverRows { _, _ -> true }

    fun getStickersForPack(packId: String): List<StickerRecord> =
        stickerRows(packId).filter { it.int(Sticker.COVER) == 0 }.sortedBy { it.int(Sticker.STICKER_ID) }.map { it.readStickerRecord() }

    fun getRecentlyUsedStickers(limit: Int): List<StickerRecord> =
        stickers.rows
            .filter { it.long(Sticker.LAST_USED) > 0 && it.int(Sticker.COVER) == 0 && isInstalled(it) }
            .sortedByDescending { it.long(Sticker.LAST_USED) }
            .take(limit)
            .map { it.readStickerRecord() }

    fun getStickersByEmoji(emoji: String): List<StickerRecord> =
        stickers.rows
            .filter { it.int(Sticker.COVER) == 0 && (it.str(Sticker.EMOJI) ?: "").contains(emoji) && isInstalled(it) }
            .sortedWith(compareBy({ it.str(Sticker.PACK_ID) ?: "" }, { it.int(Sticker.STICKER_ID) }))
            .map { it.readStickerRecord() }

    fun clearRecentlyUsedStickers() {
        stickers.rows.forEach { it[Sticker.LAST_USED] = 0L }
        notifyStickerListeners()
    }

    fun updateStickerLastUsedTime(packId: String, stickerId: Int, lastUsed: Long) {
        stickerRow(packId, stickerId, cover = false)?.put(Sticker.LAST_USED, lastUsed)
        notifyStickerListeners()
        notifyStickerPackListeners()
    }

    fun deleteOrphanedPacks() {
        val attachmentPackIds = SignalDatabase.attachments.getStickerPackIds()
        val orphans = packs.rows
            .filter { it.int(Pack.INSTALLED) == 0 && it[Pack.STORAGE_SERVICE_ID] == null && it.str(Pack.PACK_ID) !in attachmentPackIds }
            .mapNotNull { it.str(Pack.PACK_ID) }
            .filterNot { BlessedPacks.contains(it) }
        orphans.forEach { deletePack(it) }
        if (orphans.isNotEmpty()) {
            notifyStickerPackListeners()
            notifyStickerListeners()
        }
    }

    fun uninstallPacks(packIds: Set<StickerPackId>) {
        var transitioned = false
        packIds.forEach { packId ->
            transitioned = updatePackInstalled(packId.value, installed = false) || transitioned
            deleteStickersInPackExceptCover(packId.value)
        }
        if (transitioned) {
            StorageSyncHelper.scheduleSyncForDataChange()
        }
        notifyStickerPackListeners()
        notifyStickerListeners()
    }

    fun getInstalledPackForStorageSync(packId: StickerPackId): InstalledStickerPackSyncRecord? {
        val pack = packRow(packId.value) ?: return null
        return InstalledStickerPackSyncRecord(
            packId = packId,
            packKey = StickerPackKey(pack.str(Pack.PACK_KEY) ?: ""),
            position = pack.int(Pack.POSITION),
            installed = pack.int(Pack.INSTALLED) == 1,
            deletedTimestampMs = pack.long(Pack.DELETED_TIMESTAMP_MS),
            storageServiceId = pack.str(Pack.STORAGE_SERVICE_ID)
        )
    }

    private fun getNextPosition(): Int =
        packs.rows.filter { it.int(Pack.INSTALLED) == 1 }.maxOfOrNull { it.int(Pack.POSITION) }?.plus(1) ?: 0

    private fun updatePackInstalled(packId: String, installed: Boolean): Boolean {
        val existing = getInstalledPackForStorageSync(StickerPackId(packId))
        if (existing != null && existing.installed == installed) return false
        val pack = packRow(packId) ?: return false
        if (installed) {
            pack[Pack.POSITION] = getNextPosition()
            pack[Pack.INSTALLED] = 1
            pack[Pack.DELETED_TIMESTAMP_MS] = 0L
        } else {
            pack[Pack.INSTALLED] = 0
            pack[Pack.POSITION] = 0
            pack[Pack.DELETED_TIMESTAMP_MS] = now()
        }
        pack[Pack.STORAGE_SERVICE_ID] = StorageSyncHelper.generateKey()
        return true
    }

    private fun deleteSticker(row: Map<String, Any?>) {
        stickers.delete(row)
        row.str(Sticker.FILE_PATH)?.takeIf { it.isNotBlank() }?.let { AppDependencies.blobStore.delete(it) }
    }

    private fun deletePack(packId: String) {
        stickerRows(packId).forEach { deleteSticker(it) }
        packRow(packId)?.let { packs.delete(it) }
    }

    private fun deleteStickersInPackExceptCover(packId: String) {
        stickerRows(packId).filter { it.int(Sticker.COVER) == 0 }.forEach { deleteSticker(it) }
    }

    private fun notifyStickerListeners() = AppDependencies.databaseObserver.notifyStickerObservers()

    private fun notifyStickerPackListeners() = AppDependencies.databaseObserver.notifyStickerPackObservers()
}
