/*
 * Focused port of appnav/{RootFlowNode,LoggedInFlowNode}.kt (Element X Android v26.11.0, PR #7967).
 */
package io.element.android.appnav

import io.element.android.appnav.intent.DefaultPermalinkSessionResolver
import io.element.android.appnav.intent.IntentResolver
import io.element.android.appnav.intent.PermalinkSessionResolver
import io.element.android.appnav.intent.ResolvedIntent
import io.element.android.features.login.NotLoggedInFlow
import io.element.android.libraries.accountselect.AccountSelectPresenter
import io.element.android.libraries.matrix.api.EventId
import io.element.android.libraries.matrix.api.LoggedInState
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.PermalinkData
import io.element.android.libraries.matrix.api.RoomIdOrAlias
import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.SessionStore
import io.element.android.libraries.matrix.api.ThreadId
import io.element.android.libraries.matrix.api.UserId
import io.element.android.libraries.matrix.api.asEventId
import io.element.android.libraries.matrix.impl.MatrixSessionCache

class LoggedInFlow(
    val sessionId: SessionId,
    val client: MatrixClient,
) {
    sealed interface NavTarget {
        data object Home : NavTarget
        data class Room(
            val roomIdOrAlias: RoomIdOrAlias,
            val viaParameters: List<String>,
            val eventId: EventId?,
        ) : NavTarget
        data class Thread(
            val roomIdOrAlias: RoomIdOrAlias,
            val threadId: ThreadId,
            val focusedEventId: EventId?,
        ) : NavTarget
        data class UserProfile(val userId: UserId) : NavTarget
    }

    val backstack = ArrayDeque<NavTarget>().apply { addLast(NavTarget.Home) }

    fun attachPermalinkData(permalinkData: PermalinkData) {
        when (permalinkData) {
            is PermalinkData.FallbackLink -> Unit
            is PermalinkData.RoomEmailInviteLink -> Unit
            is PermalinkData.RoomLink -> {
                val focusedEventId = permalinkData.threadId?.asEventId() ?: permalinkData.eventId
                while (backstack.size > 1) {
                    backstack.removeLast()
                }
                backstack.addLast(
                    NavTarget.Room(
                        roomIdOrAlias = permalinkData.roomIdOrAlias,
                        viaParameters = permalinkData.viaParameters,
                        eventId = focusedEventId,
                    )
                )
                if (permalinkData.threadId != null) {
                    backstack.addLast(
                        NavTarget.Thread(
                            roomIdOrAlias = permalinkData.roomIdOrAlias,
                            threadId = permalinkData.threadId,
                            focusedEventId = permalinkData.eventId,
                        )
                    )
                }
            }
            is PermalinkData.UserLink -> {
                while (backstack.size > 1) {
                    backstack.removeLast()
                }
                backstack.addLast(NavTarget.UserProfile(permalinkData.userId))
            }
        }
    }
}

class RootFlow(
    private val sessionStore: SessionStore,
    private val matrixSessionCache: MatrixSessionCache,
    private val intentResolver: IntentResolver,
    private val permalinkSessionResolver: PermalinkSessionResolver = DefaultPermalinkSessionResolver(matrixSessionCache),
) {
    sealed interface NavTarget {
        data object SplashScreen : NavTarget
        data object NotLoggedInFlow : NavTarget
        data class LoggedInFlow(val sessionId: SessionId) : NavTarget
        data class SignedOutFlow(val sessionId: SessionId) : NavTarget
        data class AccountSelect(val currentSessionId: SessionId, val permalinkData: PermalinkData) : NavTarget
    }

    val backstack = ArrayDeque<NavTarget>().apply { addLast(NavTarget.SplashScreen) }

    var loggedInFlow: LoggedInFlow? = null
        private set

    var notLoggedInFlow: NotLoggedInFlow? = null
        private set

    var accountSelectPresenter: AccountSelectPresenter? = null
        private set

    private var started = false
    private var previousSessionIds: Set<SessionId>? = null

    init {
        sessionStore.addSessionsListener(::onSessionsChanged)
        sessionStore.addLoggedInStateListener(::onLoggedInStateChanged)
    }

    fun onAppStarted() {
        started = true
        val latest = sessionStore.getLatestSession()
        when {
            latest == null -> switchToNotLoggedInFlow()
            latest.isTokenValid -> switchToLoggedInFlow(SessionId(latest.userId))
            else -> switchToSignedOutFlow(SessionId(latest.userId))
        }
        restoreAllSessions()
    }

    private fun restoreAllSessions() {
        sessionStore.getAllSessions()
            .filter { it.isTokenValid }
            .forEach { sessionData ->
                matrixSessionCache.getOrRestore(SessionId(sessionData.userId))
            }
    }

    fun handleIntent(actionViewData: String?) {
        val resolved = intentResolver.resolve(actionViewData) ?: return
        when (resolved) {
            is ResolvedIntent.Permalink -> navigateTo(resolved.permalinkData)
        }
    }

    private fun navigateTo(permalinkData: PermalinkData) {
        val sessionIds = sessionStore.getAllSessions().map { SessionId(it.userId) }
        val latestSessionId = sessionIds.firstOrNull()
        if (latestSessionId == null) {
            switchToNotLoggedInFlow()
            return
        }
        when (permalinkData) {
            is PermalinkData.FallbackLink,
            is PermalinkData.RoomEmailInviteLink -> {
                if (loggedInFlow == null) {
                    attachSession(latestSessionId)
                }
            }
            is PermalinkData.RoomLink -> openPermalink(permalinkData, sessionIds) {
                permalinkSessionResolver.resolveForRoom(permalinkData.roomIdOrAlias, sessionIds)
            }
            is PermalinkData.UserLink -> openPermalink(permalinkData, sessionIds) {
                permalinkSessionResolver.resolveForUser(permalinkData.userId, sessionIds)
            }
        }
    }

    private fun openPermalink(
        permalinkData: PermalinkData,
        sessionIds: List<SessionId>,
        resolveSessionId: () -> SessionId?,
    ) {
        val latestSessionId = sessionIds.first()
        val sessionId = if (sessionIds.size == 1) {
            latestSessionId
        } else {
            resolveSessionId()
        }
        if (sessionId != null) {
            popAccountSelectIfPresent()
            attachSession(sessionId)?.attachPermalinkData(permalinkData)
        } else {
            if (loggedInFlow == null || loggedInFlow?.sessionId != latestSessionId) {
                attachSession(latestSessionId)
            }
            popAccountSelectIfPresent()
            val navTarget = NavTarget.AccountSelect(
                currentSessionId = latestSessionId,
                permalinkData = permalinkData,
            )
            accountSelectPresenter = AccountSelectPresenter(
                permalinkData = permalinkData,
                sessionStore = sessionStore,
                matrixClientProvider = matrixSessionCache,
            )
            backstack.addLast(navTarget)
        }
    }

    fun onAccountSelectConfirm() {
        val navTarget = backstack.lastOrNull() as? NavTarget.AccountSelect ?: return
        val selected = accountSelectPresenter?.state?.currentAccount?.userId ?: return
        if (matrixSessionCache.getOrRestore(selected).isFailure) {
            accountSelectPresenter?.setSwitchError("SessionRestoreFailed")
            return
        }
        accountSelectPresenter?.setSwitchError(null)
        if (selected == navTarget.currentSessionId) {
            popAccountSelectIfPresent()
        }
        attachSession(selected)?.attachPermalinkData(navTarget.permalinkData)
    }

    fun onAccountSelectDismiss() {
        popAccountSelectIfPresent()
    }

    fun navigateToAddAccount() {
        if (backstack.lastOrNull() == NavTarget.NotLoggedInFlow) return
        val flow = NotLoggedInFlow(
            sessionStore = sessionStore,
            onDone = ::popNotLoggedInFlow,
        )
        notLoggedInFlow = flow
        backstack.addLast(NavTarget.NotLoggedInFlow)
    }

    private fun popAccountSelectIfPresent() {
        if (backstack.lastOrNull() is NavTarget.AccountSelect) {
            backstack.removeLast()
        }
        accountSelectPresenter = null
    }

    private fun popNotLoggedInFlow() {
        if (backstack.lastOrNull() == NavTarget.NotLoggedInFlow) {
            backstack.removeLast()
        }
        notLoggedInFlow = null
    }

    private fun attachSession(sessionId: SessionId): LoggedInFlow? {
        sessionStore.setLatestSession(sessionId.value)
        if (loggedInFlow?.sessionId == sessionId) {
            return loggedInFlow
        }
        val currentRoot = (backstack.firstOrNull() as? NavTarget.LoggedInFlow)?.sessionId
        if (currentRoot != sessionId) {
            switchToLoggedInFlow(sessionId)
        }
        return loggedInFlow
    }

    private fun onLoggedInStateChanged(loggedInState: LoggedInState) {
        if (!started) return
        when (loggedInState) {
            LoggedInState.NotLoggedIn -> switchToNotLoggedInFlow()
            is LoggedInState.LoggedIn -> {
                val sid = SessionId(loggedInState.sessionId)
                if (!loggedInState.isTokenValid) {
                    switchToSignedOutFlow(sid)
                } else {
                    val current = (backstack.firstOrNull() as? NavTarget.LoggedInFlow)?.sessionId
                    if (current != sid) {
                        switchToLoggedInFlow(sid)
                    }
                }
            }
        }
    }

    private fun switchToNotLoggedInFlow() {
        matrixSessionCache.removeAll()
        loggedInFlow = null
        accountSelectPresenter = null
        val flow = NotLoggedInFlow(
            sessionStore = sessionStore,
            onDone = ::popNotLoggedInFlow,
        )
        notLoggedInFlow = flow
        backstack.clear()
        backstack.addLast(NavTarget.NotLoggedInFlow)
    }

    private fun switchToLoggedInFlow(sessionId: SessionId) {
        val client = matrixSessionCache.getOrRestore(sessionId).getOrNull() ?: return switchToSignedOutFlow(sessionId)
        backstack.clear()
        backstack.addLast(NavTarget.LoggedInFlow(sessionId))
        notLoggedInFlow = null
        accountSelectPresenter = null
        loggedInFlow = LoggedInFlow(
            sessionId = sessionId,
            client = client,
        )
        restoreAllSessions()
    }

    private fun switchToSignedOutFlow(sessionId: SessionId) {
        backstack.clear()
        backstack.addLast(NavTarget.SignedOutFlow(sessionId))
        loggedInFlow = null
        accountSelectPresenter = null
    }

    private fun onSessionsChanged(sessions: List<SessionData>) {
        val current = sessions.map { SessionId(it.userId) }.toSet()
        val removed = previousSessionIds.orEmpty() - current
        removed.forEach { sessionId ->
            matrixSessionCache.remove(sessionId)
        }
        previousSessionIds = current
    }
}
