/*
 * Port of database/StickerTables (v8.33.2). The SQL queries are evaluated over the rows of the `sticker_pack` and
 * `sticker` tables; files go through the blob store. Storage-service record processing and archive import/export are
 * not part of this slice.
 */
package org.thoughtcrime.securesms.database

import org.signal.core.models.database.StickerRecord
import org.thoughtcrime.securesms.database.model.InstalledStickerPackSyncRecord
import org.thoughtcrime.securesms.database.model.StickerPackId
import org.thoughtcrime.securesms.database.model.StickerPackKey
import org.thoughtcrime.securesms.database.model.StickerPackRecord
import org.thoughtcrime.securesms.dependencies.AppDependencies
import org.thoughtcrime.securesms.jobs.StickerDownloadJob
import org.thoughtcrime.securesms.jobs.StickerPackDownloadJob
import org.thoughtcrime.securesms.sdk.SqlDatabase
import org.thoughtcrime.securesms.stickers.BlessedPacks
import org.thoughtcrime.securesms.storage.StorageSyncHelper
import java.io.IOException

typealias Row = MutableMap<String, Any?>

class StickerTables(private val database: SqlDatabase) {

    companion object {
        const val MAX_FAVORITES = 500
    }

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
        const val FAVORITED_AT: String = "favorited_at"
        const val UNFAVORITED_AT: String = "unfavorited_at"
        const val STORAGE_SERVICE_ID: String = "storage_service_id"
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
        const val HIDDEN: String = "hidden"
        const val UNHIDDEN_TIMESTAMP_MS: String = "unhidden_timestamp_ms"
        const val HIDDEN_STORAGE_SERVICE_ID: String = "hidden_storage_service_id"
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

    // --- reads ---

    private fun Map<String, Any?>.readStickerRecord(): StickerRecord {
        val pack = packRow(str(Sticker.PACK_ID)!!)
        return StickerRecord(
            rowId = long(Sticker.ID),
            packId = str(Sticker.PACK_ID)!!,
            packKey = pack?.str(Pack.PACK_KEY) ?: "",
            stickerId = int(Sticker.STICKER_ID),
            emoji = str(Sticker.EMOJI) ?: "",
            contentType = str(Sticker.CONTENT_TYPE) ?: "",
            isCover = int(Sticker.COVER) == 1,
            favoritedAt = long(Sticker.FAVORITED_AT)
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
            isInstalled = pack.int(Pack.INSTALLED) == 1,
            isHidden = pack.int(Pack.HIDDEN) == 1
        )
    }

    private fun isInstalledOrFavorited(row: Map<String, Any?>): Boolean =
        packRow(row.str(Sticker.PACK_ID)!!)?.int(Pack.INSTALLED) == 1 || row.long(Sticker.FAVORITED_AT) > 0

    /** One cover row per pack, ordered by position then pack id. */
    private fun coverRows(where: (Row, Row) -> Boolean): List<StickerPackRecord> {
        return stickers.rows
            .filter { it.int(Sticker.COVER) == 1 }
            .mapNotNull { cover -> packRow(cover.str(Sticker.PACK_ID)!!)?.let { pack -> cover to pack } }
            .filter { (cover, pack) -> where(cover, pack) }
            .distinctBy { (cover, _) -> cover.str(Sticker.PACK_ID) }
            .sortedWith(compareBy({ it.second.int(Pack.POSITION) }, { it.second.str(Pack.PACK_ID) }))
            .map { (cover, _) -> cover.readStickerPackRecord() }
    }

    fun getSticker(packId: String, stickerId: Int, isCover: Boolean): StickerRecord? =
        stickerRow(packId, stickerId, isCover)?.readStickerRecord()

    fun getStickerPack(packId: String): StickerPackRecord? =
        stickerRows(packId).firstOrNull { it.int(Sticker.COVER) == 1 }?.takeIf { packRow(packId) != null }?.readStickerPackRecord()

    fun getInstalledStickerPacks(): List<StickerPackRecord> = coverRows { _, pack -> pack.int(Pack.INSTALLED) == 1 }

    fun getAllStickerPacks(): List<StickerPackRecord> = coverRows { _, _ -> true }

    fun getStickersForPack(packId: String): List<StickerRecord> =
        stickerRows(packId).filter { it.int(Sticker.COVER) == 0 }.sortedBy { it.int(Sticker.STICKER_ID) }.map { it.readStickerRecord() }

    fun getRecentlyUsedStickers(limit: Int): List<StickerRecord> =
        stickers.rows
            .filter { it.long(Sticker.LAST_USED) > 0 && it.int(Sticker.COVER) == 0 && isInstalledOrFavorited(it) }
            .sortedByDescending { it.long(Sticker.LAST_USED) }
            .take(limit)
            .map { it.readStickerRecord() }

    fun getFavoriteStickers(): List<StickerRecord> =
        stickers.rows
            .filter { it.long(Sticker.FAVORITED_AT) > 0 && it.int(Sticker.COVER) == 0 && (it.str(Sticker.FILE_PATH) ?: "") != "" }
            .sortedByDescending { it.long(Sticker.FAVORITED_AT) }
            .map { it.readStickerRecord() }

    fun getStickersByEmoji(emoji: String): List<StickerRecord> =
        stickers.rows
            .filter {
                it.int(Sticker.COVER) == 0 &&
                    (it.str(Sticker.EMOJI) ?: "").contains(emoji) &&
                    isInstalledOrFavorited(it)
            }
            .sortedWith(compareBy({ it.str(Sticker.PACK_ID) ?: "" }, { it.int(Sticker.STICKER_ID) }))
            .map { it.readStickerRecord() }

    fun clearRecentlyUsedStickers() {
        stickers.rows.forEach { it[Sticker.LAST_USED] = 0L }
        notifyStickerListeners()
    }

    fun isPackInstalled(packId: String): Boolean = getStickerPack(packId)?.isInstalled ?: false

    fun isPackAvailableAsReference(packId: String): Boolean = stickerRows(packId).any { it.int(Sticker.COVER) == 1 }

    fun updateStickerLastUsedTime(packId: String, stickerId: Int, lastUsed: Long) {
        stickerRow(packId, stickerId, cover = false)?.put(Sticker.LAST_USED, lastUsed)
        notifyStickerListeners()
        notifyStickerPackListeners()
    }

    fun getFavoriteCount(): Int = stickers.rows.count { it.long(Sticker.FAVORITED_AT) > 0 && it.int(Sticker.COVER) == 0 }

    /** Whether the sticker is favorited, or null if it doesn't exist */
    fun isFavorite(packId: String, stickerId: Int): Boolean? = stickerRow(packId, stickerId, cover = false)?.let { it.long(Sticker.FAVORITED_AT) > 0 }

    fun hasStickerFile(packId: String, stickerId: Int): Boolean =
        stickerRow(packId, stickerId, cover = false)?.let { (it.str(Sticker.FILE_PATH) ?: "") != "" } ?: false

    // --- favorites ---

    /** Sets favorite status of a sticker when you know it's there. If it's not, see [insertFavorite] */
    fun setFavorite(packId: String, stickerId: Int, isFavorite: Boolean) {
        val now = now()
        val row = stickerRow(packId, stickerId, cover = false)

        if (row != null) {
            row[Sticker.FAVORITED_AT] = if (isFavorite) now else 0L
            row[Sticker.UNFAVORITED_AT] = if (isFavorite) 0L else now
            row[Sticker.STORAGE_SERVICE_ID] = StorageSyncHelper.generateKey()
            StorageSyncHelper.scheduleSyncForDataChange()
        }

        notifyStickerListeners()
    }

    /** Inserts a favorited sticker that has not been downloaded (eg from an incoming message). If the stickers already exists, use [setFavorite] */
    @Throws(IOException::class)
    fun insertFavorite(packId: String, packKey: String, stickerId: Int, emoji: String, contentType: String?, data: String) {
        val filePath = AppDependencies.blobStore.write(data)
        val now = now()

        // Temporarily insert pack stub, download pack below.
        if (packRow(packId) == null) {
            packs.insert(mapOf(Pack.PACK_ID to packId, Pack.PACK_KEY to packKey, Pack.PACK_TITLE to "", Pack.PACK_AUTHOR to "", Pack.INSTALLED to 0))
        }

        // Updates pack key in case it was cleared from an unfavorited storage service sticker
        packRow(packId)?.let { if ((it.str(Pack.PACK_KEY) ?: "") == "") it[Pack.PACK_KEY] = packKey }

        // Writes new file into sticker, removes old one if exists
        val existing = stickerRow(packId, stickerId, cover = false)
        val existingFilePath: String? = existing?.str(Sticker.FILE_PATH)

        val values = mapOf(
            Sticker.EMOJI to emoji,
            Sticker.CONTENT_TYPE to contentType,
            Sticker.FILE_PATH to filePath,
            Sticker.FAVORITED_AT to now,
            Sticker.UNFAVORITED_AT to 0L,
            Sticker.STORAGE_SERVICE_ID to StorageSyncHelper.generateKey()
        )

        if (existing != null) {
            existing.putAll(values)
        } else {
            stickers.insert(values + mapOf(Sticker.PACK_ID to packId, Sticker.STICKER_ID to stickerId, Sticker.COVER to 0))
        }

        if (!isPackAvailableAsReference(packId)) {
            AppDependencies.jobManager.add(StickerPackDownloadJob.forReference(packId, packKey))
        }

        if (existingFilePath.isNullOrEmpty()) {
            AppDependencies.jobManager.add(StickerDownloadJob.forFavorite(packId, packKey, stickerId, emoji, contentType))
        } else {
            AppDependencies.blobStore.delete(existingFilePath)
        }

        StorageSyncHelper.scheduleSyncForDataChange()
        notifyStickerListeners()
    }

    // --- packs ---

    /** Hides the pack, uninstalling if it was previously installed. Returns true if the pack was uninstalled. */
    fun hidePack(packId: StickerPackId): Boolean {
        val uninstalled = updatePackInstalled(packId.value, installed = false)
        if (uninstalled) {
            deleteStickersInPackExceptCoverAndFavorites(packId.value)
        }

        val pack = packRow(packId.value)?.takeIf { it.int(Pack.HIDDEN) == 0 }
        val hidden = if (pack != null) {
            pack[Pack.HIDDEN] = 1
            pack[Pack.UNHIDDEN_TIMESTAMP_MS] = 0L
            pack[Pack.HIDDEN_STORAGE_SERVICE_ID] = StorageSyncHelper.generateKey()
            true
        } else {
            false
        }

        if (uninstalled || hidden) {
            StorageSyncHelper.scheduleSyncForDataChange()
        }

        if (uninstalled) {
            notifyStickerListeners()
        }

        notifyStickerPackListeners()
        return uninstalled
    }

    fun unhidePack(packId: StickerPackId) {
        val unhidden = markPackUnhidden(packId.value)

        if (unhidden) {
            StorageSyncHelper.scheduleSyncForDataChange()
            notifyStickerPackListeners()
        }
    }

    fun deleteOrphanedPacks() {
        val attachmentPackIds = SignalDatabase.attachments.getStickerPackIds()
        val syncedStickerPackIds = stickers.rows.filter { it[Sticker.STORAGE_SERVICE_ID] != null }.mapNotNull { it.str(Sticker.PACK_ID) }.toSet()

        val orphans = packs.rows
            .filter {
                it.int(Pack.INSTALLED) == 0 &&
                    it[Pack.STORAGE_SERVICE_ID] == null &&
                    it[Pack.HIDDEN_STORAGE_SERVICE_ID] == null &&
                    it.str(Pack.PACK_ID) !in attachmentPackIds &&
                    it.str(Pack.PACK_ID) !in syncedStickerPackIds
            }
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
            deleteStickersInPackExceptCoverAndFavorites(packId.value)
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

    /** @return True if the pack transitioned into the given installed state, otherwise false. */
    private fun updatePackInstalled(packId: String, installed: Boolean): Boolean {
        val existing = getInstalledPackForStorageSync(StickerPackId(packId))

        if (existing != null && existing.installed == installed) {
            return false
        }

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

        if (installed) {
            markPackUnhidden(packId)
        }

        return true
    }

    private fun markPackUnhidden(packId: String): Boolean {
        val pack = packRow(packId)?.takeIf { it.int(Pack.HIDDEN) == 1 } ?: return false
        pack[Pack.HIDDEN] = 0
        pack[Pack.UNHIDDEN_TIMESTAMP_MS] = now()
        pack[Pack.HIDDEN_STORAGE_SERVICE_ID] = StorageSyncHelper.generateKey()
        return true
    }

    private fun deleteSticker(row: Map<String, Any?>) {
        stickers.delete(row)
        row.str(Sticker.FILE_PATH)?.takeIf { it.isNotBlank() }?.let { AppDependencies.blobStore.delete(it) }
    }

    private fun deletePack(packId: String) {
        stickerRows(packId)
            .filter { it.long(Sticker.FAVORITED_AT) == 0L && it[Sticker.STORAGE_SERVICE_ID] == null }
            .forEach { deleteSticker(it) }
        packRow(packId)?.let { packs.delete(it) }
    }

    private fun deleteStickersInPackExceptCoverAndFavorites(packId: String) {
        stickerRows(packId)
            .filter { it.int(Sticker.COVER) == 0 && it.long(Sticker.FAVORITED_AT) == 0L && it[Sticker.STORAGE_SERVICE_ID] == null }
            .forEach { deleteSticker(it) }
    }

    private fun notifyStickerListeners() = AppDependencies.databaseObserver.notifyStickerObservers()

    private fun notifyStickerPackListeners() = AppDependencies.databaseObserver.notifyStickerPackObservers()
}
