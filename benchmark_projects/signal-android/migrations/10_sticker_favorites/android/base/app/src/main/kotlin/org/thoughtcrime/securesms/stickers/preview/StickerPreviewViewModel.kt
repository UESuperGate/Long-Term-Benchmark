/* Port of stickers/preview/StickerPreviewViewModel (v8.30.3), before sticker favorites. */
package org.thoughtcrime.securesms.stickers.preview

data class StickerPreviewState(val packId: String)

class StickerPreviewViewModel(
    val packId: String,
    @Suppress("unused") val packKey: String,
    @Suppress("unused") val stickerId: Int
) {
    val state: StickerPreviewState = StickerPreviewState(packId)
}
