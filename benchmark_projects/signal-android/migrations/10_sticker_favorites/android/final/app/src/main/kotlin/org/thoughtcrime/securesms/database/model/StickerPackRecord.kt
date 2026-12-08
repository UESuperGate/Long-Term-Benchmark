/* Port of database/model/StickerPackRecord (v8.33.2). */
package org.thoughtcrime.securesms.database.model

import org.signal.core.models.database.StickerRecord

data class StickerPackRecord(
    @JvmField val packId: String,
    @JvmField val packKey: String,
    @JvmField val title: String,
    @JvmField val author: String,
    @JvmField val cover: StickerRecord,
    @JvmField val isInstalled: Boolean,
    @JvmField val isHidden: Boolean = false
)

data class InstalledStickerPackSyncRecord(
    val packId: StickerPackId,
    val packKey: StickerPackKey,
    val position: Int,
    val installed: Boolean,
    val deletedTimestampMs: Long,
    val storageServiceId: String?
)

@JvmInline
value class StickerPackId(val value: String)

@JvmInline
value class StickerPackKey(val value: String)
