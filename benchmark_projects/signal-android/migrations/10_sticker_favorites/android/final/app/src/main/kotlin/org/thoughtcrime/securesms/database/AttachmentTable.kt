/* Port of database/AttachmentTable (v8.33.2), reduced to the sticker attachment queries of this slice. */
package org.thoughtcrime.securesms.database

import org.thoughtcrime.securesms.dependencies.AppDependencies
import org.thoughtcrime.securesms.sdk.SqlDatabase
import java.io.IOException

class StickerLocator(val packId: String, val packKey: String, val stickerId: Int, val emoji: String)

class DatabaseAttachment(val attachmentId: Long, val contentType: String?, val dataFile: String, val stickerLocator: StickerLocator?)

class AttachmentTable(private val database: SqlDatabase) {
    companion object {
        const val TABLE_NAME = "attachment"
        const val ID = "_id"
        const val CONTENT_TYPE = "content_type"
        const val DATA_FILE = "data_file"
        const val TRANSFER_STATE = "transfer_state"
        const val QUOTE = "quote"
        const val STICKER_PACK_ID = "sticker_pack_id"
        const val STICKER_PACK_KEY = "sticker_pack_key"
        const val STICKER_ID = "sticker_id"
        const val STICKER_EMOJI = "sticker_emoji"
        const val TRANSFER_PROGRESS_DONE = 0
    }

    private val rows get() = database.table(TABLE_NAME).rows

    fun getDownloadedStickerAttachment(stickerPackId: String, stickerId: Int): DatabaseAttachment? {
        return rows
            .filter {
                it[STICKER_PACK_ID] == stickerPackId && (it[STICKER_ID] as? Number)?.toInt() == stickerId &&
                    (it[QUOTE] as? Number ?: 0).toInt() == 0 && it[DATA_FILE] != null &&
                    (it[TRANSFER_STATE] as? Number ?: 0).toInt() == TRANSFER_PROGRESS_DONE
            }
            .maxByOrNull { (it[ID] as Number).toLong() }
            ?.toAttachment()
    }

    /** Distinct (pack id, pack key) of sticker attachments whose pack has no rows in the sticker table. */
    fun getUnavailableStickerPacks(): List<Pair<String, String>> {
        val stickerPackIds = database.table(StickerTables.Sticker.TABLE_NAME).rows.mapNotNull { it[StickerTables.Sticker.PACK_ID] as? String }.toSet()
        return rows
            .filter { it[STICKER_PACK_ID] is String && it[STICKER_PACK_KEY] is String && it[STICKER_PACK_ID] !in stickerPackIds }
            .map { it[STICKER_PACK_ID] as String to it[STICKER_PACK_KEY] as String }
            .distinct()
    }

    /** Pack ids referenced by sticker attachments. */
    fun getStickerPackIds(): Set<String> = rows.mapNotNull { it[STICKER_PACK_ID] as? String }.toSet()

    @Throws(IOException::class)
    fun getAttachmentStream(attachment: DatabaseAttachment): String = AppDependencies.blobStore.read(attachment.dataFile)

    private fun Map<String, Any?>.toAttachment(): DatabaseAttachment {
        val locator = (this[STICKER_PACK_ID] as? String)?.let { packId ->
            StickerLocator(packId, this[STICKER_PACK_KEY] as? String ?: "", (this[STICKER_ID] as Number).toInt(), this[STICKER_EMOJI] as? String ?: "")
        }
        return DatabaseAttachment((this[ID] as Number).toLong(), this[CONTENT_TYPE] as? String, this[DATA_FILE] as String, locator)
    }
}

