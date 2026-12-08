/* Port of core/models/database/StickerRecord (v8.33.2). */
package org.signal.core.models.database

data class StickerRecord(
    @JvmField val rowId: Long,
    @JvmField val packId: String,
    @JvmField val packKey: String,
    @JvmField val stickerId: Int,
    @JvmField val emoji: String,
    @JvmField val contentType: String,
    @JvmField val isCover: Boolean,
    @JvmField val favoritedAt: Long = 0
) {
    /** `PartAuthorityUris.getStickerUri(rowId)`. */
    @JvmField
    val uri: String = "content://org.thoughtcrime.securesms/sticker/$rowId"

    @JvmField
    val isFavorite: Boolean = favoritedAt > 0
}
