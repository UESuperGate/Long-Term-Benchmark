/*
 * Focused port of features/home/impl (HomePresenter, RoomListPresenter, CurrentUserWithNeighborsBuilder, HomeTopBar)
 * from Element X Android v26.09.4.
 */
package io.element.android.features.home

import io.element.android.features.announcement.Announcement
import io.element.android.features.announcement.AnnouncementService
import io.element.android.features.logout.DirectLogoutEvent
import io.element.android.features.logout.DirectLogoutPresenter
import io.element.android.features.logout.DirectLogoutState
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MatrixUser
import io.element.android.libraries.matrix.api.RecoveryState
import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.SessionStore
import io.element.android.libraries.matrix.api.toMatrixUser

class CurrentUserWithNeighborsBuilder {
    fun build(
        matrixUser: MatrixUser,
        sessions: List<SessionData>,
    ): List<MatrixUser> {
        val sessionList = sessions.sortedBy { it.position }
            .map {
                if (it.userId == matrixUser.userId.value) {
                    matrixUser
                } else {
                    it.toMatrixUser()
                }
            }
        return when (sessionList.size) {
            0 -> listOf(matrixUser)
            1 -> sessionList
            else -> {
                val currentUserIndex = sessionList.indexOfFirst { it.userId == matrixUser.userId }
                when (currentUserIndex) {
                    -1 -> listOf(matrixUser)
                    0 -> listOf(sessionList.last()) + sessionList.take(2)
                    sessionList.lastIndex -> sessionList.takeLast(2) + sessionList.first()
                    else -> sessionList.slice(currentUserIndex - 1..currentUserIndex + 1)
                }
            }
        }
    }
}

enum class SecurityBannerState {
    None,
    SetUpRecovery,
    RecoveryKeyConfirmation,
}

enum class RoomListBanner {
    SetUpRecovery,
    RecoveryKeyConfirmation,
    FullScreenIntentPermission,
    BatteryOptimization,
    NewNotificationSound,
}

enum class RoomListContentType {
    Empty,
    Rooms,
}

data class RoomListState(
    val contentType: RoomListContentType,
    val securityBannerState: SecurityBannerState,
    val activeBanner: RoomListBanner?,
    val showNewNotificationSoundBanner: Boolean,
)

sealed interface RoomListEvent {
    data object DismissBanner : RoomListEvent
    data object DismissFullScreenIntentBanner : RoomListEvent
    data object DismissBatteryOptimizationBanner : RoomListEvent
    data object DismissNewNotificationSoundBanner : RoomListEvent
}

class RoomListPresenter(
    private val client: MatrixClient,
    private val announcementService: AnnouncementService,
) {
    private var securityBannerDismissed = false

    var state: RoomListState = computeState()
        private set

    init {
        announcementService.addListener { refresh() }
    }

    fun refresh() {
        state = computeState()
    }

    fun handleEvent(event: RoomListEvent) {
        when (event) {
            RoomListEvent.DismissBanner -> securityBannerDismissed = true
            RoomListEvent.DismissFullScreenIntentBanner -> client.dismissFullScreenIntentBanner()
            RoomListEvent.DismissBatteryOptimizationBanner -> client.dismissBatteryOptimizationBanner()
            RoomListEvent.DismissNewNotificationSoundBanner ->
                announcementService.onAnnouncementDismissed(Announcement.NewNotificationSound)
        }
        refresh()
    }

    private fun computeState(): RoomListState {
        val securityBanner = computeSecurityBanner()
        val showNewSound = announcementService.announcementsToShow().contains(Announcement.NewNotificationSound)
        val rooms = client.rooms()
        if (rooms.isEmpty()) {
            val emptyBanner = when (securityBanner) {
                SecurityBannerState.SetUpRecovery -> RoomListBanner.SetUpRecovery
                SecurityBannerState.RecoveryKeyConfirmation -> RoomListBanner.RecoveryKeyConfirmation
                SecurityBannerState.None -> null
            }
            return RoomListState(
                contentType = RoomListContentType.Empty,
                securityBannerState = securityBanner,
                activeBanner = emptyBanner,
                showNewNotificationSoundBanner = showNewSound,
            )
        }
        val activeBanner = when (securityBanner) {
            SecurityBannerState.SetUpRecovery -> RoomListBanner.SetUpRecovery
            SecurityBannerState.RecoveryKeyConfirmation -> RoomListBanner.RecoveryKeyConfirmation
            SecurityBannerState.None -> when {
                client.showFullScreenIntentBanner -> RoomListBanner.FullScreenIntentPermission
                client.showBatteryOptimizationBanner -> RoomListBanner.BatteryOptimization
                showNewSound -> RoomListBanner.NewNotificationSound
                else -> null
            }
        }
        return RoomListState(
            contentType = RoomListContentType.Rooms,
            securityBannerState = securityBanner,
            activeBanner = activeBanner,
            showNewNotificationSoundBanner = showNewSound,
        )
    }

    private fun computeSecurityBanner(): SecurityBannerState {
        if (securityBannerDismissed) return SecurityBannerState.None
        return when (client.recoveryState) {
            RecoveryState.DISABLED -> SecurityBannerState.SetUpRecovery
            RecoveryState.INCOMPLETE -> SecurityBannerState.RecoveryKeyConfirmation
            RecoveryState.UNKNOWN,
            RecoveryState.WAITING_FOR_SYNC,
            RecoveryState.ENABLED -> SecurityBannerState.None
        }
    }
}

sealed interface HomeEvent {
    data class SwitchToAccount(val sessionId: SessionId) : HomeEvent
}

data class HomeState(
    val currentUserAndNeighbors: List<MatrixUser>,
    val totalUnreadCount: Int,
    val roomListState: RoomListState,
    val directLogoutState: DirectLogoutState,
)

class HomePresenter(
    private val client: MatrixClient,
    private val sessionStore: SessionStore,
    private val announcementService: AnnouncementService,
) {
    private val currentUserWithNeighborsBuilder = CurrentUserWithNeighborsBuilder()
    val roomListPresenter = RoomListPresenter(client, announcementService)
    val directLogoutPresenter = DirectLogoutPresenter(client)

    var state: HomeState = computeState()
        private set

    init {
        sessionStore.addSessionsListener { refresh() }
        client.addProfileListener { refresh() }
        client.addUnreadCountListener { refresh() }
        announcementService.addListener { refresh() }
    }

    fun refresh() {
        roomListPresenter.refresh()
        directLogoutPresenter.refresh()
        state = computeState()
    }

    fun handleEvent(event: HomeEvent) {
        when (event) {
            is HomeEvent.SwitchToAccount -> {
                sessionStore.setLatestSession(event.sessionId.value)
            }
        }
    }

    /**
     * v26.09.4 HomeTopBar NavigationIcon: collects pager settledPage without filtering page != 1.
     */
    fun onAvatarPagerSettled(page: Int) {
        val neighbors = state.currentUserAndNeighbors
        if (page in neighbors.indices) {
            handleEvent(HomeEvent.SwitchToAccount(neighbors[page].userId))
        }
    }

    fun onDirectLogout() {
        directLogoutPresenter.handleEvent(DirectLogoutEvent.Logout(ignoreSdkError = false))
    }

    private fun computeState(): HomeState {
        val neighbors = currentUserWithNeighborsBuilder.build(
            matrixUser = client.userProfile,
            sessions = sessionStore.getAllSessions(),
        )
        return HomeState(
            currentUserAndNeighbors = neighbors,
            totalUnreadCount = client.totalUnreadCount().getOrDefault(0L).toInt(),
            roomListState = roomListPresenter.state,
            directLogoutState = directLogoutPresenter.state,
        )
    }
}
