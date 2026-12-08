package org.signal.mediasend

import org.signal.core.models.media.Media
import org.signal.core.models.media.ContentTypeUtil
import java.util.Locale
import kotlin.math.roundToInt

enum class SentMediaQuality(val code: Int) {
    STANDARD(0),
    HIGH(1);

    companion object {
        fun fromString(raw: String): SentMediaQuality =
            if (raw.uppercase(Locale.US) == "HIGH") HIGH else STANDARD
    }
}

enum class ViewOnceToggleState {
    OFF,
    ONCE;

    fun next(): ViewOnceToggleState = if (this == OFF) ONCE else OFF
}

enum class MediaSendRoute(val routeName: String) {
    CAMERA("Capture.Camera"),
    EDIT("Edit"),
    CLOSED("Closed")
}

data class QualityTier(
    val resolution: Int,
    val videoBitrateMbps: Float,
    val audioBitrateKbps: Int,
    val maxDurationSec: Int
)

object TranscodingConfig {
    fun getQualityTier(tiers: List<QualityTier>, durationMs: Long): QualityTier {
        val sorted = tiers.sortedBy { it.maxDurationSec }
        val durationSec = durationMs / 1000L
        return sorted.firstOrNull { durationSec <= it.maxDurationSec }
            ?: sorted.lastOrNull()
            ?: QualityTier(480, 1.0f, 128, 900)
    }

    fun calculateMaxVideoUploadDurationInSeconds(tiers: List<QualityTier>, durationMs: Long): Int {
        return getQualityTier(tiers, durationMs).maxDurationSec
    }
}

class TranscodingQuality private constructor(
    val targetVideoBitRate: Int,
    val targetAudioBitRate: Int,
    private val durationMs: Long
) {
    val targetTotalBitRate: Int = targetVideoBitRate + targetAudioBitRate
    val byteCountEstimate: Int = ((targetTotalBitRate / 8f) * (durationMs / 1000f)).toInt()

    companion object {
        fun createFromQualityTiers(tiers: List<QualityTier>, durationMs: Long): TranscodingQuality {
            val tier = TranscodingConfig.getQualityTier(tiers, durationMs)
            return TranscodingQuality(
                targetVideoBitRate = (tier.videoBitrateMbps * 1_000_000f).toInt(),
                targetAudioBitRate = tier.audioBitrateKbps * 1000,
                durationMs = durationMs
            )
        }
    }
}

fun formatDurationAsClock(durationUs: Long): String {
    val totalSec = (durationUs / 1_000_000L).coerceAtLeast(0L)
    val hours = totalSec / 3600L
    val minutes = (totalSec % 3600L) / 60L
    val seconds = totalSec % 60L
    return if (hours > 0L) {
        String.format(Locale.US, "%d:%02d:%02d", hours, minutes, seconds)
    } else {
        String.format(Locale.US, "%d:%02d", minutes, seconds)
    }
}

fun formatBytesUnitString(bytes: Int): String {
    return when {
        bytes >= 1_000_000 -> String.format(Locale.US, "%.1f MB", bytes / 1_000_000.0)
        bytes >= 1_000 -> "${(bytes / 1000f).roundToInt()} KB"
        else -> "$bytes B"
    }
}

data class VideoTrimData(
    val isDurationEdited: Boolean = false,
    val totalInputDurationUs: Long = 0L,
    val startTimeUs: Long = 0L,
    val endTimeUs: Long = 0L,
    val isMuted: Boolean = false
) {
    val durationUs: Long get() = (endTimeUs - startTimeUs).coerceAtLeast(0L)
}

sealed class EditorState(val kind: String) {
    data class VideoTrim(
        val videoTrimData: VideoTrimData,
        val maxDurationUs: Long = 0L
    ) : EditorState("VideoTrim") {
        val clipDurationUs: Long get() = videoTrimData.endTimeUs - videoTrimData.startTimeUs

        fun clampToMaxDuration(maxDurationUs: Long, preserveStartTime: Boolean): VideoTrim {
            if (clipDurationUs <= maxDurationUs) {
                return copy(maxDurationUs = maxDurationUs)
            }
            return VideoTrim(
                videoTrimData = videoTrimData.copy(
                    isDurationEdited = true,
                    startTimeUs = if (!preserveStartTime) videoTrimData.endTimeUs - maxDurationUs else videoTrimData.startTimeUs,
                    endTimeUs = if (preserveStartTime) videoTrimData.startTimeUs + maxDurationUs else videoTrimData.endTimeUs
                ),
                maxDurationUs = maxDurationUs
            )
        }

        companion object {
            fun forVideo(durationUs: Long, maxDurationUs: Long): VideoTrim {
                val data = if (durationUs <= maxDurationUs) {
                    VideoTrimData(false, durationUs, 0L, durationUs)
                } else {
                    VideoTrimData(true, durationUs, 0L, maxDurationUs)
                }
                return VideoTrim(data, maxDurationUs)
            }
        }
    }

    data object VideoGif : EditorState("VideoGif")
    data object Gif : EditorState("Gif")
    data class Document(val fileName: String?, val fileSize: Long, val extension: String) : EditorState("Document")
    data class Image(val hasEdits: Boolean = false) : EditorState("Image")
}

sealed interface MediaFilterError {
    data class ItemTooLarge(val media: Media?) : MediaFilterError
    data class ItemInvalidType(val media: Media?) : MediaFilterError
    data class TooManyItems(val max: Int) : MediaFilterError
}

data class MediaFilterResult(
    val filteredMedia: List<Media>,
    val error: MediaFilterError?
)

object MediaValidator {
    fun filterMedia(media: List<Media>, maxSelection: Int): MediaFilterResult {
        val valid = media.filter { m ->
            ContentTypeUtil.isImageType(m.contentType) ||
                ContentTypeUtil.isVideoType(m.contentType) ||
                ContentTypeUtil.isGif(m.contentType) ||
                ContentTypeUtil.isDocumentType(m.contentType)
        }
        val error = if (valid.size > maxSelection) MediaFilterError.TooManyItems(maxSelection) else null
        return MediaFilterResult(valid.take(maxSelection), error)
    }
}
