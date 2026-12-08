/*
 * Focused port of libraries/roomselect/{api,impl} (Element X Android v26.10.1): RoomSelectMode,
 * RoomSelectSearchDataSource, RoomSelectNavigator, RoomSelectEvent, RoomSelectState, RoomSelectPresenter and the
 * entry point callback. The composition is replaced by explicit recomputation of the derived state.
 */
package io.element.android.libraries.roomselect

import io.element.android.libraries.matrix.api.CurrentUserMembership
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MatrixClientProvider
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomInfo
import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.SessionStore
import io.element.android.libraries.matrix.api.SessionVerifiedStatus

sealed interface RoomSelectMode {
    /** Forward content from a room to other rooms; [fromRoomId] is excluded from the selectable rooms. */
    data class Forward(val fromRoomId: RoomId) : RoomSelectMode

    /** Share content coming from outside the application. There is no source room in this mode. */
    data object Share : RoomSelectMode
}

const val DEFAULT_MAX_NUMBER_OF_ROOMS = 10

data class SelectRoomInfo(val roomId: RoomId, val name: String)

fun RoomInfo.toSelectRoomInfo() = SelectRoomInfo(roomId = id, name = name)

sealed interface SearchBarResultState<out T> {
    data object Initial : SearchBarResultState<Nothing>
    data object NoResultsFound : SearchBarResultState<Nothing>
    data class Results<T>(val results: T) : SearchBarResultState<T>
}

/** RoomSelectEntryPoint.Callback */
interface RoomSelectCallback {
    /** The rooms of the session [sessionId] have been selected. It can be another session than the initial one. */
    fun onRoomSelected(sessionId: SessionId, roomIds: List<RoomId>)
    fun onCancel()
}

interface RoomSelectNavigator {
    fun navigateToSessionVerification(sessionId: SessionId)
}

/** Rooms of one session that can be filtered by a search query, and which only includes rooms content can be sent to. */
class RoomSelectSearchDataSource(
    private val client: MatrixClient,
    mode: RoomSelectMode,
) {
    private var searchQuery = ""

    // The room the content is forwarded from cannot be a destination. There is no such room when sharing.
    private val excludedRoomId = (mode as? RoomSelectMode.Forward)?.fromRoomId

    fun setSearchQuery(searchQuery: String) {
        this.searchQuery = searchQuery
    }

    val rooms: List<SelectRoomInfo>
        get() = client.roomListService.roomSummaries()
            .filter { it.currentUserMembership == CurrentUserMembership.JOINED && !it.isSpace && it.id != excludedRoomId }
            .filter { searchQuery.isBlank() || it.name.contains(searchQuery.trim(), ignoreCase = true) }
            .distinctBy { it.id }
            .map { it.toSelectRoomInfo() }
}

sealed interface RoomSelectEvent {
    data class ToggleSelectedRoom(val roomId: RoomId) : RoomSelectEvent
    data class UpdateQuery(val query: String) : RoomSelectEvent
    data object ToggleAccountListExpanded : RoomSelectEvent
    data class SelectAccount(val sessionId: SessionId) : RoomSelectEvent
}

data class RoomSelectState(
    val mode: RoomSelectMode,
    val maxNumberOfRooms: Int,
    val resultState: SearchBarResultState<List<SelectRoomInfo>>,
    val searchQuery: String,
    val selectedRooms: List<SelectRoomInfo>,
    val selectedAccount: SessionId,
    /** True if the rooms of the selected account cannot be loaded. */
    val hasRoomListError: Boolean,
    val otherAccounts: List<SessionId>,
    val isAccountListExpanded: Boolean,
) {
    val canSelectMoreRooms = selectedRooms.size < maxNumberOfRooms

    /** The account switch is only displayed when sharing, and if there are several accounts. */
    val showAccountSwitch = mode == RoomSelectMode.Share && otherAccounts.isNotEmpty()
}

class RoomSelectPresenter(
    private val initialSessionId: SessionId,
    private val mode: RoomSelectMode,
    private val maxNumberOfRooms: Int,
    private val navigator: RoomSelectNavigator,
    private val matrixClientProvider: MatrixClientProvider,
    sessionStore: SessionStore,
) {
    private var sessions: List<SessionData> = emptyList()
    private var selectedSessionId = initialSessionId
    private var selectedRooms: List<SelectRoomInfo> = emptyList()
    private var query = ""
    private var isAccountListExpanded = false

    // key(selectedSessionId, isSelectedSessionInvalid): the data source of the selected session
    private var dataSourceKey: Pair<SessionId, Boolean>? = null
    private var dataSource: RoomSelectSearchDataSource? = null
    private var client: MatrixClient? = null
    private var hasClientError = false
    private var lastSessionToVerify: SessionId? = null

    init {
        sessionStore.addSessionsListener { stored ->
            sessions = stored
            refresh()
        }
    }

    /**
     * The selected session can have an invalid token, or be invalidated while this screen is displayed, for instance if it is
     * signed out from another device.
     */
    private val isSelectedSessionInvalid: Boolean
        get() = sessions.none { it.userId == selectedSessionId.value && it.isTokenValid }

    private fun refresh() {
        val invalid = isSelectedSessionInvalid
        if (invalid) {
            // The rooms of an invalid session cannot be used
            selectedRooms = emptyList()
        }
        val key = selectedSessionId to invalid
        if (key != dataSourceKey) {
            dataSourceKey = key
            dataSource = null
            client = null
            hasClientError = false
            if (!invalid) {
                // Do not try to get the client of an invalid session: it cannot be restored.
                val result = matrixClientProvider.getOrNull(selectedSessionId)?.let { Result.success(it) }
                    ?: matrixClientProvider.getOrRestore(selectedSessionId)
                client = result.getOrNull()
                hasClientError = result.isFailure
                client?.let { restored ->
                    dataSource = RoomSelectSearchDataSource(restored, mode).also { it.setSearchQuery(query) }
                    restored.sessionVerificationService.addListener { refreshVerification() }
                }
            }
        }
        refreshVerification()
    }

    /** Content cannot be shared with a session which is not verified. The initial session is verified, since the FTUE is complete. */
    private fun refreshVerification() {
        val currentClient = client
        val isSessionNotVerified = mode == RoomSelectMode.Share && selectedSessionId != initialSessionId && currentClient != null &&
            currentClient.sessionVerificationService.sessionVerifiedStatus == SessionVerifiedStatus.NotVerified
        val sessionToVerify = selectedSessionId.takeIf { isSessionNotVerified }
        if (sessionToVerify != lastSessionToVerify) {
            lastSessionToVerify = sessionToVerify
            sessionToVerify?.let(navigator::navigateToSessionVerification)
        }
    }

    val state: RoomSelectState
        get() {
            val rooms = dataSource?.rooms.orEmpty()
            val resultState = when {
                rooms.isNotEmpty() -> SearchBarResultState.Results(rooms)
                query.isNotBlank() -> SearchBarResultState.NoResultsFound
                else -> SearchBarResultState.Initial
            }
            return RoomSelectState(
                mode = mode,
                maxNumberOfRooms = maxNumberOfRooms,
                resultState = resultState,
                searchQuery = query,
                selectedRooms = selectedRooms,
                selectedAccount = selectedSessionId,
                hasRoomListError = hasClientError || isSelectedSessionInvalid,
                otherAccounts = sessions.map { SessionId(it.userId) }.filter { it != selectedSessionId },
                isAccountListExpanded = isAccountListExpanded,
            )
        }

    fun handleEvent(event: RoomSelectEvent) {
        when (event) {
            is RoomSelectEvent.ToggleSelectedRoom -> {
                val index = selectedRooms.indexOfFirst { it.roomId == event.roomId }
                selectedRooms = if (index >= 0) {
                    selectedRooms.filterIndexed { i, _ -> i != index }
                } else {
                    val room = dataSource?.rooms?.firstOrNull { it.roomId == event.roomId } ?: return
                    selectedRooms + room
                }
            }
            is RoomSelectEvent.UpdateQuery -> {
                query = event.query
                dataSource?.setSearchQuery(event.query)
            }
            RoomSelectEvent.ToggleAccountListExpanded -> isAccountListExpanded = !isAccountListExpanded
            is RoomSelectEvent.SelectAccount -> {
                selectedSessionId = event.sessionId
                // The selected rooms are specific to the session. The search query is kept, and applied to the rooms of the new session.
                selectedRooms = emptyList()
                isAccountListExpanded = false
                refresh()
            }
        }
    }
}
