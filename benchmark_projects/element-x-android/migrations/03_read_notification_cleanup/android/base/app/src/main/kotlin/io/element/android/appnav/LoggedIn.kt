/*
 * Focused port of appnav/LoggedInEventProcessor.kt, the lifecycle part of appnav/LoggedInFlowNode.kt,
 * features/home/impl/{HomePresenter,HomeState}.kt and libraries/designsystem SnackbarDispatcher
 * (Element X Android v26.09.4).
 */
package io.element.android.appnav

import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MembershipChange
import io.element.android.libraries.matrix.api.RoomMembershipObserver
import io.element.android.libraries.matrix.api.Subscription

/** A transient message shown at the bottom of the screen. [messageKey] is the CommonStrings key. */
data class SnackbarMessage(val messageKey: String)

interface SnackbarDispatcher {
    fun post(message: SnackbarMessage)
}

class LoggedInEventProcessor(
    private val snackbarDispatcher: SnackbarDispatcher,
    private val roomMembershipObserver: RoomMembershipObserver,
) {
    private var observingJob: Subscription? = null

    fun observeEvents() {
        // Each call collects the updates again, with its own distinctUntilChanged state.
        var lastUpdate: Any? = null
        observingJob = roomMembershipObserver.addListener { roomMemberShipUpdate ->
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
    }

    fun stopObserving() {
        observingJob?.cancel()
        observingJob = null
    }

    private fun displayMessage(messageKey: String) {
        snackbarDispatcher.post(SnackbarMessage(messageKey))
    }
}

data class HomeState(
    val hasNetworkConnection: Boolean,
)

class HomePresenter(
    @Suppress("unused") private val client: MatrixClient,
) {
    val state: HomeState
        get() = HomeState(hasNetworkConnection = true)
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
