package org.thoughtcrime.securesms.video

import org.thoughtcrime.securesms.dependencies.AppDependencies
import org.thoughtcrime.securesms.sdk.Cancellable

open class EncodingException(message: String, val decoderName: String? = null) : Exception(message)

data class TranscodeStateSnapshot(
    val status: String = "idle",
    val abortReason: String? = null,
    val forceReleased: Boolean = false,
    val abandonedWorker: Boolean = false,
    val progressPercent: Int = 0,
    val activeUri: String? = null
)

/** v8.30.3 MediaConverter: runs doConvert directly with no watchdog, cancelation signal, or TranscodeAbortedException. */
class MediaConverter {
    var snapshot: TranscodeStateSnapshot = TranscodeStateSnapshot()
        private set
    private var pendingTask: Cancellable? = null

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

        if (info.workerStalled) {
            // Base v8.30.3 has no watchdog or cancelation signal polling: stalled conversions stay stuck running.
            return
        }

        if (info.failEncoding) {
            pendingTask = AppDependencies.mainScheduler.postDelayed(info.transcodeDurationMs) {
                AppDependencies.platformUi.recordEffect("transcodeFailed", mapOf("uri" to uri))
                AppDependencies.platformUi.recordEffect("tempFileDeleted", mapOf("uri" to uri))
                snapshot = TranscodeStateSnapshot(status = "failed", activeUri = uri)
                onError(EncodingException("Encoding failed", info.decoderName))
            }
            return
        }

        pendingTask = AppDependencies.mainScheduler.postDelayed(info.transcodeDurationMs) {
            AppDependencies.platformUi.recordEffect("transcodeComplete", mapOf("uri" to uri))
            snapshot = TranscodeStateSnapshot(status = "succeeded", progressPercent = 100, activeUri = uri)
            onComplete()
        }
    }

    fun abortRequested() {
        // v8.30.3 has no cancelation signal / watchdog abort path for stuck or active MediaConverter runs.
    }
}
