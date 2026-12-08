/*
 * Fixture-backed implementations of org.thoughtcrime.securesms.sdk leaves. Do not change this file.
 */
package org.thoughtcrime.securesms.benchmark.sdk

import org.json.JSONArray
import org.json.JSONObject
import org.thoughtcrime.securesms.sdk.AccountValues
import org.thoughtcrime.securesms.sdk.BackgroundExecutor
import org.thoughtcrime.securesms.sdk.BlobStore
import org.thoughtcrime.securesms.sdk.Cancellable
import org.thoughtcrime.securesms.sdk.Job
import org.thoughtcrime.securesms.sdk.JobManager
import org.thoughtcrime.securesms.sdk.MainScheduler
import org.thoughtcrime.securesms.sdk.MessageSender
import org.thoughtcrime.securesms.sdk.PlatformUi
import org.thoughtcrime.securesms.sdk.RemoteConfigValues
import org.thoughtcrime.securesms.sdk.SqlDatabase
import org.thoughtcrime.securesms.sdk.SqlTable
import org.thoughtcrime.securesms.sdk.StorageService
import org.thoughtcrime.securesms.sdk.WallClock
import java.io.IOException

class EffectLog {
    val rows = JSONArray()

    fun emit(name: String, vararg fields: Pair<String, Any?>) {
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
    private class Task(val time: Long, val seq: Long, val block: () -> Unit) { var cancelled = false }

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
        now += ms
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

class FixtureSqlTable(initialRows: List<Map<String, Any?>>) : SqlTable {
    override val rows: MutableList<MutableMap<String, Any?>> = mutableListOf()
    private var nextId: Long = 1L

    init {
        initialRows.forEach { raw ->
            val copy = raw.toMutableMap()
            val id = (copy["_id"] as? Number)?.toLong()
            if (id != null) {
                if (id >= nextId) nextId = id + 1
            } else {
                copy["_id"] = nextId++
            }
            rows.add(copy)
        }
    }

    override fun insert(values: Map<String, Any?>): Long {
        val copy = values.toMutableMap()
        val id = (copy["_id"] as? Number)?.toLong() ?: nextId++
        copy["_id"] = id
        if (id >= nextId) nextId = id + 1
        rows.add(copy)
        return id
    }

    override fun delete(row: Map<String, Any?>) {
        rows.remove(row)
    }
}

class FixtureSqlDatabase(given: JSONObject) : SqlDatabase {
    private val tables = mutableMapOf<String, FixtureSqlTable>()

    init {
        val db = given.optJSONObject("database") ?: JSONObject()
        for (name in listOf("sticker_pack", "sticker", "attachment")) {
            val arr = db.optJSONArray(name) ?: JSONArray()
            val list = (0 until arr.length()).map { idx -> jsonObjectToMap(arr.getJSONObject(idx)) }.toMutableList()
            if (name == "sticker") {
                db.optJSONObject("seedFavorites")?.let { seed ->
                    val packId = seed.getString("packId")
                    val count = seed.getInt("count")
                    val filePath = seed.getString("filePath")
                    val baseFavoritedAt = seed.optLong("baseFavoritedAt", 100L)
                    for (i in 1..count) {
                        list.add(
                            mapOf(
                                "pack_id" to packId,
                                "sticker_id" to i,
                                "cover" to 0,
                                "emoji" to "⭐",
                                "content_type" to "image/webp",
                                "file_path" to filePath,
                                "last_used" to 0,
                                "favorited_at" to (baseFavoritedAt + i)
                            )
                        )
                    }
                }
            }
            tables[name] = FixtureSqlTable(list)
        }
    }

    override fun table(name: String): SqlTable = tables.getOrPut(name) { FixtureSqlTable(emptyList()) }

    companion object {
        fun jsonObjectToMap(obj: JSONObject): Map<String, Any?> {
            val map = linkedMapOf<String, Any?>()
            obj.keys().forEach { key ->
                val v = obj.get(key)
                map[key] = if (v == JSONObject.NULL) null else v
            }
            return map
        }
    }
}

class FixtureBlobStore(given: JSONObject, private val log: EffectLog) : BlobStore {
    private val files = linkedMapOf<String, String>()
    private val failReads = mutableSetOf<String>()
    private var nextBlobId = 1

    init {
        val blobs = given.optJSONObject("blobs") ?: JSONObject()
        blobs.keys().forEach { path -> files[path] = blobs.getString(path) }
        val fails = given.optJSONArray("failBlobReads") ?: JSONArray()
        for (i in 0 until fails.length()) failReads.add(fails.getString(i))
    }

    override fun write(data: String): String {
        val path = "/data/blobs/sticker_${nextBlobId++}.webp"
        files[path] = data
        log.emit("blobWrite", "path" to path)
        return path
    }

    override fun read(path: String): String {
        if (path in failReads) throw IOException("corrupt blob at $path")
        return files[path] ?: throw IOException("missing blob at $path")
    }

    override fun delete(path: String) {
        if (files.remove(path) != null) {
            log.emit("blobDelete", "path" to path)
        }
    }

    fun exists(path: String?): Boolean = path != null && path in files
}

class FixtureRemoteConfig(given: JSONObject) : RemoteConfigValues {
    override val internalUser: Boolean = given.optBoolean("internalUser", true)
}

class FixtureAccountValues(given: JSONObject) : AccountValues {
    override val isMultiDevice: Boolean = given.optBoolean("isMultiDevice", false)
}

class FixtureJobManager(private val log: EffectLog) : JobManager {
    override fun add(job: Job) {
        log.emit("enqueueJob", "factoryKey" to job.factoryKey, "data" to job.serialize())
    }
}

class FixtureStorageService(private val log: EffectLog) : StorageService {
    override fun scheduleSyncForDataChange() {
        log.emit("scheduleStorageSync")
    }
}

class FixtureMessageSender(private val log: EffectLog) : MessageSender {
    override fun sendSticker(packId: String, packKey: String, stickerId: Int, emoji: String) {
        log.emit("sendSticker", "packId" to packId, "packKey" to packKey, "stickerId" to stickerId, "emoji" to emoji)
    }
}

class FixturePlatformUi(private val log: EffectLog) : PlatformUi {
    override fun showSnackbar(message: String, args: List<Any>) {
        log.emit("snackbar", "message" to message, "args" to args)
    }

    override fun startActivity(activity: String, extras: Map<String, Any?>) {
        log.emit("startActivity", "activity" to activity, "extras" to extras)
    }
}
