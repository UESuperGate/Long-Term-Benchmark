package org.thoughtcrime.securesms.video

import org.thoughtcrime.securesms.dependencies.AppDependencies
import org.thoughtcrime.securesms.sdk.Cancellable

fun interface TranscoderCancelationSignal {
    fun isCanceled(): Boolean
}

open class EncodingException(message: String, val decoderName: String? = null) : Exception(message)

class TranscodeAbortedException(message: String) : EncodingException(message)

data class TranscodeStateSnapshot(
    val status: String = "idle",
    val abortReason: String? = null,
    val forceReleased: Boolean = false,
    val abandonedWorker: Boolean = false,
    val progressPercent: Int = 0,
    val activeUri: String? = null
)

class VideoTrackConverter(
    private val uri: String,
    private val unblocksOnForceRelease: Boolean
) {
    var released: Boolean = false
        private set

    fun forceRelease(): Boolean {
        released = true
        AppDependencies.platformUi.recordEffect("transcodeForceRelease", mapOf("uri" to uri))
        return unblocksOnForceRelease
    }
}

/**
 * v8.32.0 MediaConverter with watchdog polling, stall timeout (30s), abort grace (5s),
 * VideoTrackConverter.forceRelease, and TranscodeAbortedException.
 */
class MediaConverter {
    companion object {
        const val WATCHDOG_POLL_MS = 1000L
        const val STALL_TIMEOUT_MS = 30_000L
        const val ABORT_GRACE_MS = 5_000L
    }

    var snapshot: TranscodeStateSnapshot = TranscodeStateSnapshot()
        private set

    private var cancelationSignal: TranscoderCancelationSignal? = null
    private var watchdogTask: Cancellable? = null
    private var workerTask: Cancellable? = null

    fun setCancelationSignal(signal: TranscoderCancelationSignal?) {
        cancelationSignal = signal
    }

    fun convert(
        uri: String,
        onComplete: () -> Unit,
        onError: (EncodingException) -> Unit
    ) {
        val info = AppDependencies.mediaDecoder.inspectVideo(uri)
        if (info == null) {
            snapshot = TranscodeStateSnapshot(status = "failed", activeUri = uri)
            onError(EncodingException("Missing video source"))
            return
        }

        AppDependencies.platformUi.recordEffect("transcodeStart", mapOf("uri" to uri))
        snapshot = TranscodeStateSnapshot(status = "running", progressPercent = 0, activeUri = uri)

        val clock = AppDependencies.clock
        val startTime = clock.currentTimeMillis()
        var lastProgressTime = startTime
        var abortReason: String? = null
        var cancelTime = 0L
        var forceReleaseTime = 0L
        var forceReleased = false
        var finished = false
        val videoConverter = VideoTrackConverter(uri, info.unblocksOnForceRelease)

        fun stopTasks() {
            finished = true
            watchdogTask?.cancel()
            workerTask?.cancel()
        }

        fun failWithAbort(reason: String, abandoned: Boolean) {
            stopTasks()
            AppDependencies.platformUi.recordEffect("transcodeAborted", mapOf("uri" to uri, "reason" to reason))
            AppDependencies.platformUi.recordEffect("tempFileDeleted", mapOf("uri" to uri))
            snapshot = TranscodeStateSnapshot(
                status = "aborted",
                abortReason = reason,
                forceReleased = forceReleased,
                abandonedWorker = abandoned,
                progressPercent = snapshot.progressPercent,
                activeUri = uri
            )
            onError(TranscodeAbortedException("Transcode aborted: $reason"))
        }

        if (!info.workerStalled) {
            workerTask = AppDependencies.mainScheduler.postDelayed(info.transcodeDurationMs) {
                if (finished) return@postDelayed
                lastProgressTime = clock.currentTimeMillis()
                if (abortReason != null) {
                    failWithAbort(abortReason!!, abandoned = false)
                } else if (info.failEncoding) {
                    stopTasks()
                    AppDependencies.platformUi.recordEffect("transcodeFailed", mapOf("uri" to uri))
                    AppDependencies.platformUi.recordEffect("tempFileDeleted", mapOf("uri" to uri))
                    snapshot = TranscodeStateSnapshot(status = "failed", activeUri = uri)
                    onError(EncodingException("Encoding failed", info.decoderName))
                } else {
                    stopTasks()
                    AppDependencies.platformUi.recordEffect("transcodeComplete", mapOf("uri" to uri))
                    snapshot = TranscodeStateSnapshot(status = "succeeded", progressPercent = 100, activeUri = uri)
                    onComplete()
                }
            }
        }

        fun schedulePoll() {
            if (finished) return
            watchdogTask = AppDependencies.mainScheduler.postDelayed(WATCHDOG_POLL_MS) {
                if (finished) return@postDelayed
                val now = clock.currentTimeMillis()

                if (forceReleaseTime > 0L) {
                    if (now - forceReleaseTime > ABORT_GRACE_MS) {
                        failWithAbort("${abortReason} (worker abandoned)", abandoned = true)
                        return@postDelayed
                    }
                    schedulePoll()
                    return@postDelayed
                }

                if (cancelTime > 0L) {
                    if (!info.workerStalled && abortReason != null) {
                        failWithAbort(abortReason!!, abandoned = false)
                        return@postDelayed
                    }
                    if (now - cancelTime > ABORT_GRACE_MS) {
                        forceReleaseTime = now
                        forceReleased = true
                        val unblocked = videoConverter.forceRelease()
                        if (unblocked && !info.workerWedgedOnForceRelease) {
                            failWithAbort(abortReason ?: "cancelled", abandoned = false)
                            return@postDelayed
                        }
                    }
                    schedulePoll()
                    return@postDelayed
                }

                val stallDuration = now - lastProgressTime
                if (cancelationSignal?.isCanceled() == true) {
                    abortReason = "cancelled"
                    cancelTime = now
                    if (!info.workerStalled) {
                        failWithAbort("cancelled", abandoned = false)
                        return@postDelayed
                    }
                } else if (stallDuration > STALL_TIMEOUT_MS) {
                    abortReason = "no progress for ${stallDuration}ms"
                    forceReleaseTime = now
                    forceReleased = true
                    val unblocked = videoConverter.forceRelease()
                    if (unblocked && !info.workerWedgedOnForceRelease) {
                        failWithAbort(abortReason!!, abandoned = false)
                        return@postDelayed
                    }
                }

                schedulePoll()
            }
        }

        schedulePoll()
    }
}

class StreamingTranscoder {
    private val converter = MediaConverter()
    private var cancelled = false

    val snapshot: TranscodeStateSnapshot
        get() = converter.snapshot

    fun transcode(
        uri: String,
        onComplete: () -> Unit,
        onError: (EncodingException) -> Unit
    ) {
        cancelled = false
        converter.setCancelationSignal { cancelled }
        converter.convert(uri, onComplete, onError)
    }

    fun abort() {
        cancelled = true
    }

    fun markSkipped(uri: String) {
        // Explicit skipped state when transcoding is unavailable and video is untrimmed.
        skippedSnapshot = TranscodeStateSnapshot(status = "skipped", activeUri = uri)
    }

    var skippedSnapshot: TranscodeStateSnapshot? = null
        private set

    val currentSnapshot: TranscodeStateSnapshot
        get() = skippedSnapshot ?: converter.snapshot
}
