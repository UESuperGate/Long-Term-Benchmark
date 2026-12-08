package org.signal.mediasend

import org.signal.camera.CaptureButtonMode
import org.signal.camera.MultiCaptureMode
import org.signal.camera.StandardCameraHudController
import org.signal.core.models.media.ContentTypeUtil
import org.signal.core.models.media.Media
import org.signal.mediasend.screens.edit.video.VideoEditorViewModel
import org.signal.mediasend.screens.edit.video.VideoPlayer
import org.signal.mediasend.screens.edit.video.trim.VideoTrimBarAction
import org.signal.mediasend.screens.edit.video.trim.VideoTrimBarEvents
import org.signal.mediasend.screens.edit.video.trim.VideoTrimBarPresenter
import org.signal.mediasend.screens.edit.video.trim.VideoTrimBarState
import org.thoughtcrime.securesms.dependencies.AppDependencies
import org.thoughtcrime.securesms.video.StreamingTranscoder
import org.thoughtcrime.securesms.video.TranscodeStateSnapshot

data class MediaSendFlowState(
    val isCameraFirst: Boolean = false,
    val recipientId: Long? = null,
    val selectedMedia: List<Media> = emptyList(),
    val focusedMedia: Media? = null,
    val editorStateMap: Map<String, EditorState> = emptyMap(),
    val cameraFirstCapture: Media? = null,
    val isMultiCaptureEnabled: Boolean = false,
    val sentMediaQuality: SentMediaQuality = SentMediaQuality.STANDARD,
    val videoTranscodingTiers: List<QualityTier> = emptyList(),
    val viewOnceToggleState: ViewOnceToggleState = ViewOnceToggleState.OFF,
    val message: String? = null,
    val viewOnceStashedMessage: String? = null,
    val maxSelection: Int = 32,
    val isPreUploadEnabled: Boolean = false,
    val isSelectionRejected: Boolean = false,
    val isTouchEnabled: Boolean = true,
    val isSending: Boolean = false,
    val isSent: Boolean = false
) {
    val isViewOnceEnabled: Boolean get() = viewOnceToggleState == ViewOnceToggleState.ONCE
}

class MediaSendRepository {
    fun getVideoTranscodingTiers(quality: SentMediaQuality): List<QualityTier> {
        val cfg = AppDependencies.environmentConfig
        return when (quality) {
            SentMediaQuality.STANDARD -> listOf(QualityTier(480, 1.0f, 128, cfg.standardMaxDurationSec))
            SentMediaQuality.HIGH -> listOf(QualityTier(720, 4.0f, 128, cfg.highMaxDurationSec))
        }
    }

    fun getMaxVideoDurationUs(quality: SentMediaQuality, durationMs: Long): Long {
        val tiers = getVideoTranscodingTiers(quality)
        return TranscodingConfig.calculateMaxVideoUploadDurationInSeconds(tiers, durationMs) * 1_000_000L
    }

    fun isVideoTranscodeAvailable(): Boolean = AppDependencies.environmentConfig.videoTranscodeAvailable

    fun validateAndFilterMedia(media: List<Media>, maxSelection: Int): MediaFilterResult {
        return MediaValidator.filterMedia(media, maxSelection)
    }
}

class PreUploadController {
    private val uploaded = linkedSetOf<String>()

    fun startUpload(media: List<Media>, recipientId: Long?) {
        media.forEach { item ->
            AppDependencies.uploadService.cancelUpload(item.uri)
            AppDependencies.uploadService.preUpload(item.uri, recipientId)
            uploaded.add(item.uri)
        }
    }

    fun cancelUpload(media: Media) {
        if (uploaded.remove(media.uri)) {
            AppDependencies.uploadService.cancelUpload(media.uri)
        }
    }

    fun cancelAllUploads() {
        uploaded.toList().forEach { uri ->
            AppDependencies.uploadService.cancelUpload(uri)
        }
        uploaded.clear()
    }

    fun updateCaptions(media: List<Media>) {
        AppDependencies.uploadService.updateCaptions(media.associate { it.uri to it.caption })
    }

    fun updateDisplayOrder(media: List<Media>) {
        AppDependencies.uploadService.updateDisplayOrder(media.map { it.uri })
    }

    fun deleteAbandonedAttachments() {
        AppDependencies.uploadService.deleteAbandonedAttachments()
    }
}

/** v8.32.0 MediaEditViewModel: owns VideoTrimBarPresenter and forwards Seek commands to VideoEditorViewModel. */
class MediaEditViewModel(
    private val flowVm: MediaSendFlowViewModel
) {
    val videoEditorViewModel = VideoEditorViewModel()
    val trimBarPresenter: VideoTrimBarPresenter = VideoTrimBarPresenter { action ->
        when (action) {
            is VideoTrimBarAction.TrimChanged -> {
                flowVm.onEditVideoDuration(
                    uri = action.uri,
                    totalDurationUs = action.videoTrimData.totalInputDurationUs,
                    startTimeUs = action.videoTrimData.startTimeUs,
                    endTimeUs = action.videoTrimData.endTimeUs,
                    touchEnabled = action.editingComplete
                )
            }
            is VideoTrimBarAction.Seek -> {
                val cmd = if (action.editingComplete) {
                    VideoEditorViewModel.Command.EndPositionDrag(action.positionUs)
                } else {
                    VideoEditorViewModel.Command.PositionDrag(action.positionUs)
                }
                videoEditorViewModel.sendCommand(action.uri, cmd, flowVm.videoPlayer)
            }
        }
    }

    val videoTrimBar: VideoTrimBarState
        get() = trimBarPresenter.state

    fun syncFromParent(parentState: MediaSendFlowState) {
        val focusedIndex = parentState.focusedMedia?.let { f -> parentState.selectedMedia.indexOfFirst { it.uri == f.uri } } ?: -1
        val around = if (focusedIndex < 0) {
            emptySet()
        } else {
            listOf(focusedIndex, focusedIndex - 1, focusedIndex + 1)
                .mapNotNull { parentState.selectedMedia.getOrNull(it)?.uri }
                .filter { parentState.editorStateMap[it] is EditorState.VideoTrim }
                .toSet()
        }
        trimBarPresenter.onEvent(VideoTrimBarEvents.PreloadChanged(around))

        val uri = parentState.focusedMedia?.uri ?: return
        val editorState = parentState.editorStateMap[uri] as? EditorState.VideoTrim ?: return
        trimBarPresenter.onEvent(VideoTrimBarEvents.SourceChanged(uri))
        trimBarPresenter.onEvent(
            VideoTrimBarEvents.TrimDataChanged(
                uri = uri,
                videoTrimData = editorState.videoTrimData,
                maxDurationUs = editorState.maxDurationUs.takeIf { it > 0L }
            )
        )
    }

    fun onTrimBarEvent(event: VideoTrimBarEvents) {
        trimBarPresenter.onEvent(event)
    }
}

/** v8.32.0 MediaSendFlowViewModel with MultiCaptureMode, ordered capture lock, trim sync, and abort recovery. */
class MediaSendFlowViewModel(
    private val repository: MediaSendRepository = MediaSendRepository(),
    private val preUploadController: PreUploadController = PreUploadController()
) {
    private val cfg = AppDependencies.environmentConfig
    var state: MediaSendFlowState = MediaSendFlowState(
        isCameraFirst = cfg.isCameraFirst,
        recipientId = cfg.recipientId,
        sentMediaQuality = SentMediaQuality.fromString(cfg.initialQuality),
        videoTranscodingTiers = repository.getVideoTranscodingTiers(SentMediaQuality.fromString(cfg.initialQuality)),
        maxSelection = cfg.maxSelection,
        isPreUploadEnabled = cfg.isPreUploadEnabled && !cfg.isMetered
    )
        private set

    var backStack: MutableList<MediaSendRoute> = mutableListOf(
        if (cfg.isCameraFirst) MediaSendRoute.CAMERA else MediaSendRoute.EDIT
    )
        private set

    val hudController = StandardCameraHudController()
    val videoPlayer = VideoPlayer()
    val editViewModel = MediaEditViewModel(this)
    var transcoder: StreamingTranscoder = StreamingTranscoder()
        private set

    private data class QueuedCapture(val media: Media, val delayMs: Long)
    private val captureQueue = ArrayDeque<QueuedCapture>()
    private var captureInFlight = false

    val currentRoute: MediaSendRoute
        get() = backStack.lastOrNull() ?: MediaSendRoute.CLOSED

    fun openCamera() {
        if (currentRoute != MediaSendRoute.CAMERA) {
            backStack.add(MediaSendRoute.CAMERA)
        }
        hudController.setMultiCaptureEnabled(state.isMultiCaptureEnabled)
    }

    fun openEdit(initialMedia: List<Media> = emptyList()) {
        if (initialMedia.isNotEmpty()) {
            addMedia(initialMedia, focusNewlyAdded = false)
        }
        if (currentRoute != MediaSendRoute.EDIT) {
            backStack.add(MediaSendRoute.EDIT)
        }
        editViewModel.syncFromParent(state)
        state.focusedMedia?.let {
            if (ContentTypeUtil.isVideoType(it.contentType)) videoPlayer.load(it.uri)
        }
    }

    fun toggleMultiCapture() {
        val next = !state.isMultiCaptureEnabled
        state = state.copy(isMultiCaptureEnabled = next)
        hudController.setMultiCaptureEnabled(next)
    }

    fun setCameraMode(mode: CaptureButtonMode) {
        hudController.setCaptureMode(mode)
    }

    /** Capture pipeline serialized with captureWriteLock so burst captures join selectedMedia in capture order. */
    fun captureMedia(media: Media, delayMs: Long = 0L) {
        captureQueue.addLast(QueuedCapture(media, delayMs))
        drainNextCapture()
    }

    private fun drainNextCapture() {
        if (captureInFlight || captureQueue.isEmpty()) return
        val next = captureQueue.removeFirst()
        captureInFlight = true
        val finish = {
            captureInFlight = false
            deliverCapturedMedia(next.media)
            drainNextCapture()
        }
        if (next.delayMs > 0L) {
            AppDependencies.mainScheduler.postDelayed(next.delayMs, finish)
        } else {
            finish()
        }
    }

    private fun deliverCapturedMedia(media: Media) {
        if (ContentTypeUtil.isVideoType(media.contentType) && state.sentMediaQuality == SentMediaQuality.HIGH) {
            val maxUs = repository.getMaxVideoDurationUs(SentMediaQuality.HIGH, media.duration)
            if (media.duration * 1000L > maxUs) {
                setMediaQuality(SentMediaQuality.STANDARD)
            }
        }
        AppDependencies.blobStore.write(media.uri, "captured:${media.uri}")
        if (state.isCameraFirst && state.cameraFirstCapture == null) {
            state = state.copy(cameraFirstCapture = media)
        }
        addMedia(listOf(media), focusNewlyAdded = true)
        if (!state.isMultiCaptureEnabled) {
            if (currentRoute != MediaSendRoute.EDIT) {
                backStack.add(MediaSendRoute.EDIT)
            }
            editViewModel.syncFromParent(state)
            state.focusedMedia?.let {
                if (ContentTypeUtil.isVideoType(it.contentType)) videoPlayer.load(it.uri)
            }
        }
    }

    fun cameraNext() {
        if (state.selectedMedia.isNotEmpty() && currentRoute != MediaSendRoute.EDIT) {
            backStack.add(MediaSendRoute.EDIT)
            editViewModel.syncFromParent(state)
            state.focusedMedia?.let {
                if (ContentTypeUtil.isVideoType(it.contentType)) videoPlayer.load(it.uri)
            }
        }
    }

    fun addMedia(media: List<Media>, focusNewlyAdded: Boolean) {
        val existingUris = state.selectedMedia.map { it.uri }.toSet()
        val combined = state.selectedMedia + media.filter { it.uri !in existingUris }
        val filtered = repository.validateAndFilterMedia(combined, state.maxSelection)
        if (filtered.filteredMedia.isNotEmpty()) {
            val addedEditors = linkedMapOf<String, EditorState>()
            var trimmedAny = false
            filtered.filteredMedia.forEach { item ->
                if (!state.editorStateMap.containsKey(item.uri)) {
                    val ed = createEditorState(item)
                    if (ed != null) {
                        addedEditors[item.uri] = ed
                        if (ed is EditorState.VideoTrim && ed.videoTrimData.isDurationEdited) {
                            trimmedAny = true
                        }
                    }
                }
            }
            val newFocus = if (focusNewlyAdded) {
                filtered.filteredMedia.lastOrNull { item -> media.any { it.uri == item.uri } } ?: state.focusedMedia
            } else {
                state.focusedMedia ?: filtered.filteredMedia.firstOrNull()
            }
            state = state.copy(
                selectedMedia = filtered.filteredMedia,
                focusedMedia = newFocus,
                editorStateMap = state.editorStateMap + addedEditors,
                cameraFirstCapture = if (filtered.filteredMedia.size > 1) null else state.cameraFirstCapture
            )
            if (trimmedAny) {
                AppDependencies.platformUi.showSnackbar("MediaSendViewModel__video_trimmed_to_fit", emptyList())
            }
            if (state.isPreUploadEnabled) {
                val newlyAdded = filtered.filteredMedia.filter { it.uri !in existingUris }
                preUploadController.startUpload(newlyAdded, state.recipientId)
            }
        }
        if (filtered.error is MediaFilterError.TooManyItems) {
            state = state.copy(isSelectionRejected = true)
            AppDependencies.platformUi.showSnackbar("MediaSendViewModel__too_many_items_selected", emptyList())
        }
        editViewModel.syncFromParent(state)
    }

    private fun createEditorState(media: Media): EditorState? {
        return when {
            ContentTypeUtil.isVideoType(media.contentType) && !media.isVideoGif -> {
                val durationUs = media.duration * 1000L
                val maxUs = if (repository.isVideoTranscodeAvailable()) {
                    repository.getMaxVideoDurationUs(state.sentMediaQuality, media.duration)
                } else {
                    durationUs
                }
                EditorState.VideoTrim.forVideo(durationUs, maxUs)
            }
            ContentTypeUtil.isVideoType(media.contentType) && media.isVideoGif -> EditorState.VideoGif
            ContentTypeUtil.isGif(media.contentType) -> EditorState.Gif
            ContentTypeUtil.isDocumentType(media.contentType) -> EditorState.Document(media.fileName, media.size, "")
            ContentTypeUtil.isImageType(media.contentType) -> EditorState.Image()
            else -> null
        }
    }

    fun focusMedia(uri: String) {
        val found = state.selectedMedia.firstOrNull { it.uri == uri } ?: return
        state = state.copy(focusedMedia = found)
        editViewModel.syncFromParent(state)
        if (ContentTypeUtil.isVideoType(found.contentType)) {
            videoPlayer.load(found.uri)
            val ed = state.editorStateMap[found.uri] as? EditorState.VideoTrim
            if (ed != null && ed.videoTrimData.isDurationEdited) {
                videoPlayer.clip(ed.videoTrimData.startTimeUs, ed.videoTrimData.endTimeUs, false)
            }
        }
    }

    fun removeMedia(uri: String) {
        val oldIndex = state.selectedMedia.indexOfFirst { it.uri == state.focusedMedia?.uri }
        val removed = state.selectedMedia.firstOrNull { it.uri == uri } ?: return
        val newSelection = state.selectedMedia.filterNot { it.uri == uri }
        val newFocus = when {
            newSelection.isEmpty() -> null
            state.focusedMedia?.uri == uri -> newSelection[oldIndex.coerceIn(0, newSelection.size - 1)]
            else -> state.focusedMedia
        }
        state = state.copy(
            selectedMedia = newSelection,
            focusedMedia = newFocus,
            editorStateMap = state.editorStateMap - uri,
            cameraFirstCapture = if (state.cameraFirstCapture?.uri == uri) null else state.cameraFirstCapture
        )
        AppDependencies.blobStore.delete(uri)
        preUploadController.cancelUpload(removed)
        preUploadController.updateDisplayOrder(newSelection)
        editViewModel.syncFromParent(state)
        if (newFocus != null && ContentTypeUtil.isVideoType(newFocus.contentType)) {
            videoPlayer.load(newFocus.uri)
        }
    }

    fun reorderMedia(fromIndex: Int, toIndex: Int) {
        val list = state.selectedMedia.toMutableList()
        if (fromIndex == toIndex || fromIndex !in list.indices || toIndex !in list.indices) return
        val item = list.removeAt(fromIndex)
        list.add(toIndex, item)
        state = state.copy(selectedMedia = list)
        preUploadController.updateDisplayOrder(list)
    }

    fun navigateBack() {
        val cap = state.cameraFirstCapture
        if (cap != null && state.selectedMedia.size == 1 && state.selectedMedia.first().uri == cap.uri) {
            removeMedia(cap.uri)
        }
        if (backStack.size > 1) {
            backStack.removeAt(backStack.lastIndex)
        }
    }

    fun setItemCaption(uri: String, caption: String?) {
        val updated = state.selectedMedia.map { if (it.uri == uri) it.copy(caption = caption) else it }
        state = state.copy(
            selectedMedia = updated,
            focusedMedia = if (state.focusedMedia?.uri == uri) state.focusedMedia?.copy(caption = caption) else state.focusedMedia
        )
        preUploadController.updateCaptions(updated)
    }

    fun setMessage(text: String?) {
        state = state.copy(message = text?.trim()?.takeIf { it.isNotEmpty() })
    }

    fun toggleViewOnce() {
        val wasEnabled = state.isViewOnceEnabled
        val next = state.viewOnceToggleState.next()
        state = state.copy(viewOnceToggleState = next)
        if (next == ViewOnceToggleState.OFF) {
            if (wasEnabled) {
                state = state.copy(message = state.viewOnceStashedMessage, viewOnceStashedMessage = null)
            }
        } else {
            state = state.copy(viewOnceStashedMessage = state.message, message = null)
            val isVid = state.focusedMedia?.let { ContentTypeUtil.isVideoType(it.contentType) } == true
            AppDependencies.platformUi.showToast(
                if (isVid) "MediaSendViewModel__video_set_to_view_once" else "MediaSendViewModel__photo_set_to_view_once"
            )
        }
    }

    fun setMediaQuality(quality: SentMediaQuality) {
        if (state.sentMediaQuality == quality) return
        val tiers = repository.getVideoTranscodingTiers(quality)
        state = state.copy(sentMediaQuality = quality, videoTranscodingTiers = tiers, isPreUploadEnabled = false)
        preUploadController.cancelAllUploads()

        val single = state.selectedMedia.singleOrNull()
        val toastMsg = when {
            single == null && state.selectedMedia.isNotEmpty() ->
                if (quality == SentMediaQuality.HIGH) "MediaReviewFragment__items_set_to_high_quality"
                else "MediaReviewFragment__items_set_to_standard_quality"
            single != null && ContentTypeUtil.isVideoType(single.contentType) ->
                if (quality == SentMediaQuality.HIGH) "MediaReviewFragment__video_set_to_high_quality"
                else "MediaReviewFragment__video_set_to_standard_quality"
            else ->
                if (quality == SentMediaQuality.HIGH) "MediaReviewFragment__photo_set_to_high_quality"
                else "MediaReviewFragment__photo_set_to_standard_quality"
        }
        AppDependencies.platformUi.showToast(toastMsg)

        var videoTrimmed = false
        state.selectedMedia.forEach { item ->
            if (ContentTypeUtil.isVideoType(item.contentType) && !item.isVideoGif && repository.isVideoTranscodeAvailable()) {
                val existing = state.editorStateMap[item.uri] as? EditorState.VideoTrim ?: return@forEach
                val oldDur = existing.videoTrimData.durationUs
                onEditVideoDuration(
                    uri = item.uri,
                    totalDurationUs = existing.videoTrimData.totalInputDurationUs,
                    startTimeUs = existing.videoTrimData.startTimeUs,
                    endTimeUs = existing.videoTrimData.endTimeUs,
                    touchEnabled = true
                )
                val updated = state.editorStateMap[item.uri] as? EditorState.VideoTrim
                if (updated != null && updated.videoTrimData.durationUs < oldDur) {
                    videoTrimmed = true
                }
            }
        }
        if (videoTrimmed) {
            AppDependencies.platformUi.showSnackbar("MediaSendViewModel__video_trimmed_to_fit", emptyList())
        }
        editViewModel.syncFromParent(state)
    }

    fun toggleVideoMuted() {
        val uri = state.focusedMedia?.uri ?: return
        val existing = state.editorStateMap[uri] as? EditorState.VideoTrim ?: return
        val muted = !existing.videoTrimData.isMuted
        state = state.copy(editorStateMap = state.editorStateMap + (uri to existing.copy(videoTrimData = existing.videoTrimData.copy(isMuted = muted))))
        if (muted) {
            AppDependencies.platformUi.showToast("MediaSendViewModel__video_will_be_sent_without_audio")
        }
        state.selectedMedia.firstOrNull { it.uri == uri }?.let { preUploadController.cancelUpload(it) }
        editViewModel.syncFromParent(state)
    }

    fun onEditVideoDuration(
        uri: String,
        totalDurationUs: Long,
        startTimeUs: Long,
        endTimeUs: Long,
        touchEnabled: Boolean
    ) {
        if (!repository.isVideoTranscodeAvailable()) return
        val existing = state.editorStateMap[uri] as? EditorState.VideoTrim
            ?: EditorState.VideoTrim(VideoTrimData(totalInputDurationUs = totalDurationUs))

        val clampedStart = maxOf(startTimeUs, 0L)
        val unedited = !existing.videoTrimData.isDurationEdited
        val durationEdited = clampedStart > 0L || endTimeUs < totalDurationUs
        val isEntire = clampedStart == 0L && endTimeUs == totalDurationUs
        val endMoved = !isEntire && existing.videoTrimData.endTimeUs != endTimeUs
        val baseTotalUs = if (existing.videoTrimData.totalInputDurationUs > 0L) existing.videoTrimData.totalInputDurationUs else totalDurationUs
        val maxUs = repository.getMaxVideoDurationUs(state.sentMediaQuality, baseTotalUs / 1000L)
        val preserveStart = unedited || !endMoved

        val newState = existing.copy(
            videoTrimData = existing.videoTrimData.copy(
                isDurationEdited = durationEdited,
                totalInputDurationUs = totalDurationUs,
                startTimeUs = clampedStart,
                endTimeUs = endTimeUs
            )
        ).clampToMaxDuration(maxUs, preserveStart)

        if (unedited && durationEdited) {
            state.selectedMedia.firstOrNull { it.uri == uri }?.let { preUploadController.cancelUpload(it) }
        }
        state = state.copy(
            isTouchEnabled = touchEnabled,
            editorStateMap = state.editorStateMap + (uri to newState)
        )
        if (state.focusedMedia?.uri == uri) {
            videoPlayer.onTrimUpdated(newState.videoTrimData, touchEnabled)
        }
        editViewModel.syncFromParent(state)
    }

    fun commitSend() {
        if (state.isSending || state.isSent) return
        state = state.copy(isSending = true)

        val videoItems = state.selectedMedia.filter { item ->
            state.editorStateMap[item.uri] is EditorState.VideoTrim
        }
        if (videoItems.isEmpty()) {
            finishCommit()
            return
        }

        val transcodable = videoItems.firstOrNull { item ->
            val ed = state.editorStateMap[item.uri] as EditorState.VideoTrim
            val info = AppDependencies.mediaDecoder.inspectVideo(item.uri)
            repository.isVideoTranscodeAvailable() && (ed.videoTrimData.isDurationEdited || ed.videoTrimData.isMuted || info?.transcodeRequired != false)
        }

        if (transcodable == null) {
            transcoder = StreamingTranscoder()
            transcoder.markSkipped(videoItems.first().uri)
            finishCommit()
            return
        }

        transcoder = StreamingTranscoder()
        transcoder.transcode(
            uri = transcodable.uri,
            onComplete = { finishCommit() },
            onError = {
                // Preserve selectedMedia tray and per-item trim edits for retry.
                state = state.copy(isSending = false, isSent = false)
                AppDependencies.platformUi.showSnackbar("MediaSendViewModel__error_sending_media", emptyList())
            }
        )
    }

    private fun finishCommit() {
        val items = state.selectedMedia.map { item ->
            val trim = (state.editorStateMap[item.uri] as? EditorState.VideoTrim)?.videoTrimData
            mapOf(
                "uri" to item.uri,
                "caption" to item.caption,
                "videoTrim" to (trim?.isDurationEdited == true),
                "startTimeUs" to (trim?.startTimeUs ?: 0L),
                "endTimeUs" to (trim?.endTimeUs ?: 0L),
                "videoMuted" to (trim?.isMuted == true)
            )
        }
        AppDependencies.uploadService.commitSend(items, state.message, state.isViewOnceEnabled)
        state = state.copy(isSending = false, isSent = true)
    }

    fun abortTranscode() {
        transcoder.abort()
    }

    fun closeFlow() {
        if (!state.isSent && !state.isSending) {
            preUploadController.cancelAllUploads()
            preUploadController.deleteAbandonedAttachments()
        }
        backStack.clear()
        backStack.add(MediaSendRoute.CLOSED)
        AppDependencies.platformUi.closeScreen()
    }

    val transcodeSnapshot: TranscodeStateSnapshot
        get() = transcoder.currentSnapshot
}
