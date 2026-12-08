/*
 * Focused port of appnav/{RootFlowNode,LoggedInFlowNode}.kt (Element X Android v26.09.4): the root back stack
 * driven by the stored sessions, and the logged in flow which hosts the incoming share screen.
 */
package io.element.android.appnav

import io.element.android.features.share.AsyncAction
import io.element.android.features.share.ShareCallback
import io.element.android.features.share.ShareIntentData
import io.element.android.features.share.SharePresenter
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.SessionStore
import io.element.android.libraries.matrix.impl.MatrixSessionCache
import io.element.android.libraries.roomselect.DEFAULT_MAX_NUMBER_OF_ROOMS
import io.element.android.libraries.roomselect.RoomSelectCallback
import io.element.android.libraries.roomselect.RoomSelectMode
import io.element.android.libraries.roomselect.RoomSelectPresenter

/** The incoming share screen: the share presenter with a room selector on top of it. */
class ShareScreen(
    val sessionId: SessionId,
    val sharePresenter: SharePresenter,
    val roomSelectPresenter: RoomSelectPresenter,
    val roomSelectCallback: RoomSelectCallback,
)

class LoggedInFlow(
    val sessionId: SessionId,
    private val client: MatrixClient,
) {
    sealed interface NavTarget {
        data object Home : NavTarget
        data class Room(val roomId: RoomId) : NavTarget
        data class IncomingShare(val shareIntentData: ShareIntentData) : NavTarget
    }

    val backstack = ArrayDeque<NavTarget>().apply { addLast(NavTarget.Home) }

    var shareScreen: ShareScreen? = null
        private set

    fun attachRoom(roomId: RoomId) {
        backstack.addLast(NavTarget.Room(roomId))
    }

    fun onIncomingShare(shareIntentData: ShareIntentData) {
        backstack.addLast(NavTarget.IncomingShare(shareIntentData))
        val sharePresenter = SharePresenter(shareIntentData, client)
        val callback = object : ShareCallback {
            override fun onDone(roomIds: List<RoomId>) {
                // Remove the incoming share screen
                popShare()
                // Navigate to the room if the text was shared to a single one
                roomIds.singleOrNull()?.let { roomId -> attachRoom(roomId) }
            }
        }
        shareScreen = ShareScreen(
            sessionId = sessionId,
            sharePresenter = sharePresenter,
            roomSelectPresenter = RoomSelectPresenter(RoomSelectMode.Share, DEFAULT_MAX_NUMBER_OF_ROOMS, client),
            roomSelectCallback = object : RoomSelectCallback {
                override fun onRoomSelected(roomIds: List<RoomId>) {
                    sharePresenter.onRoomSelected(roomIds)
                    // ShareView calls onShareSuccess once the action succeeds.
                    (sharePresenter.state.shareAction as? AsyncAction.Success)?.let { callback.onDone(it.data) }
                }

                override fun onCancel() = popShare()
            },
        )
    }

    private fun popShare() {
        if (backstack.last() is NavTarget.IncomingShare) backstack.removeLast()
        shareScreen = null
    }
}

class RootFlow(
    private val sessionStore: SessionStore,
    private val matrixSessionCache: MatrixSessionCache,
) {
    sealed interface NavTarget {
        data object SplashScreen : NavTarget
        data object NotLoggedInFlow : NavTarget
        data class LoggedInFlow(val sessionId: SessionId) : NavTarget
        data class SignedOutFlow(val sessionId: SessionId) : NavTarget
    }

    val backstack = ArrayDeque<NavTarget>().apply { addLast(NavTarget.SplashScreen) }

    var loggedInFlow: LoggedInFlow? = null
        private set

    init {
        sessionStore.addSessionsListener(::onSessionsChanged)
    }

    fun onAppStarted() {
        val latestSession = sessionStore.getLatestSession()
        when {
            latestSession == null -> safeRoot(NavTarget.NotLoggedInFlow)
            latestSession.isTokenValid -> switchToLoggedInFlow(SessionId(latestSession.userId))
            else -> switchToSignedOutFlow(SessionId(latestSession.userId))
        }
    }

    fun onIncomingShare(shareIntentData: ShareIntentData) {
        loggedInFlow?.onIncomingShare(shareIntentData)
    }

    private fun switchToLoggedInFlow(sessionId: SessionId) {
        val client = matrixSessionCache.getOrRestore(sessionId).getOrNull() ?: return switchToSignedOutFlow(sessionId)
        safeRoot(NavTarget.LoggedInFlow(sessionId))
        loggedInFlow = LoggedInFlow(sessionId, client)
    }

    private fun switchToSignedOutFlow(sessionId: SessionId) {
        safeRoot(NavTarget.SignedOutFlow(sessionId))
        loggedInFlow = null
    }

    private fun safeRoot(navTarget: NavTarget) {
        backstack.clear()
        backstack.addLast(navTarget)
    }

    private fun onSessionsChanged(sessions: List<SessionData>) {
        // When the token of the displayed session becomes invalid, show the signed out screen
        val current = (backstack.firstOrNull() as? NavTarget.LoggedInFlow)?.sessionId ?: return
        val currentData = sessions.firstOrNull { it.userId == current.value }
        if (currentData != null && !currentData.isTokenValid) {
            switchToSignedOutFlow(current)
        }
    }
}
