/*
 * Port of features/home/impl/.../search/history/{SearchHistoryResult,SearchHistoryStore,SearchHistoryFileStore,
 * DefaultSearchHistoryFileStore,DefaultSearchHistoryStore}.kt (Element X Android v26.10.0).
 * kotlinx.serialization is replaced by org.json, and EncryptedFile by a plain file in the session directory.
 */
package io.element.android.features.home.impl.search.history

import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.RoomId
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * A single entry in the global search history: either the term used to perform a search (when the keyboard
 * search action is triggered) or the id of a room opened from the search results.
 */
sealed interface SearchHistoryResult {
    val id: String

    data class Query(val term: String) : SearchHistoryResult {
        override val id: String = term
    }

    data class Room(val roomId: RoomId) : SearchHistoryResult {
        override val id: String = roomId.value
    }
}

/** Maximum number of entries kept in the search history. */
const val MAX_SEARCH_HISTORY_SIZE = 25

/**
 * Stores the global search history for the current session, most recent entry first, capped to
 * [MAX_SEARCH_HISTORY_SIZE] entries.
 */
interface SearchHistoryStore {
    val history: List<SearchHistoryResult>

    /** Registers [listener], called whenever the history changes. */
    fun addListener(listener: (List<SearchHistoryResult>) -> Unit)

    /** Add [result] at the front; an equal entry is moved to the front instead of being duplicated. */
    fun add(result: SearchHistoryResult)

    fun remove(result: SearchHistoryResult)

    fun clear()
}

/** Low level, raw byte read/write of the persisted search history. */
interface SearchHistoryFileStore {
    /** Return the persisted bytes, or `null` if nothing has been persisted yet. */
    fun read(): ByteArray?

    /** Persist [bytes], replacing any previously persisted content. */
    fun write(bytes: ByteArray)

    /** Delete any persisted content. */
    fun delete(): Boolean
}

private const val SEARCH_HISTORY_FILE_NAME = "search_history"

/** Persists the search history in a file inside the current session file directory. */
class DefaultSearchHistoryFileStore(matrixClient: MatrixClient) : SearchHistoryFileStore {
    private val file: File by lazy {
        File(matrixClient.sessionPaths.fileDirectory, SEARCH_HISTORY_FILE_NAME)
    }

    override fun read(): ByteArray? {
        if (!file.exists()) return null
        return file.readBytes()
    }

    override fun write(bytes: ByteArray) {
        file.parentFile?.takeIf { !it.exists() }?.mkdirs()
        file.writeBytes(bytes)
    }

    override fun delete(): Boolean = file.delete()
}

class DefaultSearchHistoryStore(
    private val fileStore: SearchHistoryFileStore,
) : SearchHistoryStore {
    private var cache: List<SearchHistoryResult> = emptyList()
    private var isLoaded = false
    private val listeners = mutableListOf<(List<SearchHistoryResult>) -> Unit>()

    override val history: List<SearchHistoryResult>
        get() {
            ensureLoaded()
            return cache
        }

    override fun addListener(listener: (List<SearchHistoryResult>) -> Unit) {
        listeners += listener
    }

    override fun add(result: SearchHistoryResult) {
        ensureLoaded()
        val updated = buildList {
            add(result)
            // Deduplicate: an equal entry is moved to the front rather than being duplicated.
            addAll(cache.filterNot { it == result })
        }
            .distinct()
            .take(MAX_SEARCH_HISTORY_SIZE)
        update(updated)
        persist(updated)
    }

    override fun remove(result: SearchHistoryResult) {
        ensureLoaded()
        val updated = cache.filterNot { it == result }
        update(updated)
        persist(updated)
    }

    override fun clear() {
        isLoaded = true
        update(emptyList())
        runCatching { fileStore.delete() }
    }

    private fun update(items: List<SearchHistoryResult>) {
        cache = items
        listeners.toList().forEach { it(items) }
    }

    private fun ensureLoaded() {
        if (isLoaded) return
        cache = readFromDisk()
        isLoaded = true
    }

    private fun readFromDisk(): List<SearchHistoryResult> {
        return runCatching {
            val bytes = fileStore.read() ?: return@runCatching emptyList()
            decode(bytes.decodeToString())
        }.getOrElse {
            // Failed to read search history, resetting it
            emptyList()
        }
    }

    private fun persist(items: List<SearchHistoryResult>) {
        runCatching { fileStore.write(encode(items).encodeToByteArray()) }
    }

    private fun encode(items: List<SearchHistoryResult>): String = JSONArray(items.map { item ->
        when (item) {
            is SearchHistoryResult.Query -> JSONObject().put("type", "query").put("term", item.term)
            is SearchHistoryResult.Room -> JSONObject().put("type", "room").put("roomId", item.roomId.value)
        }
    }).toString()

    private fun decode(text: String): List<SearchHistoryResult> {
        val array = JSONArray(text)
        return (0 until array.length()).map { i ->
            val item = array.getJSONObject(i)
            when (val type = item.getString("type")) {
                "query" -> SearchHistoryResult.Query(item.getString("term"))
                "room" -> SearchHistoryResult.Room(RoomId(item.getString("roomId")))
                else -> error("Unknown search history entry type $type")
            }
        }
    }
}
