/*
 * Focused port of the Element X Android v26.09.2 Matrix API used by the global search screen.
 * The Rust SDK sits behind these interfaces; the benchmark app binds them to fixture-backed leaves.
 */
package io.element.android.libraries.matrix.api

import java.io.File

@JvmInline
value class RoomId(val value: String)

@JvmInline
value class EventId(val value: String)

enum class CurrentUserMembership { JOINED, INVITED, LEFT }

data class RoomInfo(
    val id: RoomId,
    val name: String,
    val currentUserMembership: CurrentUserMembership,
)

/** Filters understood by the SDK room list. */
sealed interface RoomListFilter {
    data object None : RoomListFilter
    data object Joined : RoomListFilter
    data class NormalizedMatchRoomName(val pattern: String) : RoomListFilter
    data class All(val filters: List<RoomListFilter>) : RoomListFilter

    companion object {
        fun all(vararg filters: RoomListFilter): RoomListFilter = All(filters.toList())
    }
}

interface RoomList {
    /** The rooms matching the current filter, in room list order. */
    val summaries: List<RoomInfo>
    fun updateFilter(filter: RoomListFilter)
}

interface RoomListService {
    fun createRoomList(): RoomList
}

data class MessageSearchResult(
    val roomId: RoomId,
    val eventId: EventId,
    val senderId: String,
    val body: String,
)

sealed interface MessageSearchPaginationState {
    data class Idle(val endReached: Boolean) : MessageSearchPaginationState
    data object Loading : MessageSearchPaginationState
}

interface MessageSearch {
    val results: List<MessageSearchResult>
    val paginationState: MessageSearchPaginationState
    fun setQuery(query: String): Result<Unit>
}

interface MessageSearchService {
    fun createMessageSearch(): MessageSearch
}

/** A long running SDK task, which can be polled and cancelled. */
interface SdkPendingTask {
    fun isRunning(): Boolean
    fun close()
}

enum class SearchBackfillStrategy { FOREGROUND, BACKGROUND }

/** Backfills the local search index from the server, so that message search can return older results. */
interface SearchBackfillService {
    /** Starts a backfill, or fails if one is already running. */
    fun startSearchBackfill(strategy: SearchBackfillStrategy): Result<SdkPendingTask>
}

class SessionPaths(val fileDirectory: File)

interface MatrixClient {
    val roomListService: RoomListService
    val messageSearchService: MessageSearchService
    val searchBackfillService: SearchBackfillService
    val sessionPaths: SessionPaths

    fun getRoomInfo(roomId: RoomId): Result<RoomInfo>
}
