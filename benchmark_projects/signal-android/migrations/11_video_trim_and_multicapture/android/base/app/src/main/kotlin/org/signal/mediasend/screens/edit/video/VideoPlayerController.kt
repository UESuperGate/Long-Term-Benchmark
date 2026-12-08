package org.signal.mediasend.screens.edit.video

import org.signal.mediasend.VideoTrimData

/** v8.30.3 VideoPlayer: lacks setTruePlaybackPosition and VideoPlayerCommand bus. */
class VideoPlayer {
    var uri: String? = null
        private set
    var isPlaying: Boolean = false
        private set
    var playbackPositionMs: Long = 0L
        private set
    var clippedStartUs: Long? = null
        private set
    var clippedEndUs: Long? = null
        private set

    fun load(uri: String) {
        this.uri = uri
        playbackPositionMs = 0L
        clippedStartUs = null
        clippedEndUs = null
        isPlaying = false
    }

    fun clip(fromUs: Long, toUs: Long, playWhenReady: Boolean) {
        clippedStartUs = fromUs
        clippedEndUs = toUs
        isPlaying = playWhenReady
    }

    fun removeClip(playWhenReady: Boolean) {
        clippedStartUs = null
        clippedEndUs = null
        isPlaying = playWhenReady
    }

    fun pause() {
        isPlaying = false
    }

    fun setPlaybackPosition(positionMs: Long) {
        playbackPositionMs = positionMs
    }

    fun onTrimUpdated(data: VideoTrimData, editingComplete: Boolean) {
        pause()
        if (editingComplete && data.isDurationEdited) {
            clip(data.startTimeUs, data.endTimeUs, false)
        } else {
            removeClip(false)
        }
        playbackPositionMs = if (editingComplete) data.startTimeUs / 1000L else data.endTimeUs / 1000L
    }
}
