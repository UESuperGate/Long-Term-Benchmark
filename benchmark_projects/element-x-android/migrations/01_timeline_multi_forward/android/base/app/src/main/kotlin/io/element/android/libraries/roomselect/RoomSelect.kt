/*
 * Focused port of libraries/roomselect/{api,impl} (Element X Android v26.09.4):
 * RoomSelectMode, RoomSelectSearchDataSource, RoomSelectEvent, RoomSelectState, RoomSelectPresenter.
 */
package io.element.android.libraries.roomselect

import io.element.android.libraries.matrix.api.CurrentUserMembership
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomInfo

enum class RoomSelectMode {
    Forward,
    Share,
}

const val DEFAULT_MAX_NUMBER_OF_ROOMS = 10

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

/**
 * DataSource for RoomSummaryDetails that can be filtered by a search query,
 * and which only includes rooms the user has joined.
 */
class RoomSelectSearchDataSource(
    private val client: MatrixClient,
) {
    private var searchQuery: String = ""

    fun setSearchQuery(searchQuery: String) {
        this.searchQuery = searchQuery
    }

    val roomInfoList: List<SelectRoomInfo>
        get() = client.roomListService.roomSummaries()
            .filter { it.currentUserMembership == CurrentUserMembership.JOINED }
            .filter { searchQuery.isBlank() || it.name.contains(searchQuery.trim(), ignoreCase = true) }
            .distinctBy { it.id }
            .map { it.toSelectRoomInfo() }
}

sealed interface RoomSelectEvent {
    data class ToggleSelectedRoom(val roomId: RoomId) : RoomSelectEvent
    data object ToggleSearchActive : RoomSelectEvent
    data class UpdateQuery(val query: String) : RoomSelectEvent
}

data class RoomSelectState(
    val mode: RoomSelectMode,
    val maxNumberOfRooms: Int,
    val resultState: SearchBarResultState<List<SelectRoomInfo>>,
    val searchQuery: String,
    val isSearchActive: Boolean,
    val selectedRooms: List<SelectRoomInfo>,
) {
    val canSelectMoreRooms = selectedRooms.size < maxNumberOfRooms
}

class RoomSelectPresenter(
    private val mode: RoomSelectMode,
    private val maxNumberOfRooms: Int,
    client: MatrixClient,
) {
    private val dataSource = RoomSelectSearchDataSource(client)
    private var selectedRooms: List<SelectRoomInfo> = emptyList()
    private var query: String = ""
    private var isSearchActive: Boolean = false

    val state: RoomSelectState
        get() {
            val rooms = dataSource.roomInfoList
            val resultState = when {
                rooms.isNotEmpty() -> SearchBarResultState.Results(rooms)
                isSearchActive -> SearchBarResultState.NoResultsFound
                else -> SearchBarResultState.Initial
            }
            return RoomSelectState(
                mode = mode,
                maxNumberOfRooms = maxNumberOfRooms,
                resultState = resultState,
                searchQuery = query,
                isSearchActive = isSearchActive,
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
                    val room = dataSource.roomInfoList.firstOrNull { it.roomId == event.roomId } ?: return
                    selectedRooms + room
                }
            }
            RoomSelectEvent.ToggleSearchActive -> isSearchActive = !isSearchActive
            is RoomSelectEvent.UpdateQuery -> {
                query = event.query
                dataSource.setSearchQuery(event.query)
            }
        }
    }
}
