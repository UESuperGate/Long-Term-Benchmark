package org.signal.core.models.media

data class TransformProperties(
    val skipTransform: Boolean = false,
    val videoTrim: Boolean = false,
    val videoTrimStartTimeUs: Long = 0L,
    val videoTrimEndTimeUs: Long = 0L,
    val sentMediaQuality: Int = 0,
    val mp4FastStart: Boolean = false,
    val videoMuted: Boolean = false
)

data class Media(
    val uri: String,
    val contentType: String,
    val date: Long = 0L,
    val width: Int = 0,
    val height: Int = 0,
    val size: Long = 0L,
    val duration: Long = 0L,
    val isBorderless: Boolean = false,
    val isVideoGif: Boolean = false,
    val bucketId: String? = null,
    val caption: String? = null,
    val transformProperties: TransformProperties? = null,
    val fileName: String? = null
)

object ContentTypeUtil {
    fun isVideoType(contentType: String?): Boolean = contentType?.startsWith("video/") == true
    fun isImageType(contentType: String?): Boolean = contentType?.startsWith("image/") == true
    fun isGif(contentType: String?): Boolean = contentType == "image/gif"
    fun isDocumentType(contentType: String?): Boolean = contentType == "application/pdf" || contentType == "application/octet-stream"
}
