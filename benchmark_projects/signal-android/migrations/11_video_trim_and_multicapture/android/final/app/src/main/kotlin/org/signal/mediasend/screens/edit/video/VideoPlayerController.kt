package org.signal.mediasend.screens.edit.video

import org.signal.mediasend.VideoTrimData
import org.thoughtcrime.securesms.dependencies.AppDependencies
import kotlin.math.roundToLong

data class VideoPlayerCommand(
    val uri: String,
    val command: VideoEditorViewModel.Command
)

class VideoEditorViewModel {
    sealed interface Event {
        data class ActualPositionChanged(val positionUs: Long) : Event
    }

    sealed interface Command {
        data class PositionDrag(val positionUs: Long) : Command
        data class EndPositionDrag(val positionUs: Long) : Command
    }

    fun sendCommand(uri: String, command: Command, player: VideoPlayer) {
        val type = when (command) {
            is Command.PositionDrag -> "PositionDrag"
            is Command.EndPositionDrag -> "EndPositionDrag"
        }
        val pos = when (command) {
            is Command.PositionDrag -> command.positionUs
            is Command.EndPositionDrag -> command.positionUs
        }
        AppDependencies.platformUi.emitPlayerCommand(uri, type, pos)
        if (player.uri == uri) {
            player.pause()
            player.setTruePlaybackPosition(pos / 1000L)
        }
    }
}

/** v8.32.0 VideoPlayer with setTruePlaybackPosition and clip looping. */
class VideoPlayer {
    var uri: String? = null
        private set
    var isPlaying: Boolean = false
        private set
    private var playerPositionMs: Long = 0L
    var clippedStartUs: Long? = null
        private set
    var clippedEndUs: Long? = null
        private set

    val truePlaybackPositionMs: Long
        get() {
            val base = clippedStartUs?.let { (it / 1000.0).roundToLong() } ?: 0L
            return base + playerPositionMs
        }

    fun load(uri: String) {
        if (this.uri == uri) return
        this.uri = uri
        playerPositionMs = 0L
        clippedStartUs = null
        clippedEndUs = null
        isPlaying = false
    }

    fun clip(fromUs: Long, toUs: Long, playWhenReady: Boolean) {
        val startChanged = clippedStartUs != fromUs || clippedEndUs != toUs
        clippedStartUs = fromUs
        clippedEndUs = toUs
        if (startChanged) {
            playerPositionMs = 0L
        }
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
        playerPositionMs = positionMs.coerceAtLeast(0L)
    }

    /** Seeks to a position in the full video, accounting for clippedStartUs. */
    fun setTruePlaybackPosition(positionMs: Long) {
        val clipOffsetMs = clippedStartUs?.let { (it / 1000.0).roundToLong() } ?: 0L
        setPlaybackPosition((positionMs - clipOffsetMs).coerceAtLeast(0L))
    }

    fun onTrimUpdated(data: VideoTrimData, editingComplete: Boolean) {
        pause()
        if (!editingComplete) {
            removeClip(false)
            setTruePlaybackPosition(data.endTimeUs / 1000L)
        } else {
            if (data.isDurationEdited) {
                clip(data.startTimeUs, data.endTimeUs, false)
            } else {
                removeClip(false)
            }
            setTruePlaybackPosition(data.startTimeUs / 1000L)
        }
    }

    /** Advances playback by deltaMs while looping inside [clippedStartUs, clippedEndUs] when clipped. */
    fun loopTick(deltaMs: Long): Long {
        isPlaying = true
        val startMs = clippedStartUs?.let { it / 1000L } ?: 0L
        val endMs = clippedEndUs?.let { it / 1000L }
        if (endMs != null && endMs > startMs) {
            val span = endMs - startMs
            playerPositionMs = (playerPositionMs + deltaMs) % span
        } else {
            playerPositionMs += deltaMs
        }
        return truePlaybackPositionMs * 1000L
    }
}
