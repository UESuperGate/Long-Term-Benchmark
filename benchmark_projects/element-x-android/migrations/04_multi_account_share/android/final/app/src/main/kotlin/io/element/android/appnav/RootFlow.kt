/*
 * Focused port of appnav/{RootFlowNode,LoggedInFlowNode}.kt and appnav/verification/OtherSessionVerificationNode.kt
 * (Element X Android v26.10.1): the root back stack driven by the stored sessions, which hosts the incoming share
 * screen and the verification of other accounts, and the logged in flow of the current session.
 */
package io.element.android.appnav

import io.element.android.features.share.AsyncAction
import io.element.android.features.share.ShareCallback
import io.element.android.features.share.ShareDataSender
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
import io.element.android.libraries.roomselect.RoomSelectNavigator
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
    @Suppress("unused") private val client: MatrixClient,
) {
    sealed interface NavTarget {
        data object Home : NavTarget
        data class Room(val roomId: RoomId) : NavTarget
    }

    val backstack = ArrayDeque<NavTarget>().apply { addLast(NavTarget.Home) }

    fun attachRoom(roomId: RoomId) {
        backstack.addLast(NavTarget.Room(roomId))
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
        data class IncomingShare(val sessionId: SessionId, val shareIntentData: ShareIntentData) : NavTarget
        data class OtherAccountSessionVerification(val sessionId: SessionId) : NavTarget
    }

    val backstack = ArrayDeque<NavTarget>().apply { addLast(NavTarget.SplashScreen) }

    var loggedInFlow: LoggedInFlow? = null
        private set

    var shareScreen: ShareScreen? = null
        private set

    private var previousSessionIds: Set<SessionId>? = null

    init {
        sessionStore.addSessionsListener(::onSessionsChanged)
    }

    fun onAppStarted() {
        val latestSession = sessionStore.getLatestSession()
        when {
            latestSession == null -> setRoot(NavTarget.NotLoggedInFlow)
            latestSession.isTokenValid -> switchToLoggedInFlow(SessionId(latestSession.userId))
            else -> switchToSignedOutFlow(SessionId(latestSession.userId))
        }
        restoreAllSessions()
    }

    /** Restore all the sessions with a valid token, so that they sync and can receive incoming verification requests. */
    private fun restoreAllSessions() {
        sessionStore.getAllSessions()
            .filter { it.isTokenValid }
            .forEach { sessionData -> matrixSessionCache.getOrRestore(SessionId(sessionData.userId)) }
    }

    private val currentSessionId: SessionId?
        get() = (backstack.firstOrNull() as? NavTarget.LoggedInFlow)?.sessionId

    fun onIncomingShare(shareIntentData: ShareIntentData) {
        val sessionId = currentSessionId ?: return
        backstack.addLast(NavTarget.IncomingShare(sessionId, shareIntentData))
        val sharePresenter = SharePresenter(shareIntentData, matrixSessionCache, ShareDataSender())
        val callback = object : ShareCallback {
            override fun onDone(sessionId: SessionId, roomIds: List<RoomId>) {
                // Remove the incoming share screen
                popShare()
                // Switch to the session which has been used to share the data, if necessary,
                // and navigate to the room if the data was shared to a single one.
                val loggedIn = attachSession(sessionId) ?: return
                roomIds.singleOrNull()?.let { roomId -> loggedIn.attachRoom(roomId) }
            }

            override fun onCancel() = popShare()

            override fun onSessionVerificationRequired(sessionId: SessionId) {
                val navTarget = NavTarget.OtherAccountSessionVerification(sessionId)
                if (backstack.lastOrNull() != navTarget) {
                    pushVerification(navTarget)
                }
            }
        }
        val roomSelectPresenter = RoomSelectPresenter(
            initialSessionId = sessionId,
            mode = RoomSelectMode.Share,
            maxNumberOfRooms = DEFAULT_MAX_NUMBER_OF_ROOMS,
            navigator = object : RoomSelectNavigator {
                override fun navigateToSessionVerification(sessionId: SessionId) = callback.onSessionVerificationRequired(sessionId)
            },
            matrixClientProvider = matrixSessionCache,
            sessionStore = sessionStore,
        )
        shareScreen = ShareScreen(
            sessionId = sessionId,
            sharePresenter = sharePresenter,
            roomSelectPresenter = roomSelectPresenter,
            roomSelectCallback = object : RoomSelectCallback {
                override fun onRoomSelected(sessionId: SessionId, roomIds: List<RoomId>) {
                    sharePresenter.onRoomSelected(sessionId, roomIds)
                    // ShareView calls onShareSuccess once the action succeeds.
                    (sharePresenter.state.shareAction as? AsyncAction.Success)?.let { callback.onDone(it.data.sessionId, it.data.roomIds) }
                }

                override fun onCancel() = callback.onCancel()
            },
        )
    }

    /** OtherSessionVerificationNode: it cannot be displayed for a session without a client. */
    private fun pushVerification(navTarget: NavTarget.OtherAccountSessionVerification) {
        if (matrixSessionCache.getOrNull(navTarget.sessionId) == null) return
        backstack.addLast(navTarget)
    }

    /** OtherSessionVerificationNode.Callback.onDone */
    fun onSessionVerificationDone(sessionId: SessionId) {
        if (backstack.lastOrNull() == NavTarget.OtherAccountSessionVerification(sessionId)) {
            backstack.removeLast()
        }
    }

    /** Displays the logged in flow of [sessionId], switching to it if another session is displayed. */
    private fun attachSession(sessionId: SessionId): LoggedInFlow? {
        if (currentSessionId != sessionId) {
            sessionStore.setLatestSession(sessionId.value)
            switchToLoggedInFlow(sessionId)
        }
        return loggedInFlow?.takeIf { it.sessionId == sessionId }
    }

    private fun switchToLoggedInFlow(sessionId: SessionId) {
        val client = matrixSessionCache.getOrRestore(sessionId).getOrNull() ?: return switchToSignedOutFlow(sessionId)
        setRoot(NavTarget.LoggedInFlow(sessionId))
        loggedInFlow = LoggedInFlow(sessionId, client)
    }

    private fun switchToSignedOutFlow(sessionId: SessionId) {
        setRoot(NavTarget.SignedOutFlow(sessionId))
        loggedInFlow = null
    }

    /**
     * Set the root of the backstack. If an incoming share is displayed, keep it on top of the new root, so that the user can
     * finish sharing, for instance with another account if the current one has been signed out.
     */
    private fun setRoot(navTarget: NavTarget) {
        val hasIncomingShare = backstack.any { it is NavTarget.IncomingShare }
        if (hasIncomingShare) {
            backstack.removeFirst()
            backstack.addFirst(navTarget)
        } else {
            backstack.clear()
            backstack.addLast(navTarget)
        }
    }

    private fun popShare() {
        backstack.removeAll { it is NavTarget.IncomingShare }
        shareScreen = null
    }

    private fun onSessionsChanged(sessions: List<SessionData>) {
        // Remove from the cache the sessions which have been removed from the session store, for instance after a logout
        val current = sessions.map { SessionId(it.userId) }.toSet()
        (previousSessionIds.orEmpty() - current).forEach { sessionId ->
            // The verification of a removed session cannot continue, for instance if the user has signed out from it
            val index = backstack.indexOfLast { it == NavTarget.OtherAccountSessionVerification(sessionId) }
            if (index >= 0) backstack.removeAt(index)
            matrixSessionCache.remove(sessionId)
        }
        previousSessionIds = current
        // When the token of the displayed session becomes invalid, show the signed out screen
        val displayed = currentSessionId ?: return
        val displayedData = sessions.firstOrNull { it.userId == displayed.value }
        if (displayedData != null && !displayedData.isTokenValid) {
            switchToSignedOutFlow(displayed)
        }
    }
}
