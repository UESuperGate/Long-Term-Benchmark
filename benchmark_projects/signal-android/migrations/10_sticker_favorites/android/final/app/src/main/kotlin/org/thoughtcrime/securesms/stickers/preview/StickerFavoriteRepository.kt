/* Port of stickers/preview/StickerFavoriteRepository (v8.33.2). Functions related to favoriting/unfavoriting a sticker. */
package org.thoughtcrime.securesms.stickers.preview

import org.thoughtcrime.securesms.database.SignalDatabase
import org.thoughtcrime.securesms.database.StickerTables
import java.io.IOException

object StickerFavoriteRepository {

    /** Returns the favorite status of a sticker. If a sticker can't be found, it defaults to false. */
    fun isFavorite(packId: String, stickerId: Int): Boolean {
        return SignalDatabase.stickers.isFavorite(packId, stickerId) ?: false
    }

    /** Sets the favorite status of a sticker. If the sticker has no local file, it is copied from a downloaded attachment. */
    fun setFavorite(packId: String, packKey: String, stickerId: Int, favorited: Boolean): SetFavoriteResult {
        val isFavorite = SignalDatabase.stickers.isFavorite(packId, stickerId)
        val isMissingStickerFile = !SignalDatabase.stickers.hasStickerFile(packId, stickerId)

        if (favorited && isFavorite != true && SignalDatabase.stickers.getFavoriteCount() >= StickerTables.MAX_FAVORITES) {
            return SetFavoriteResult.LIMIT_REACHED
        }

        if (isFavorite != null && (!favorited || !isMissingStickerFile)) {
            SignalDatabase.stickers.setFavorite(packId, stickerId, favorited)
            return SetFavoriteResult.SUCCESS
        } else {
            val attachment = SignalDatabase.attachments.getDownloadedStickerAttachment(packId, stickerId)
                ?: return SetFavoriteResult.FAILURE

            return try {
                val data = SignalDatabase.attachments.getAttachmentStream(attachment)
                SignalDatabase.stickers.insertFavorite(
                    packId = packId,
                    packKey = packKey,
                    stickerId = stickerId,
                    emoji = attachment.stickerLocator?.emoji ?: "",
                    contentType = attachment.contentType,
                    data = data
                )
                SetFavoriteResult.SUCCESS
            } catch (e: IOException) {
                SetFavoriteResult.FAILURE
            }
        }
    }

    enum class SetFavoriteResult {
        SUCCESS,
        LIMIT_REACHED,
        FAILURE
    }
}
