/*
 * Fixture-backed implementations of org.thoughtcrime.securesms.sdk leaves. Do not change this file.
 */
package org.thoughtcrime.securesms.benchmark.sdk

import org.json.JSONArray
import org.json.JSONObject
import org.thoughtcrime.securesms.sdk.BackgroundExecutor
import org.thoughtcrime.securesms.sdk.BlobStore
import org.thoughtcrime.securesms.sdk.Cancellable
import org.thoughtcrime.securesms.sdk.EnvironmentConfig
import org.thoughtcrime.securesms.sdk.MainScheduler
import org.thoughtcrime.securesms.sdk.MediaDecoder
import org.thoughtcrime.securesms.sdk.PlatformUi
import org.thoughtcrime.securesms.sdk.ThumbnailCallback
import org.thoughtcrime.securesms.sdk.UploadService
import org.thoughtcrime.securesms.sdk.VideoFixtureInfo
import org.thoughtcrime.securesms.sdk.WallClock

class EffectLog {
    val rows = JSONArray()

    fun emit(name: String, vararg fields: Pair<String, Any?>) {
        val row = JSONObject().put("name", name)
        fields.forEach { (k, v) -> row.put(k, toJsonValue(v)) }
        rows.put(row)
    }

    fun emitMap(name: String, fields: Map<String, Any?>) {
        val row = JSONObject().put("name", name)
        fields.forEach { (k, v) -> row.put(k, toJsonValue(v)) }
        rows.put(row)
    }

    fun clear() {
        while (rows.length() > 0) rows.remove(0)
    }

    private fun toJsonValue(value: Any?): Any = when (value) {
        null -> JSONObject.NULL
        is Map<*, *> -> JSONObject().apply { value.forEach { (k, v) -> put(k.toString(), toJsonValue(v)) } }
        is Iterable<*> -> JSONArray().apply { value.forEach { put(toJsonValue(it)) } }
        else -> value
    }
}

class FixtureClock : MainScheduler, WallClock {
    private class Task(val time: Long, val seq: Long, val block: () -> Unit) {
        var cancelled = false
    }

    var now: Long = 1_000_000L
        private set
    private var seq = 0L
    private val tasks = mutableListOf<Task>()

    override fun currentTimeMillis(): Long = now

    override fun post(block: () -> Unit) {
        postDelayed(0, block)
    }

    override fun postDelayed(delayMs: Long, block: () -> Unit): Cancellable {
        val task = Task(now + delayMs, seq++, block)
        tasks += task
        return Cancellable { task.cancelled = true }
    }

    fun advance(ms: Long) {
        val target = now + ms
        while (true) {
            val next = tasks.filter { !it.cancelled && it.time <= target }
                .minWithOrNull(compareBy({ it.time }, { it.seq })) ?: break
            tasks.remove(next)
            if (next.time > now) now = next.time
            next.block()
        }
        now = target
        tasks.removeAll { it.cancelled }
    }

    fun drainDue() {
        while (true) {
            val next = tasks.filter { !it.cancelled && it.time <= now }
                .minWithOrNull(compareBy({ it.time }, { it.seq })) ?: break
            tasks.remove(next)
            next.block()
        }
        tasks.removeAll { it.cancelled }
    }
}

class FixtureExecutor : BackgroundExecutor {
    private val queue = ArrayDeque<() -> Unit>()

    override fun execute(block: () -> Unit) {
        queue.addLast(block)
    }

    fun drain(): Boolean {
        if (queue.isEmpty()) return false
        while (queue.isNotEmpty()) {
            queue.removeFirst().invoke()
        }
        return true
    }
}

class FixtureBlobStore(given: JSONObject, private val log: EffectLog) : BlobStore {
    private val files = linkedMapOf<String, String>()

    init {
        val blobs = given.optJSONObject("blobs") ?: JSONObject()
        blobs.keys().forEach { path -> files[path] = blobs.getString(path) }
    }

    override fun write(uri: String, data: String): String {
        files[uri] = data
        log.emit("blobWrite", "path" to uri)
        return uri
    }

    override fun exists(path: String?): Boolean = path != null && path in files

    override fun delete(path: String) {
        if (files.remove(path) != null) {
            log.emit("blobDelete", "path" to path)
        }
    }
}

class FixtureMediaDecoder(
    given: JSONObject,
    private val scheduler: MainScheduler,
    private val log: EffectLog
) : MediaDecoder {
    private val videos = linkedMapOf<String, VideoFixtureInfo>()

    init {
        val obj = given.optJSONObject("videos") ?: JSONObject()
        obj.keys().forEach { uri ->
            val v = obj.getJSONObject(uri)
            videos[uri] = VideoFixtureInfo(
                uri = uri,
                durationUs = v.optLong("durationUs", 10_000_000L),
                sizeBytes = v.optLong("sizeBytes", 4_000_000L),
                transcodeRequired = v.optBoolean("transcodeRequired", true),
                transcodeDurationMs = v.optLong("transcodeDurationMs", 1500L),
                workerStalled = v.optBoolean("workerStalled", false),
                unblocksOnForceRelease = v.optBoolean("unblocksOnForceRelease", true),
                workerWedgedOnForceRelease = v.optBoolean("workerWedgedOnForceRelease", false),
                failEncoding = v.optBoolean("failEncoding", false),
                decoderName = v.optString("decoderName", "OMX.qcom.video.decoder.avc"),
                decodeDelayMs = v.optLong("decodeDelayMs", 0L)
            )
        }
    }

    override fun inspectVideo(uri: String): VideoFixtureInfo? = videos[uri]

    override fun extractThumbnails(uri: String, count: Int, resolutionPx: Int, callback: ThumbnailCallback): Cancellable {
        val info = videos[uri]
        if (info == null) {
            callback.onFailed()
            return Cancellable {}
        }
        log.emit("thumbnailDecode", "uri" to uri, "count" to count)
        var cancelled = false
        val emitAll = {
            if (!cancelled) {
                callback.onDurationKnown(info.durationUs)
                for (i in 0 until count) {
                    if (cancelled) break
                    callback.onThumbnail(i, "frame:${uri}:${i}:${resolutionPx}")
                }
                if (!cancelled) callback.onComplete()
            }
        }
        if (info.decodeDelayMs > 0L) {
            val handle = scheduler.postDelayed(info.decodeDelayMs) { emitAll() }
            return Cancellable {
                cancelled = true
                handle.cancel()
            }
        } else {
            emitAll()
            return Cancellable { cancelled = true }
        }
    }
}

class FixtureUploadService(private val log: EffectLog) : UploadService {
    private val active = linkedSetOf<String>()

    override fun preUpload(uri: String, recipientId: Long?): String {
        active.add(uri)
        log.emit("preUploadStart", "uri" to uri)
        return "att:$uri"
    }

    override fun cancelUpload(uri: String) {
        if (active.remove(uri)) {
            log.emit("preUploadCancel", "uri" to uri)
        }
    }

    override fun updateCaptions(captions: Map<String, String?>) = Unit

    override fun updateDisplayOrder(urisInOrder: List<String>) = Unit

    override fun deleteAbandonedAttachments() {
        log.emit("deleteAbandonedAttachments")
    }

    override fun commitSend(items: List<Map<String, Any?>>, message: String?, isViewOnce: Boolean) {
        log.emit("sendCommitted", "items" to items, "message" to message, "isViewOnce" to isViewOnce)
    }
}

class FixturePlatformUi(private val log: EffectLog) : PlatformUi {
    override fun showSnackbar(message: String, args: List<Any>) {
        log.emit("snackbar", "message" to message, "args" to args)
    }

    override fun showToast(message: String) {
        log.emit("toast", "message" to message)
    }

    override fun emitPlayerCommand(uri: String, type: String, positionUs: Long) {
        log.emit("playerCommand", "uri" to uri, "type" to type, "positionUs" to positionUs)
    }

    override fun closeScreen() {
        log.emit("closeScreen")
    }

    override fun recordEffect(name: String, fields: Map<String, Any?>) {
        log.emitMap(name, fields)
    }
}

class FixtureEnvironmentConfig(given: JSONObject) : EnvironmentConfig {
    override val isCameraFirst: Boolean = given.optBoolean("isCameraFirst", false)
    override val maxSelection: Int = given.optInt("maxSelection", 32)
    override val recipientId: Long? = if (given.has("recipientId") && !given.isNull("recipientId")) given.getLong("recipientId") else null
    override val isPreUploadEnabled: Boolean = given.optBoolean("isPreUploadEnabled", false)
    override val isMetered: Boolean = given.optBoolean("isMetered", false)
    override val initialQuality: String = given.optString("sentMediaQuality", "STANDARD")
    override val videoTranscodeAvailable: Boolean = given.optBoolean("videoTranscodeAvailable", true)
    override val standardMaxDurationSec: Int = given.optInt("standardMaxDurationSec", 900)
    override val highMaxDurationSec: Int = given.optInt("highMaxDurationSec", 360)
}
