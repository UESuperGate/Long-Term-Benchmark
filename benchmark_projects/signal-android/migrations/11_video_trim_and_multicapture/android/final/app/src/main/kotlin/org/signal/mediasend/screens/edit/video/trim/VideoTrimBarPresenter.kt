package org.signal.mediasend.screens.edit.video.trim

import org.signal.mediasend.VideoTrimData
import org.thoughtcrime.securesms.sdk.Cancellable
import kotlin.math.ceil

/** Drives VideoTrimBar: thumbnail decoding/preloading/caching, handle clamping, and seek/trim actions. */
class VideoTrimBarPresenter(
    private val onAction: (VideoTrimBarAction) -> Unit
) {
    companion object {
        const val MINIMUM_RANGE_US = 500_000L
        private const val MAX_CACHED_STRIPS = 10
    }

    var state: VideoTrimBarState = VideoTrimBarState()
        private set

    var previews: Map<String, VideoTrimBarPreview> = emptyMap()
        private set

    var barWidthPx: Int = 0
        private set

    private class DecodeJob(var active: Boolean = true, var handle: Cancellable? = null) : Cancellable {
        override fun cancel() {
            active = false
            handle?.cancel()
        }
    }

    private var source: String? = null
    private var preloadUris: Set<String> = emptySet()
    private var stripWidthPx: Int = 0
    private var stripHeightPx: Int = 0
    private val decodeJobs = mutableMapOf<String, DecodeJob>()
    private val playheads = mutableMapOf<String, Long>()

    // Simple LinkedHashMap access-order LRU cache matching LruCache<Uri, VideoTrimBarPreview>(MAX_CACHED_STRIPS).
    private val decodedStrips = object : LinkedHashMap<String, VideoTrimBarPreview>(16, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, VideoTrimBarPreview>?): Boolean {
            return size > MAX_CACHED_STRIPS
        }
    }

    private var needsInitialRange = false
    private var hasReportedInitialRange = false

    val cachedStripUris: List<String>
        get() = decodedStrips.keys.toList()

    val currentPreloadUris: List<String>
        get() = preloadUris.toList()

    fun onEvent(event: VideoTrimBarEvents) {
        when (event) {
            is VideoTrimBarEvents.SourceChanged -> onSourceChanged(event.uri)
            is VideoTrimBarEvents.TrimDataChanged -> onTrimDataChanged(event)
            is VideoTrimBarEvents.PreloadChanged -> onPreloadChanged(event.uris)
            is VideoTrimBarEvents.PlaybackPositionChanged -> onPlaybackPositionChanged(event)
            is VideoTrimBarEvents.StripMeasured -> onStripMeasured(event.widthPx, event.heightPx)
            is VideoTrimBarEvents.HandlePressed -> onHandlePressed(event.target)
            VideoTrimBarEvents.HandleReleased -> state = state.copy(pressedHandle = null)
            is VideoTrimBarEvents.DragStarted -> onDragStarted(event.target)
            is VideoTrimBarEvents.HandleDragged -> onHandleDragged(event.target, event.positionUs)
            is VideoTrimBarEvents.PlayheadDragged -> onPlayheadDragged(event.positionUs)
            is VideoTrimBarEvents.PlayheadTapped -> onPlayheadTapped(event.positionUs)
            VideoTrimBarEvents.DragEnded -> finishDrag()
        }
    }

    private fun onSourceChanged(uri: String) {
        if (uri == source) return
        finishDrag()

        val previousSource = source
        source = uri
        needsInitialRange = false
        hasReportedInitialRange = false

        if (previousSource != null) {
            playheads[previousSource]?.let { ph -> updatePreview(previousSource) { it.copy(playheadUs = ph) } }
        }

        loadThumbnails()
        val preview = previews[uri]
        state = VideoTrimBarState(
            source = uri,
            playheadUs = playheads[uri] ?: 0L,
            thumbnails = preview?.thumbnails.orEmpty()
        )
        preview?.durationUs?.let { onDurationKnown(it) }
    }

    private fun onPreloadChanged(uris: Set<String>) {
        if (uris == preloadUris) return
        preloadUris = uris
        loadThumbnails()
    }

    private fun onTrimDataChanged(event: VideoTrimBarEvents.TrimDataChanged) {
        if (event.uri != source) return
        state = state.copy(maxRangeUs = event.maxDurationUs)
        if (state.isDragging) return

        val trimData = event.videoTrimData
        if (trimData.totalInputDurationUs > 0L) {
            state = state.copy(
                durationUs = trimData.totalInputDurationUs,
                startUs = trimData.startTimeUs,
                endUs = trimData.endTimeUs,
                playheadUs = state.playheadUs.coerceIn(trimData.startTimeUs, trimData.endTimeUs)
            )
        } else if (!hasReportedInitialRange) {
            needsInitialRange = true
            reportInitialRangeIfReady()
        }
    }

    private fun onPlaybackPositionChanged(event: VideoTrimBarEvents.PlaybackPositionChanged) {
        if (event.uri == source) {
            if (state.isDragging) return
            playheads[event.uri] = event.positionUs
            state = state.copy(playheadUs = event.positionUs)
        } else {
            playheads[event.uri] = event.positionUs
            updatePreview(event.uri) { it.copy(playheadUs = event.positionUs) }
        }
    }

    private fun onStripMeasured(widthPx: Int, heightPx: Int) {
        barWidthPx = widthPx
        val geometry = VideoTrimBarGeometry(widthPx.toFloat(), 1f)
        val measuredStripW = geometry.stripWidth.toInt()
        val measuredStripH = heightPx
        if (measuredStripW == stripWidthPx && measuredStripH == stripHeightPx) return

        stripWidthPx = measuredStripW
        stripHeightPx = measuredStripH
        decodeJobs.values.forEach { it.cancel() }
        decodeJobs.clear()
        decodedStrips.clear()
        previews = emptyMap()
        state = state.copy(thumbnails = emptyList())
        loadThumbnails()
    }

    private fun onDragStarted(target: TrimDragTarget) {
        if (source == null || state.durationUs == null) return
        state = state.copy(activeDrag = target)
    }

    private fun onHandlePressed(target: TrimDragTarget) {
        if (source == null || state.durationUs == null || target == TrimDragTarget.PLAYHEAD) return
        state = state.copy(pressedHandle = target, lastPressedHandle = target)
    }

    private fun onHandleDragged(target: TrimDragTarget, positionUs: Long) {
        val uri = source ?: return
        val dur = state.durationUs ?: return
        if (state.activeDrag != target) return

        val (startUs, endUs) = clampRange(
            target = target,
            positionUs = positionUs,
            startUs = state.startUs,
            endUs = state.endUs,
            durationUs = dur,
            maxRangeUs = state.maxRangeUs
        )
        if (startUs == state.startUs && endUs == state.endUs) return

        val updated = state.copy(startUs = startUs, endUs = endUs)
        state = updated
        onAction(VideoTrimBarAction.TrimChanged(uri, updated.toVideoTrimData(), editingComplete = false))
    }

    private fun onPlayheadDragged(positionUs: Long) {
        if (state.activeDrag == TrimDragTarget.PLAYHEAD) {
            seekTo(positionUs, editingComplete = false)
        }
    }

    private fun onPlayheadTapped(positionUs: Long) {
        if (state.durationUs != null && !state.isDragging) {
            seekTo(positionUs, editingComplete = true)
        }
    }

    private fun seekTo(positionUs: Long, editingComplete: Boolean) {
        val uri = source ?: return
        val playheadUs = positionUs.coerceIn(state.startUs, state.endUs)
        if (!editingComplete && playheadUs == state.playheadUs) return
        state = state.copy(playheadUs = playheadUs)
        onAction(VideoTrimBarAction.Seek(uri, playheadUs, editingComplete))
    }

    private fun finishDrag() {
        val uri = source ?: return
        val current = state
        when (current.activeDrag) {
            TrimDragTarget.START, TrimDragTarget.END -> {
                state = current.copy(activeDrag = null)
                onAction(VideoTrimBarAction.TrimChanged(uri, current.toVideoTrimData(), editingComplete = true))
            }
            TrimDragTarget.PLAYHEAD -> {
                state = current.copy(activeDrag = null)
                onAction(VideoTrimBarAction.Seek(uri, current.playheadUs, editingComplete = true))
            }
            null -> return
        }
    }

    private fun loadThumbnails() {
        val wanted = (listOfNotNull(source) + preloadUris).distinct()
        val wantedSet = wanted.toSet()
        decodeJobs.keys.filter { it !in wantedSet }.forEach { uri ->
            decodeJobs.remove(uri)?.cancel()
        }
        previews = previews.filterKeys { it in wantedSet }

        if (stripWidthPx <= 0 || stripHeightPx <= 0) return

        wanted.filterNot { it in previews }.forEach { uri ->
            val cached = decodedStrips[uri]
            if (cached != null) {
                setPreview(uri, cached.copy(playheadUs = playheads[uri]))
            } else {
                decode(uri)
            }
        }
    }

    private fun decode(uri: String) {
        val count = ceil(stripWidthPx / stripHeightPx.toFloat()).toInt().coerceAtLeast(1)
        setPreview(uri, VideoTrimBarPreview(thumbnails = List(count) { null }, playheadUs = playheads[uri]))

        val job = DecodeJob()
        decodeJobs[uri] = job
        job.handle = VideoThumbnailRepository.decode(uri, count, stripHeightPx) { result ->
            if (!job.active || decodeJobs[uri] !== job) return@decode
            when (result) {
                is VideoThumbnailResult.DurationKnown -> {
                    updatePreview(uri) { it.copy(durationUs = result.durationUs) }
                    if (uri == source) {
                        onDurationKnown(result.durationUs)
                    }
                }
                is VideoThumbnailResult.Thumbnail -> {
                    updatePreview(uri) { preview ->
                        if (result.index in preview.thumbnails.indices) {
                            val next = preview.thumbnails.toMutableList()
                            next[result.index] = result.frameToken
                            preview.copy(thumbnails = next)
                        } else {
                            preview
                        }
                    }
                }
                VideoThumbnailResult.Complete -> {
                    val decoded = previews[uri]
                    if (decoded != null && decoded.thumbnails.all { it != null }) {
                        decodedStrips[uri] = decoded.copy(playheadUs = null)
                    }
                }
            }
        }
    }

    private fun updatePreview(uri: String, transform: (VideoTrimBarPreview) -> VideoTrimBarPreview) {
        val preview = previews[uri] ?: return
        setPreview(uri, transform(preview))
    }

    private fun setPreview(uri: String, preview: VideoTrimBarPreview) {
        previews = previews + (uri to preview)
        if (uri == source) {
            state = state.copy(thumbnails = preview.thumbnails)
        }
    }

    private fun onDurationKnown(durationUs: Long) {
        if (durationUs <= 0L || state.durationUs != null) return
        state = state.copy(durationUs = durationUs, startUs = 0L, endUs = durationUs)
        reportInitialRangeIfReady()
    }

    private fun reportInitialRangeIfReady() {
        val uri = source ?: return
        val dur = state.durationUs ?: return
        if (!needsInitialRange || hasReportedInitialRange) return
        hasReportedInitialRange = true
        needsInitialRange = false
        val updated = state.copy(startUs = 0L, endUs = dur)
        state = updated
        onAction(VideoTrimBarAction.TrimChanged(uri, updated.toVideoTrimData(), editingComplete = true))
    }

    private fun VideoTrimBarState.toVideoTrimData(): VideoTrimData {
        return VideoTrimData(
            isDurationEdited = isTrimmed,
            totalInputDurationUs = durationUs ?: 0L,
            startTimeUs = startUs,
            endTimeUs = endUs
        )
    }
}

internal fun clampRange(
    target: TrimDragTarget,
    positionUs: Long,
    startUs: Long,
    endUs: Long,
    durationUs: Long,
    maxRangeUs: Long?
): Pair<Long, Long> {
    val minRangeUs = minOf(VideoTrimBarPresenter.MINIMUM_RANGE_US, durationUs)
    val limitUs = maxRangeUs?.takeIf { it > VideoTrimBarPresenter.MINIMUM_RANGE_US }

    return when (target) {
        TrimDragTarget.START -> {
            val newStart = positionUs.clampTo(0L, endUs - minRangeUs)
            val newEnd = if (limitUs != null) {
                endUs.clampTo(newStart + minRangeUs, minOf(newStart + limitUs, durationUs))
            } else {
                endUs
            }
            newStart to newEnd
        }
        TrimDragTarget.END -> {
            val newEnd = positionUs.clampTo(startUs + minRangeUs, durationUs)
            val newStart = if (limitUs != null) {
                startUs.clampTo(maxOf(0L, newEnd - limitUs), newEnd - minRangeUs)
            } else {
                startUs
            }
            newStart to newEnd
        }
        TrimDragTarget.PLAYHEAD -> startUs to endUs
    }
}

private fun Long.clampTo(min: Long, max: Long): Long = minOf(maxOf(this, min), max)
