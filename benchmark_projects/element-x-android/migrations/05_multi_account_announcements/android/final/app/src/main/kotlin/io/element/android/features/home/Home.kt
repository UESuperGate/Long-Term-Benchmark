/*
 * Focused port of features/home/impl (HomePresenter, RoomListPresenter, RoomListBanner,
 * CurrentUserWithNeighborsBuilder, HomeTopBar) from Element X Android v26.10.1
 * (PR #7865, #7904, #7917, #7922).
 */
package io.element.android.features.home

import io.element.android.features.announcement.Announcement
import io.element.android.features.announcement.AnnouncementService
import io.element.android.libraries.matrix.api.FeatureFlagService
import io.element.android.libraries.matrix.api.FeatureFlags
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
    SwipeAvatar,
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
    val showSwipeAvatarBanner: Boolean,
)

sealed interface RoomListEvent {
    data object DismissBanner : RoomListEvent
    data object DismissFullScreenIntentBanner : RoomListEvent
    data object DismissBatteryOptimizationBanner : RoomListEvent
    data object DismissNewNotificationSoundBanner : RoomListEvent
    data object DismissSwipeAvatarBanner : RoomListEvent
}

class RoomListPresenter(
    private val client: MatrixClient,
    private val announcementService: AnnouncementService,
    private val sessionStore: SessionStore,
) {
    private var securityBannerDismissed = false

    var state: RoomListState = computeState()
        private set

    init {
        announcementService.addListener { refresh() }
        sessionStore.addSessionsListener { refresh() }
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
            RoomListEvent.DismissSwipeAvatarBanner ->
                announcementService.onAnnouncementDismissed(Announcement.SwipeAvatarToSwitchAccount)
        }
        refresh()
    }

    private fun computeState(): RoomListState {
        val securityBanner = computeSecurityBanner()
        val announcements = announcementService.announcementsToShow()
        val showNewSound = announcements.contains(Announcement.NewNotificationSound)
        val showSwipeAvatar = sessionStore.getAllSessions().size >= 2 &&
            announcements.contains(Announcement.SwipeAvatarToSwitchAccount)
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
                showSwipeAvatarBanner = false,
            )
        }
        val activeBanner = when (securityBanner) {
            SecurityBannerState.SetUpRecovery -> RoomListBanner.SetUpRecovery
            SecurityBannerState.RecoveryKeyConfirmation -> RoomListBanner.RecoveryKeyConfirmation
            SecurityBannerState.None -> when {
                client.showFullScreenIntentBanner -> RoomListBanner.FullScreenIntentPermission
                client.showBatteryOptimizationBanner -> RoomListBanner.BatteryOptimization
                showNewSound -> RoomListBanner.NewNotificationSound
                showSwipeAvatar -> RoomListBanner.SwipeAvatar
                else -> null
            }
        }
        return RoomListState(
            contentType = RoomListContentType.Rooms,
            securityBannerState = securityBanner,
            activeBanner = activeBanner,
            showNewNotificationSoundBanner = showNewSound,
            showSwipeAvatarBanner = showSwipeAvatar,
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
    data object DismissMultiAccountAnnouncement : HomeEvent
    data object DismissSwipeAvatarAnnouncement : HomeEvent
}

data class HomeState(
    val currentUserAndNeighbors: List<MatrixUser>,
    val totalUnreadCount: Int,
    val showMultiAccountAnnouncement: Boolean,
    val roomListState: RoomListState,
)

class HomePresenter(
    private val client: MatrixClient,
    private val sessionStore: SessionStore,
    private val announcementService: AnnouncementService,
    private val featureFlagService: FeatureFlagService,
    private val onNavigateToAddAccount: () -> Unit,
    private val onNavigateToSession: (SessionId) -> Unit,
) {
    private val currentUserWithNeighborsBuilder = CurrentUserWithNeighborsBuilder()
    val roomListPresenter = RoomListPresenter(client, announcementService, sessionStore)
    private var autoDismissing = false

    var state: HomeState = computeState()
        private set

    init {
        autoDismissMultiAccountIfNeeded()
        state = computeState()
        sessionStore.addSessionsListener {
            autoDismissMultiAccountIfNeeded()
            refresh()
        }
        client.addProfileListener { refresh() }
        client.addUnreadCountListener { refresh() }
        announcementService.addListener {
            autoDismissMultiAccountIfNeeded()
            refresh()
        }
    }

    fun refresh() {
        roomListPresenter.refresh()
        state = computeState()
    }

    fun handleEvent(event: HomeEvent) {
        when (event) {
            HomeEvent.DismissMultiAccountAnnouncement ->
                announcementService.onAnnouncementDismissed(Announcement.MultiAccount)
            HomeEvent.DismissSwipeAvatarAnnouncement ->
                announcementService.onAnnouncementDismissed(Announcement.SwipeAvatarToSwitchAccount)
        }
        refresh()
    }

    fun onClickAddAccountFromAnnouncement() {
        handleEvent(HomeEvent.DismissMultiAccountAnnouncement)
        onNavigateToAddAccount()
    }

    /**
     * v26.10.1 HomeTopBar NavigationIcon: filters settledPage != 1 so the current account page
     * never triggers a switch or dismisses the swipe avatar banner.
     */
    fun onAvatarPagerSettled(page: Int) {
        if (page == 1) return
        val neighbors = state.currentUserAndNeighbors
        if (page in neighbors.indices) {
            handleEvent(HomeEvent.DismissSwipeAvatarAnnouncement)
            onNavigateToSession(neighbors[page].userId)
        }
    }

    private fun autoDismissMultiAccountIfNeeded() {
        if (autoDismissing) return
        val sessions = sessionStore.getAllSessions()
        val announcements = announcementService.announcementsToShow()
        if (announcements.contains(Announcement.MultiAccount) && sessions.size > 1) {
            autoDismissing = true
            try {
                announcementService.onAnnouncementDismissed(Announcement.MultiAccount)
            } finally {
                autoDismissing = false
            }
        }
    }

    private fun computeState(): HomeState {
        val sessions = sessionStore.getAllSessions()
        val announcements = announcementService.announcementsToShow()
        val isMultiAccountEnabled = featureFlagService.isFeatureEnabled(FeatureFlags.MultiAccount)
        val showMultiAccountAnnouncement =
            isMultiAccountEnabled && sessions.size == 1 && announcements.contains(Announcement.MultiAccount)
        val neighbors = currentUserWithNeighborsBuilder.build(
            matrixUser = client.userProfile,
            sessions = sessions,
        )
        return HomeState(
            currentUserAndNeighbors = neighbors,
            totalUnreadCount = client.totalUnreadCount().getOrDefault(0L).toInt(),
            showMultiAccountAnnouncement = showMultiAccountAnnouncement,
            roomListState = roomListPresenter.state,
        )
    }
}
