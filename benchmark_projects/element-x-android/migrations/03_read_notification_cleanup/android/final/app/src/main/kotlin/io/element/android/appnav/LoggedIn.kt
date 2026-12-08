/*
 * Focused port of appnav/LoggedInEventProcessor.kt, the lifecycle part of appnav/LoggedInFlowNode.kt,
 * features/home/impl/{HomePresenter,HomeState}.kt and libraries/designsystem SnackbarDispatcher
 * (Element X Android v26.10.0).
 */
package io.element.android.appnav

import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MembershipChange
import io.element.android.libraries.matrix.api.RoomMembershipObserver
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.Subscription
import io.element.android.libraries.matrix.api.SyncService
import io.element.android.libraries.push.NotificationCleaner

/** A transient message shown at the bottom of the screen. [messageKey] is the CommonStrings key. */
data class SnackbarMessage(val messageKey: String)

interface SnackbarDispatcher {
    fun post(message: SnackbarMessage)
}

class LoggedInEventProcessor(
    private val snackbarDispatcher: SnackbarDispatcher,
    private val roomMembershipObserver: RoomMembershipObserver,
    private val sessionId: SessionId,
    private val syncService: SyncService,
    private val notificationCleaner: NotificationCleaner,
) {
    /** The subscriptions of the current observation, the equivalent of the child coroutine scope. */
    private var currentChildScope: MutableList<Subscription>? = null

    fun observeEvents() {
        if (currentChildScope != null) return
        val childScope = mutableListOf<Subscription>().also { currentChildScope = it }

        var lastUpdate: Any? = null
        childScope += roomMembershipObserver.addListener { roomMemberShipUpdate ->
            // .filter { !it.isUserInRoom }.distinctUntilChanged()
            if (roomMemberShipUpdate.isUserInRoom || roomMemberShipUpdate == lastUpdate) return@addListener
            lastUpdate = roomMemberShipUpdate
            when (roomMemberShipUpdate.change) {
                MembershipChange.LEFT -> displayMessage(
                    if (roomMemberShipUpdate.isSpace) "common_current_user_left_space" else "common_current_user_left_room"
                )
                MembershipChange.INVITATION_REJECTED -> displayMessage("common_current_user_rejected_invite")
                MembershipChange.KNOCK_RETRACTED -> displayMessage("common_current_user_canceled_knock")
                else -> Unit
            }
        }

        // Use the sync service heartbeat as a 'heartbeat' update to check existing notifications
        childScope += syncService.addHeartBeatListener {
            notificationCleaner.clearReadRoomsNotifications(sessionId)
        }
    }

    fun stopObserving() {
        currentChildScope?.forEach { it.cancel() }
        currentChildScope = null
    }

    private fun displayMessage(messageKey: String) {
        snackbarDispatcher.post(SnackbarMessage(messageKey))
    }
}

data class HomeState(
    val hasNetworkConnection: Boolean,
    val totalUnreadCount: Int,
)

/** The counter displayed on the Chats item of the home navigation bar, if any. */
val HomeState.chatsCounter: Int? get() = totalUnreadCount.takeIf { it > 0 }

class HomePresenter(
    private val client: MatrixClient,
) {
    private var totalUnreadCount = client.totalUnreadCount().getOrDefault(0).toInt()

    init {
        client.syncService.addHeartBeatListener {
            // Read the unread count again once the SDK processed the sync response.
            totalUnreadCount = client.totalUnreadCount().getOrDefault(0).toInt()
        }
    }

    val state: HomeState
        get() = HomeState(hasNetworkConnection = true, totalUnreadCount = totalUnreadCount)
}

/** The logged in flow of a session: its lifecycle drives the event processor. */
class LoggedInFlow(
    val client: MatrixClient,
    private val loggedInEventProcessor: LoggedInEventProcessor,
) {
    val homePresenter = HomePresenter(client)

    fun onCreate() {
        loggedInEventProcessor.observeEvents()
    }

    fun onDestroy() {
        loggedInEventProcessor.stopObserving()
    }
}
