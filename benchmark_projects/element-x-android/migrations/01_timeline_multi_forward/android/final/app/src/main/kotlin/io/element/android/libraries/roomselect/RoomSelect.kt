/*
 * Focused port of libraries/roomselect/{api,impl} (Element X Android v26.10.1):
 * RoomSelectMode, RoomSelectSearchDataSource, RoomSelectRooms, RoomSelectEvent, RoomSelectState, RoomSelectPresenter.
 */
package io.element.android.libraries.roomselect

import io.element.android.libraries.matrix.api.CurrentUserMembership
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomInfo

sealed interface RoomSelectMode {
    /**
     * Forward content from a room to other rooms.
     * @param fromRoomId the room the content is forwarded from. It is excluded from the list of selectable rooms.
     */
    data class Forward(val fromRoomId: RoomId) : RoomSelectMode

    /** Share content coming from outside the application. There is no source room in this mode. */
    data object Share : RoomSelectMode
}

const val DEFAULT_MAX_NUMBER_OF_ROOMS = 10
private const val MAX_SUGGESTIONS_COUNT = 5

data class SelectRoomInfo(
    val roomId: RoomId,
    val name: String,
)

fun RoomInfo.toSelectRoomInfo() = SelectRoomInfo(roomId = id, name = name)

sealed interface SearchBarResultState<out T> {
    data object Initial : SearchBarResultState<Nothing>
    data object NoResultsFound : SearchBarResultState<Nothing>
    data class Results<T>(val results: T) : SearchBarResultState<T>
}

data class RoomSelectRooms(
    val suggestions: List<SelectRoomInfo>,
    val allRooms: List<SelectRoomInfo>,
    val roomsWithoutSuggestions: List<SelectRoomInfo>,
)

/**
 * DataSource for RoomSummaryDetails that can be filtered by a search query,
 * and which only includes rooms the user can forward or share content to.
 */
class RoomSelectSearchDataSource(
    private val client: MatrixClient,
    mode: RoomSelectMode,
) {
    private var searchQuery: String = ""

    // The room the content is forwarded from cannot be a destination. There is no such room when sharing.
    private val excludedRoomId = (mode as? RoomSelectMode.Forward)?.fromRoomId

    private val filterRoomPredicate: (RoomInfo) -> Boolean = { info ->
        info.currentUserMembership == CurrentUserMembership.JOINED &&
            !info.isSpace &&
            info.id != excludedRoomId
    }

    /** The most recently visited rooms. They are only loaded once, and kept for as long as this data source lives. */
    private val loadedSuggestions: List<SelectRoomInfo> = if (mode is RoomSelectMode.Forward) {
        val infos = client.roomListService.roomSummaries().associateBy { it.id }
        client.recentlyVisitedRoomIds()
            .mapNotNull { infos[it] }
            .filter(filterRoomPredicate)
            .take(MAX_SUGGESTIONS_COUNT)
            .map { it.toSelectRoomInfo() }
    } else {
        // Rooms are only suggested when forwarding
        emptyList()
    }

    fun setSearchQuery(searchQuery: String) {
        this.searchQuery = searchQuery
    }

    /** Every list the screen can display, computed together so that the rendered state is always consistent. */
    val rooms: RoomSelectRooms
        get() {
            val allRooms = client.roomListService.roomSummaries()
                .filter(filterRoomPredicate)
                .filter { searchQuery.isBlank() || it.name.contains(searchQuery.trim(), ignoreCase = true) }
                .distinctBy { it.id }
                .map { it.toSelectRoomInfo() }
            val suggestedRoomIds = loadedSuggestions.mapTo(mutableSetOf()) { it.roomId }
            return RoomSelectRooms(
                suggestions = loadedSuggestions,
                allRooms = allRooms,
                roomsWithoutSuggestions = allRooms.filterNot { it.roomId in suggestedRoomIds },
            )
        }
}

sealed interface RoomSelectEvent {
    data class ToggleSelectedRoom(val roomId: RoomId) : RoomSelectEvent
    data class UpdateQuery(val query: String) : RoomSelectEvent
}

data class RoomSelectState(
    val mode: RoomSelectMode,
    val maxNumberOfRooms: Int,
    val resultState: SearchBarResultState<List<SelectRoomInfo>>,
    val suggestions: List<SelectRoomInfo>,
    val searchQuery: String,
    val selectedRooms: List<SelectRoomInfo>,
) {
    val canSelectMoreRooms = selectedRooms.size < maxNumberOfRooms
}

class RoomSelectPresenter(
    private val mode: RoomSelectMode,
    private val maxNumberOfRooms: Int,
    client: MatrixClient,
) {
    private val dataSource = RoomSelectSearchDataSource(client, mode)
    private var selectedRooms: List<SelectRoomInfo> = emptyList()
    private var query: String = ""

    val state: RoomSelectState
        get() {
            val rooms = dataSource.rooms
            val suggestions = if (query.isBlank()) rooms.suggestions else emptyList()
            // While searching the suggestions are hidden, so their rooms have to be part of the results
            val displayedRooms = if (query.isBlank()) rooms.roomsWithoutSuggestions else rooms.allRooms
            val resultState = when {
                displayedRooms.isNotEmpty() -> SearchBarResultState.Results(displayedRooms)
                query.isNotBlank() -> SearchBarResultState.NoResultsFound
                else -> SearchBarResultState.Initial
            }
            return RoomSelectState(
                mode = mode,
                maxNumberOfRooms = maxNumberOfRooms,
                resultState = resultState,
                suggestions = suggestions,
                searchQuery = query,
                selectedRooms = selectedRooms,
            )
        }

    fun handleEvent(event: RoomSelectEvent) {
        when (event) {
            is RoomSelectEvent.ToggleSelectedRoom -> {
                val index = selectedRooms.indexOfFirst { it.roomId == event.roomId }
                selectedRooms = if (index >= 0) {
                    selectedRooms.filterIndexed { i, _ -> i != index }
                } else {
                    val rooms = dataSource.rooms
                    val room = (rooms.suggestions + rooms.allRooms).firstOrNull { it.roomId == event.roomId } ?: return
                    selectedRooms + room
                }
            }
            is RoomSelectEvent.UpdateQuery -> {
                query = event.query
                dataSource.setSearchQuery(event.query)
            }
        }
    }
}
