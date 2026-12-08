/*
 * Page owner of Signal's video trim & multi-capture screens (v8.32.0 final).
 */
package org.thoughtcrime.securesms.benchmark

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import org.signal.camera.CaptureButtonMode
import org.signal.core.models.media.Media
import org.signal.mediasend.EditorState
import org.signal.mediasend.MediaSendFlowViewModel
import org.signal.mediasend.MediaSendRoute
import org.signal.mediasend.SentMediaQuality
import org.signal.mediasend.TranscodingQuality
import org.signal.mediasend.formatBytesUnitString
import org.signal.mediasend.formatDurationAsClock
import org.signal.mediasend.screens.edit.video.trim.TrimDragTarget
import org.signal.mediasend.screens.edit.video.trim.VideoTrimBarEvents
import org.signal.mediasend.screens.edit.video.trim.VideoTrimBarGeometry
import org.thoughtcrime.securesms.benchmark.sdk.EffectLog
import org.thoughtcrime.securesms.benchmark.sdk.FixtureBlobStore
import org.thoughtcrime.securesms.benchmark.sdk.FixtureClock
import org.thoughtcrime.securesms.benchmark.sdk.FixtureEnvironmentConfig
import org.thoughtcrime.securesms.benchmark.sdk.FixtureExecutor
import org.thoughtcrime.securesms.benchmark.sdk.FixtureMediaDecoder
import org.thoughtcrime.securesms.benchmark.sdk.FixturePlatformUi
import org.thoughtcrime.securesms.benchmark.sdk.FixtureUploadService
import org.thoughtcrime.securesms.dependencies.AppDependencies
import org.thoughtcrime.securesms.dependencies.AppDependencyProvider

class VideoTrimSendOwner(@Suppress("unused") private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()
    private lateinit var clock: FixtureClock
    private lateinit var executor: FixtureExecutor
    private lateinit var blobs: FixtureBlobStore
    private lateinit var decoder: FixtureMediaDecoder
    private lateinit var flowVm: MediaSendFlowViewModel
    private var dragStartAnchorUs: Long? = null

    fun mount(given: JSONObject) {
        trace += "VideoTrimSendOwner.mount"
        clock = FixtureClock()
        executor = FixtureExecutor()
        blobs = FixtureBlobStore(given, log)
        decoder = FixtureMediaDecoder(given, clock, log)
        AppDependencies.init(
            AppDependencyProvider(
                mainScheduler = clock,
                backgroundExecutor = executor,
                clock = clock,
                blobStore = blobs,
                mediaDecoder = decoder,
                uploadService = FixtureUploadService(log),
                platformUi = FixturePlatformUi(log),
                environmentConfig = FixtureEnvironmentConfig(given)
            )
        )
        flowVm = MediaSendFlowViewModel()
        dragStartAnchorUs = null
        log.clear()
    }

    private fun drainAll() {
        while (true) {
            clock.drainDue()
            if (!executor.drain()) break
        }
        clock.drainDue()
    }

    private fun parseTarget(raw: String): TrimDragTarget = when (raw) {
        "START" -> TrimDragTarget.START
        "END" -> TrimDragTarget.END
        "PLAYHEAD" -> TrimDragTarget.PLAYHEAD
        else -> throw IllegalArgumentException("Unknown trim target: $raw")
    }

    fun dispatch(event: JSONObject) {
        val name = event.getString("name")
        trace += "VideoTrimSendOwner.$name"
        when (name) {
            "sequence" -> {
                val steps = event.getJSONArray("steps")
                for (i in 0 until steps.length()) {
                    dispatch(steps.getJSONObject(i))
                }
            }
            "openCamera" -> flowVm.openCamera()
            "toggleMultiCapture" -> flowVm.toggleMultiCapture()
            "setCameraMode" -> flowVm.setCameraMode(
                if (event.getString("mode") == "VIDEO") CaptureButtonMode.VIDEO else CaptureButtonMode.PHOTO
            )
            "startRecording" -> flowVm.hudController.setRecording(true)
            "stopRecording" -> {
                flowVm.hudController.setRecording(false)
                flowVm.captureMedia(
                    Media(
                        uri = event.getString("uri"),
                        contentType = "video/mp4",
                        width = 1280,
                        height = 720,
                        size = event.optLong("size", 4_000_000L),
                        duration = event.getLong("durationMs")
                    )
                )
            }
            "capturePhoto" -> flowVm.captureMedia(
                Media(
                    uri = event.getString("uri"),
                    contentType = "image/jpeg",
                    width = event.optInt("width", 1080),
                    height = event.optInt("height", 1920),
                    size = event.optLong("size", 2048L)
                ),
                delayMs = event.optLong("delayMs", 0L)
            )
            "captureVideo" -> flowVm.captureMedia(
                Media(
                    uri = event.getString("uri"),
                    contentType = "video/mp4",
                    width = event.optInt("width", 1280),
                    height = event.optInt("height", 720),
                    size = event.optLong("size", 4_000_000L),
                    duration = event.getLong("durationMs")
                )
            )
            "cameraNext" -> flowVm.cameraNext()
            "openEdit" -> {
                val arr = event.optJSONArray("media")
                val list = mutableListOf<Media>()
                if (arr != null) {
                    for (i in 0 until arr.length()) {
                        val m = arr.getJSONObject(i)
                        list += Media(
                            uri = m.getString("uri"),
                            contentType = m.getString("contentType"),
                            width = m.optInt("width", 1080),
                            height = m.optInt("height", 1920),
                            size = m.optLong("size", 2048L),
                            duration = m.optLong("durationMs", 0L)
                        )
                    }
                }
                flowVm.openEdit(list)
            }
            "focusMedia" -> flowVm.focusMedia(event.getString("uri"))
            "removeMedia" -> flowVm.removeMedia(event.getString("uri"))
            "reorderMedia" -> flowVm.reorderMedia(event.getInt("fromIndex"), event.getInt("toIndex"))
            "navigateBack" -> flowVm.navigateBack()
            "setItemCaption" -> flowVm.setItemCaption(
                event.getString("uri"),
                if (event.isNull("caption")) null else event.optString("caption")
            )
            "setMessage" -> flowVm.setMessage(if (event.isNull("text")) null else event.optString("text"))
            "toggleViewOnce" -> flowVm.toggleViewOnce()
            "setMediaQuality" -> flowVm.setMediaQuality(SentMediaQuality.fromString(event.getString("quality")))
            "toggleVideoMuted" -> flowVm.toggleVideoMuted()
            "measureTrimBar" -> flowVm.editViewModel.onTrimBarEvent(
                VideoTrimBarEvents.StripMeasured(event.getInt("widthPx"), event.getInt("heightPx"))
            )
            "pressHandle" -> flowVm.editViewModel.onTrimBarEvent(
                VideoTrimBarEvents.HandlePressed(parseTarget(event.getString("target")))
            )
            "releaseHandle" -> flowVm.editViewModel.onTrimBarEvent(VideoTrimBarEvents.HandleReleased)
            "startDrag" -> {
                val target = parseTarget(event.getString("target"))
                val bar = flowVm.editViewModel.videoTrimBar
                dragStartAnchorUs = when (target) {
                    TrimDragTarget.START -> bar.startUs
                    TrimDragTarget.END -> bar.endUs
                    TrimDragTarget.PLAYHEAD -> bar.playheadUs
                }
                flowVm.editViewModel.onTrimBarEvent(VideoTrimBarEvents.DragStarted(target))
            }
            "dragHandle" -> {
                val target = parseTarget(event.getString("target"))
                val posUs = if (event.has("positionUs")) {
                    event.getLong("positionUs")
                } else {
                    val deltaPx = event.getDouble("deltaPx").toFloat()
                    val bar = flowVm.editViewModel.videoTrimBar
                    val dur = bar.durationUs ?: 0L
                    val geometry = VideoTrimBarGeometry(flowVm.editViewModel.trimBarPresenter.barWidthPx.toFloat(), 1f)
                    val anchor = dragStartAnchorUs ?: if (target == TrimDragTarget.START) bar.startUs else bar.endUs
                    anchor + geometry.durationFor(deltaPx, dur)
                }
                flowVm.editViewModel.onTrimBarEvent(VideoTrimBarEvents.HandleDragged(target, posUs))
            }
            "dragPlayhead" -> flowVm.editViewModel.onTrimBarEvent(
                VideoTrimBarEvents.PlayheadDragged(event.getLong("positionUs"))
            )
            "tapPlayhead" -> flowVm.editViewModel.onTrimBarEvent(
                VideoTrimBarEvents.PlayheadTapped(event.getLong("positionUs"))
            )
            "endDrag" -> {
                dragStartAnchorUs = null
                flowVm.editViewModel.onTrimBarEvent(VideoTrimBarEvents.DragEnded)
            }
            "playbackPosition" -> flowVm.editViewModel.onTrimBarEvent(
                VideoTrimBarEvents.PlaybackPositionChanged(event.getString("uri"), event.getLong("positionUs"))
            )
            "playerLoopTick" -> {
                val uri = event.getString("uri")
                if (flowVm.videoPlayer.uri == uri) {
                    val posUs = flowVm.videoPlayer.loopTick(event.getLong("deltaMs"))
                    flowVm.editViewModel.onTrimBarEvent(VideoTrimBarEvents.PlaybackPositionChanged(uri, posUs))
                }
            }
            "commitSend" -> flowVm.commitSend()
            "abortTranscode" -> flowVm.abortTranscode()
            "closeFlow" -> flowVm.closeFlow()
            "advanceClock" -> clock.advance(event.getLong("ms"))
            else -> throw IllegalArgumentException("Unsupported event: $name")
        }
        drainAll()
    }

    fun snapshot(): JSONObject {
        val st = flowVm.state
        val hud = flowVm.hudController.state
        val focusedEditor = st.focusedMedia?.uri?.let { st.editorStateMap[it] }
        val timelineVisible = flowVm.currentRoute == MediaSendRoute.EDIT &&
            focusedEditor is EditorState.VideoTrim &&
            AppDependencies.environmentConfig.videoTranscodeAvailable

        val sizeHintText: Any = if (timelineVisible && focusedEditor is EditorState.VideoTrim) {
            val durUs = focusedEditor.videoTrimData.durationUs
            val quality = TranscodingQuality.createFromQualityTiers(st.videoTranscodingTiers, durUs / 1000L)
            "${formatDurationAsClock(durUs)} • ${formatBytesUnitString(quality.byteCountEstimate)}"
        } else {
            JSONObject.NULL
        }

        val itemsArray = JSONArray().apply {
            st.selectedMedia.forEach { m ->
                val ed = st.editorStateMap[m.uri]
                val trim = (ed as? EditorState.VideoTrim)?.videoTrimData
                put(
                    JSONObject()
                        .put("uri", m.uri)
                        .put("contentType", m.contentType)
                        .put("caption", m.caption ?: JSONObject.NULL)
                        .put("editorKind", ed?.kind ?: JSONObject.NULL)
                        .put("isDurationEdited", trim?.isDurationEdited ?: false)
                        .put("startTimeUs", trim?.startTimeUs ?: 0L)
                        .put("endTimeUs", trim?.endTimeUs ?: 0L)
                        .put("totalDurationUs", trim?.totalInputDurationUs ?: 0L)
                        .put("maxDurationUs", (ed as? EditorState.VideoTrim)?.maxDurationUs ?: 0L)
                        .put("isMuted", trim?.isMuted ?: false)
                )
            }
        }

        val presenter = flowVm.editViewModel.trimBarPresenter
        val bar = presenter.state
        val tooltip = bar.tooltipState(presenter.barWidthPx.toFloat())
        val trimBarJson = JSONObject()
            .put("source", bar.source ?: JSONObject.NULL)
            .put("durationUs", bar.durationUs ?: JSONObject.NULL)
            .put("startUs", bar.startUs)
            .put("endUs", bar.endUs)
            .put("playheadUs", bar.playheadUs)
            .put("maxRangeUs", bar.maxRangeUs ?: JSONObject.NULL)
            .put("isTrimmed", bar.isTrimmed)
            .put("isDragging", bar.isDragging)
            .put("activeDrag", bar.activeDrag?.name ?: JSONObject.NULL)
            .put("pressedHandle", bar.pressedHandle?.name ?: JSONObject.NULL)
            .put("lastPressedHandle", bar.lastPressedHandle?.name ?: JSONObject.NULL)
            .put("decodedThumbnailCount", bar.thumbnails.count { it != null })
            .put("totalThumbnailSlots", bar.thumbnails.size)
            .put("preloadedUris", JSONArray(presenter.currentPreloadUris))
            .put("cachedStripUris", JSONArray(presenter.cachedStripUris))
            .put(
                "tooltip",
                JSONObject()
                    .put("visible", tooltip.visible)
                    .put("handle", tooltip.handle?.name ?: JSONObject.NULL)
                    .put("formattedTime", tooltip.formattedTime ?: JSONObject.NULL)
                    .put("trimmedDurationFormatted", tooltip.trimmedDurationFormatted ?: JSONObject.NULL)
                    .put("handleCenterX", tooltip.handleCenterX ?: JSONObject.NULL)
            )

        val playerJson = JSONObject()
            .put("uri", flowVm.videoPlayer.uri ?: JSONObject.NULL)
            .put("isPlaying", flowVm.videoPlayer.isPlaying)
            .put("playbackPositionUs", flowVm.videoPlayer.truePlaybackPositionMs * 1000L)
            .put("clippedStartUs", flowVm.videoPlayer.clippedStartUs ?: JSONObject.NULL)
            .put("clippedEndUs", flowVm.videoPlayer.clippedEndUs ?: JSONObject.NULL)

        val tr = flowVm.transcodeSnapshot
        val transcodeJson = JSONObject()
            .put("status", tr.status)
            .put("abortReason", tr.abortReason ?: JSONObject.NULL)
            .put("forceReleased", tr.forceReleased)
            .put("abandonedWorker", tr.abandonedWorker)
            .put("progressPercent", tr.progressPercent)
            .put("activeUri", tr.activeUri ?: JSONObject.NULL)

        return JSONObject()
            .put("currentRoute", flowVm.currentRoute.routeName)
            .put("backStack", JSONArray(flowVm.backStack.map { it.routeName }))
            .put(
                "camera",
                JSONObject()
                    .put("multiCaptureMode", hud.multiCaptureMode.name)
                    .put("isMultiCaptureEnabled", st.isMultiCaptureEnabled)
                    .put("multiCaptureToggleVisible", hud.multiCaptureToggleVisible)
                    .put("selectedCameraMode", hud.selectedCaptureMode.name)
                    .put("isRecording", hud.isRecording)
                    .put("selectedMediaCount", st.selectedMedia.size)
                    .put("canDisplayNextButton", st.selectedMedia.isNotEmpty() && !hud.isRecording)
            )
            .put(
                "tray",
                JSONObject()
                    .put("count", st.selectedMedia.size)
                    .put("maxSelection", st.maxSelection)
                    .put("isSelectionRejected", st.isSelectionRejected)
                    .put("focusedUri", st.focusedMedia?.uri ?: JSONObject.NULL)
                    .put("items", itemsArray)
            )
            .put(
                "edit",
                JSONObject()
                    .put("timelineVisible", timelineVisible)
                    .put("sentMediaQuality", st.sentMediaQuality.name)
                    .put("isViewOnceEnabled", st.isViewOnceEnabled)
                    .put("message", st.message ?: JSONObject.NULL)
                    .put("isSending", st.isSending)
                    .put("isSent", st.isSent)
                    .put("sizeHintText", sizeHintText)
                    .put("trimBar", trimBarJson)
                    .put("player", playerJson)
            )
            .put("transcode", transcodeJson)
    }

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)
}
