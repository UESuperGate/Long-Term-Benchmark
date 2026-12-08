package org.signal.mediasend.screens.edit.video.trim

import org.signal.mediasend.VideoTrimData
import org.signal.mediasend.formatDurationAsClock
import org.thoughtcrime.securesms.dependencies.AppDependencies
import org.thoughtcrime.securesms.sdk.Cancellable
import org.thoughtcrime.securesms.sdk.ThumbnailCallback
import kotlin.math.abs
import kotlin.math.roundToLong

enum class TrimDragTarget {
    START,
    END,
    PLAYHEAD
}

data class VideoTrimBarPreview(
    val durationUs: Long? = null,
    val thumbnails: List<String?> = emptyList(),
    val playheadUs: Long? = null
)

data class VideoTrimTooltipState(
    val visible: Boolean,
    val handle: TrimDragTarget?,
    val formattedTime: String?,
    val trimmedDurationFormatted: String?,
    val handleCenterX: Double?
)

data class VideoTrimBarState(
    val source: String? = null,
    val durationUs: Long? = null,
    val startUs: Long = 0L,
    val endUs: Long = 0L,
    val playheadUs: Long = 0L,
    val maxRangeUs: Long? = null,
    val thumbnails: List<String?> = emptyList(),
    val activeDrag: TrimDragTarget? = null,
    val pressedHandle: TrimDragTarget? = null,
    val lastPressedHandle: TrimDragTarget? = null
) {
    val isTrimmed: Boolean
        get() = durationUs != null && (startUs > 0L || endUs < durationUs)

    val isDragging: Boolean
        get() = activeDrag != null

    fun tooltipState(barWidthPx: Float): VideoTrimTooltipState {
        val dur = durationUs
        val trimmedFormatted = if (dur != null) {
            formatDurationAsClock((endUs - startUs).coerceAtLeast(0L))
        } else {
            null
        }
        val activeHandle = pressedHandle
        if (dur == null || activeHandle == null || activeHandle == TrimDragTarget.PLAYHEAD) {
            return VideoTrimTooltipState(
                visible = false,
                handle = null,
                formattedTime = null,
                trimmedDurationFormatted = trimmedFormatted,
                handleCenterX = null
            )
        }
        val positionUs = if (activeHandle == TrimDragTarget.START) startUs else endUs
        val centerX = if (barWidthPx > 0f) {
            val geometry = VideoTrimBarGeometry(barWidthPx, 1f)
            val rawCenterX = if (activeHandle == TrimDragTarget.START) {
                geometry.startHandleCenter(geometry.xFor(positionUs, dur)).toDouble()
            } else {
                geometry.endHandleCenter(geometry.xFor(positionUs, dur)).toDouble()
            }
            kotlin.math.round(rawCenterX * 10000.0) / 10000.0
        } else {
            null
        }
        return VideoTrimTooltipState(
            visible = true,
            handle = activeHandle,
            formattedTime = formatDurationAsClock(positionUs),
            trimmedDurationFormatted = trimmedFormatted,
            handleCenterX = centerX
        )
    }
}

sealed interface VideoTrimBarEvents {
    data class SourceChanged(val uri: String) : VideoTrimBarEvents
    data class TrimDataChanged(val uri: String, val videoTrimData: VideoTrimData, val maxDurationUs: Long?) : VideoTrimBarEvents
    data class PreloadChanged(val uris: Set<String>) : VideoTrimBarEvents
    data class PlaybackPositionChanged(val uri: String, val positionUs: Long) : VideoTrimBarEvents
    data class StripMeasured(val widthPx: Int, val heightPx: Int) : VideoTrimBarEvents
    data class HandlePressed(val target: TrimDragTarget) : VideoTrimBarEvents
    data object HandleReleased : VideoTrimBarEvents
    data class DragStarted(val target: TrimDragTarget) : VideoTrimBarEvents
    data class HandleDragged(val target: TrimDragTarget, val positionUs: Long) : VideoTrimBarEvents
    data class PlayheadDragged(val positionUs: Long) : VideoTrimBarEvents
    data class PlayheadTapped(val positionUs: Long) : VideoTrimBarEvents
    data object DragEnded : VideoTrimBarEvents
}

sealed interface VideoTrimBarAction {
    data class TrimChanged(val uri: String, val videoTrimData: VideoTrimData, val editingComplete: Boolean) : VideoTrimBarAction
    data class Seek(val uri: String, val positionUs: Long, val editingComplete: Boolean) : VideoTrimBarAction
}

/** Upstream VideoTrimBarGeometry: maps strip pixels <-> video microseconds. */
class VideoTrimBarGeometry(
    val width: Float,
    density: Float = 1f
) {
    companion object {
        const val BAR_HEIGHT_DP = 56f
        const val PILL_TOP_DP = 4f
        const val PILL_HEIGHT_DP = 48f
        const val PILL_RADIUS_DP = 16f
        const val STRIP_INSET_DP = 20f
        const val STRIP_TOP_DP = 8f
        const val STRIP_HEIGHT_DP = 40f
        const val STRIP_RADIUS_DP = 8f
        const val HANDLE_WIDTH_DP = 4f
        const val HANDLE_HEIGHT_DP = 28f
        const val HANDLE_TOP_DP = 14f
        const val HANDLE_RADIUS_DP = 2f
        const val HANDLE_OFFSET_DP = 10f
        const val PLAYHEAD_WIDTH_DP = 6f
        const val PLAYHEAD_RADIUS_DP = 3f
        const val TOUCH_RADIUS_DP = 24f
    }

    val stripInset: Float = STRIP_INSET_DP * density
    val stripLeft: Float = stripInset
    val stripTop: Float = STRIP_TOP_DP * density
    val stripRight: Float = (width - stripInset).coerceAtLeast(stripInset)
    val stripHeight: Float = STRIP_HEIGHT_DP * density
    val stripWidth: Float = (stripRight - stripLeft).coerceAtLeast(0f)
    private val handleOffset: Float = HANDLE_OFFSET_DP * density
    private val touchRadius: Float = TOUCH_RADIUS_DP * density

    fun xFor(positionUs: Long, durationUs: Long): Float {
        if (durationUs <= 0L) return stripLeft
        return stripLeft + stripWidth * (positionUs.toFloat() / durationUs.toFloat()).coerceIn(0f, 1f)
    }

    fun positionFor(x: Float, durationUs: Long): Long {
        if (stripWidth <= 0f) return 0L
        return (((x - stripLeft) / stripWidth).coerceIn(0f, 1f) * durationUs).roundToLong()
    }

    fun durationFor(distance: Float, durationUs: Long): Long {
        if (stripWidth <= 0f) return 0L
        return ((distance / stripWidth) * durationUs).roundToLong()
    }

    fun startHandleCenter(startX: Float): Float = startX - handleOffset

    fun endHandleCenter(endX: Float): Float = endX + handleOffset

    fun hitTest(x: Float, startUs: Long, endUs: Long, durationUs: Long): TrimDragTarget {
        val startDistance = abs(x - startHandleCenter(xFor(startUs, durationUs)))
        val endDistance = abs(x - endHandleCenter(xFor(endUs, durationUs)))
        return when {
            startDistance <= endDistance && startDistance <= touchRadius -> TrimDragTarget.START
            endDistance < startDistance && endDistance <= touchRadius -> TrimDragTarget.END
            else -> TrimDragTarget.PLAYHEAD
        }
    }
}

sealed interface VideoThumbnailResult {
    data class DurationKnown(val durationUs: Long) : VideoThumbnailResult
    data class Thumbnail(val index: Int, val frameToken: String) : VideoThumbnailResult
    data object Complete : VideoThumbnailResult
}

object VideoThumbnailRepository {
    fun decode(
        uri: String,
        count: Int,
        resolutionPx: Int,
        onResult: (VideoThumbnailResult) -> Unit
    ): Cancellable {
        return AppDependencies.mediaDecoder.extractThumbnails(
            uri = uri,
            count = count,
            resolutionPx = resolutionPx,
            callback = object : ThumbnailCallback {
                override fun onDurationKnown(durationUs: Long) {
                    onResult(VideoThumbnailResult.DurationKnown(durationUs))
                }

                override fun onThumbnail(index: Int, frameToken: String) {
                    onResult(VideoThumbnailResult.Thumbnail(index, frameToken))
                }

                override fun onComplete() {
                    onResult(VideoThumbnailResult.Complete)
                }

                override fun onFailed() = Unit
            }
        )
    }
}
