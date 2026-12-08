/*
 * Fixture-backed external leaves standing in for the Matrix Rust SDK and platform services.
 * Production code only sees the interfaces from libraries/matrix/api and libraries/core.
 * Every externally visible SDK call is appended to the effect log.
 */
package io.element.android.benchmark.sdk

import io.element.android.libraries.core.Cancellable
import io.element.android.libraries.core.FeatureFlagService
import io.element.android.libraries.core.FeatureFlags
import io.element.android.libraries.core.Poller
import io.element.android.libraries.matrix.api.CurrentUserMembership
import io.element.android.libraries.matrix.api.EventId
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MessageSearch
import io.element.android.libraries.matrix.api.MessageSearchPaginationState
import io.element.android.libraries.matrix.api.MessageSearchResult
import io.element.android.libraries.matrix.api.MessageSearchService
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomInfo
import io.element.android.libraries.matrix.api.RoomList
import io.element.android.libraries.matrix.api.RoomListFilter
import io.element.android.libraries.matrix.api.RoomListService
import io.element.android.libraries.matrix.api.SdkPendingTask
import io.element.android.libraries.matrix.api.SearchBackfillService
import io.element.android.libraries.matrix.api.SearchBackfillStrategy
import io.element.android.libraries.matrix.api.SessionPaths
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.Normalizer

class EffectLog {
    val rows = JSONArray()
    fun emit(name: String, vararg fields: Pair<String, Any?>) {
        val row = JSONObject().put("name", name)
        fields.forEach { (k, v) -> row.put(k, v ?: JSONObject.NULL) }
        rows.put(row)
    }
}

private fun normalize(value: String): String =
    Normalizer.normalize(value.lowercase(), Normalizer.Form.NFD).replace(Regex("\\p{M}+"), "").trim()

private fun matches(filter: RoomListFilter, room: RoomInfo): Boolean = when (filter) {
    RoomListFilter.None -> true
    RoomListFilter.Joined -> room.currentUserMembership == CurrentUserMembership.JOINED
    is RoomListFilter.NormalizedMatchRoomName -> normalize(room.name).contains(normalize(filter.pattern))
    is RoomListFilter.All -> filter.filters.all { matches(it, room) }
}

/** Polls registered by production code; the fixture clock advances when the SDK reports progress. */
class FixturePoller : Poller {
    private class Entry(val condition: () -> Boolean, val onDone: () -> Unit) {
        var active = true
    }

    private val entries = mutableListOf<Entry>()

    override fun pollWhile(intervalMs: Long, condition: () -> Boolean, onDone: () -> Unit): Cancellable {
        val entry = Entry(condition, onDone)
        entries += entry
        return Cancellable { entry.active = false }
    }

    fun advance() {
        entries.filter { it.active }.forEach { entry ->
            if (!entry.condition()) {
                entry.active = false
                entry.onDone()
            }
        }
        entries.removeAll { !it.active }
    }
}

class FixtureMatrixClient(given: JSONObject, private val log: EffectLog, override val sessionPaths: SessionPaths) : MatrixClient {
    private val rooms: List<RoomInfo> = (given.optJSONArray("rooms") ?: JSONArray()).let { array ->
        (0 until array.length()).map { i ->
            val room = array.getJSONObject(i)
            RoomInfo(RoomId(room.getString("roomId")), room.getString("name"),
                CurrentUserMembership.valueOf(room.optString("membership", "JOINED")))
        }
    }
    private val searches = given.optJSONObject("messageSearch") ?: JSONObject()
    private val backfill = given.optJSONObject("searchBackfill") ?: JSONObject()
    private val tasks = mutableListOf<FixtureTask>()

    private inner class FixtureTask : SdkPendingTask {
        var finished = false
        override fun isRunning() = !finished
        override fun close() {
            log.emit("closeSearchBackfill")
        }
    }

    /** The SDK reports that the running backfills are complete. */
    fun finishBackfills() {
        tasks.forEach { it.finished = true }
    }

    override val roomListService = object : RoomListService {
        override fun createRoomList(): RoomList = object : RoomList {
            private var filter: RoomListFilter = RoomListFilter.None
            override val summaries: List<RoomInfo> get() = rooms.filter { matches(filter, it) }
            override fun updateFilter(filter: RoomListFilter) {
                this.filter = filter
            }
        }
    }

    override val messageSearchService = object : MessageSearchService {
        override fun createMessageSearch(): MessageSearch = object : MessageSearch {
            override var results: List<MessageSearchResult> = emptyList()
            override var paginationState: MessageSearchPaginationState = MessageSearchPaginationState.Idle(endReached = false)
            override fun setQuery(query: String): Result<Unit> {
                val entry = searches.optJSONObject(query)
                val rows = entry?.optJSONArray("results") ?: JSONArray()
                results = (0 until rows.length()).map { i ->
                    val row = rows.getJSONObject(i)
                    MessageSearchResult(RoomId(row.getString("roomId")), EventId(row.getString("eventId")),
                        row.optString("senderId"), row.optString("body"))
                }
                paginationState = MessageSearchPaginationState.Idle(endReached = entry?.optBoolean("endReached", true) ?: query.isNotEmpty())
                return Result.success(Unit)
            }
        }
    }

    override val searchBackfillService = object : SearchBackfillService {
        override fun startSearchBackfill(strategy: SearchBackfillStrategy): Result<SdkPendingTask> {
            log.emit("startSearchBackfill", "strategy" to strategy.name)
            if (backfill.optBoolean("alreadyRunning", false)) {
                return Result.failure(IllegalStateException("A search backfill is already running"))
            }
            return Result.success(FixtureTask().also { tasks += it })
        }
    }

    override fun getRoomInfo(roomId: RoomId): Result<RoomInfo> =
        rooms.firstOrNull { it.id == roomId }?.let { Result.success(it) }
            ?: Result.failure(NoSuchElementException("Unknown room ${roomId.value}"))
}

class FixtureFeatureFlagService(private val flags: JSONObject?) : FeatureFlagService {
    override fun isFeatureEnabled(flag: FeatureFlags): Boolean =
        flags?.takeIf { it.has(flag.name) }?.getBoolean(flag.name) ?: flag.defaultValue
}

/** The session file directory, reset for every mount and seeded with the fixture's persisted files. */
object FixtureSessionFiles {
    const val SEARCH_HISTORY_FILE_NAME = "search_history"

    fun prepare(root: File, given: JSONObject): SessionPaths {
        root.deleteRecursively()
        root.mkdirs()
        if (given.has("persistedSearchHistory")) {
            val value = given.get("persistedSearchHistory")
            File(root, SEARCH_HISTORY_FILE_NAME).writeText(if (value is String) value else value.toString())
        }
        return SessionPaths(root)
    }

    /** Re-reads the persisted search history from disk, as a fresh process would. */
    fun readSearchHistory(root: File): Any {
        val file = File(root, SEARCH_HISTORY_FILE_NAME)
        if (!file.exists()) return JSONObject.NULL
        val text = file.readText()
        return runCatching { JSONArray(text) }.getOrElse { text }
    }
}
