/*
 * Platform leaves of the Signal video trim & multi-capture slice. Do not change this file.
 */
package org.thoughtcrime.securesms.sdk

fun interface Cancellable {
    fun cancel()
}

interface MainScheduler {
    fun post(block: () -> Unit)
    fun postDelayed(delayMs: Long, block: () -> Unit): Cancellable
}

interface BackgroundExecutor {
    fun execute(block: () -> Unit)
}

interface WallClock {
    fun currentTimeMillis(): Long
}

interface BlobStore {
    fun write(uri: String, data: String): String
    fun exists(path: String?): Boolean
    fun delete(path: String)
}

data class VideoFixtureInfo(
    val uri: String,
    val durationUs: Long,
    val sizeBytes: Long,
    val transcodeRequired: Boolean,
    val transcodeDurationMs: Long,
    val workerStalled: Boolean,
    val unblocksOnForceRelease: Boolean,
    val workerWedgedOnForceRelease: Boolean,
    val failEncoding: Boolean,
    val decoderName: String,
    val decodeDelayMs: Long
)

interface ThumbnailCallback {
    fun onDurationKnown(durationUs: Long)
    fun onThumbnail(index: Int, frameToken: String)
    fun onComplete()
    fun onFailed()
}

interface MediaDecoder {
    fun inspectVideo(uri: String): VideoFixtureInfo?
    fun extractThumbnails(uri: String, count: Int, resolutionPx: Int, callback: ThumbnailCallback): Cancellable
}

interface UploadService {
    fun preUpload(uri: String, recipientId: Long?): String
    fun cancelUpload(uri: String)
    fun updateCaptions(captions: Map<String, String?>)
    fun updateDisplayOrder(urisInOrder: List<String>)
    fun deleteAbandonedAttachments()
    fun commitSend(items: List<Map<String, Any?>>, message: String?, isViewOnce: Boolean)
}

interface PlatformUi {
    fun showSnackbar(message: String, args: List<Any>)
    fun showToast(message: String)
    fun emitPlayerCommand(uri: String, type: String, positionUs: Long)
    fun closeScreen()
    fun recordEffect(name: String, fields: Map<String, Any?> = emptyMap())
}

interface EnvironmentConfig {
    val isCameraFirst: Boolean
    val maxSelection: Int
    val recipientId: Long?
    val isPreUploadEnabled: Boolean
    val isMetered: Boolean
    val initialQuality: String
    val videoTranscodeAvailable: Boolean
    val standardMaxDurationSec: Int
    val highMaxDurationSec: Int
}
