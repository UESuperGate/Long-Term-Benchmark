/*
 * Focused port of appnav/{RootFlowNode,LoggedInFlowNode}.kt (Element X Android v26.10.1,
 * PR #7865, #7904, #7917, #7788, #7899).
 */
package io.element.android.appnav

import io.element.android.features.announcement.AnnouncementService
import io.element.android.features.ftue.ChooseSelfVerificationModePresenter
import io.element.android.features.home.HomePresenter
import io.element.android.features.login.NotLoggedInFlow
import io.element.android.features.logout.LogoutPresenter
import io.element.android.features.preferences.PreferencesRootPresenter
import io.element.android.libraries.matrix.api.AppPreferencesStore
import io.element.android.libraries.matrix.api.FeatureFlagService
import io.element.android.libraries.matrix.api.LoggedInState
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MatrixClientProvider
import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.SessionStore
import io.element.android.libraries.matrix.impl.MatrixSessionCache

class LoggedInFlow(
    val sessionId: SessionId,
    val client: MatrixClient,
    sessionStore: SessionStore,
    private val matrixClientProvider: MatrixClientProvider,
    announcementService: AnnouncementService,
    private val featureFlagService: FeatureFlagService,
    private val appPreferencesStore: AppPreferencesStore,
    private val onNavigateToAddAccount: () -> Unit,
    private val onNavigateToSession: (SessionId) -> Unit,
) {
    sealed interface NavTarget {
        data object Home : NavTarget
        data object Settings : NavTarget
        data object Logout : NavTarget
        data object IdentityConfirmation : NavTarget
    }

    val backstack = ArrayDeque<NavTarget>().apply { addLast(NavTarget.Home) }

    val homePresenter = HomePresenter(
        client = client,
        sessionStore = sessionStore,
        announcementService = announcementService,
        featureFlagService = featureFlagService,
        onNavigateToAddAccount = onNavigateToAddAccount,
        onNavigateToSession = onNavigateToSession,
    )

    var preferencesPresenter: PreferencesRootPresenter? = null
        private set

    var logoutPresenter: LogoutPresenter? = null
        private set

    var identityConfirmationPresenter: ChooseSelfVerificationModePresenter? = null
        private set

    fun openSettings(sessionStore: SessionStore) {
        if (backstack.lastOrNull() == NavTarget.Settings) return
        preferencesPresenter = PreferencesRootPresenter(
            matrixClient = client,
            featureFlagService = featureFlagService,
            sessionStore = sessionStore,
            matrixClientProvider = matrixClientProvider,
            appPreferencesStore = appPreferencesStore,
            onSwitchToSession = onNavigateToSession,
        )
        backstack.addLast(NavTarget.Settings)
    }

    fun startSignOutFlow() {
        val prefs = preferencesPresenter
        if (prefs != null && backstack.lastOrNull() == NavTarget.Settings) {
            prefs.onSignOutClick {
                openLogoutScreen()
            }
        } else {
            openLogoutScreen()
        }
    }

    private fun openLogoutScreen() {
        if (backstack.lastOrNull() == NavTarget.Logout) return
        logoutPresenter = LogoutPresenter(client)
        backstack.addLast(NavTarget.Logout)
    }

    fun cancelLogout() {
        if (backstack.lastOrNull() == NavTarget.Logout) {
            backstack.removeLast()
            logoutPresenter = null
        }
    }

    fun openIdentityConfirmation() {
        if (backstack.lastOrNull() == NavTarget.IdentityConfirmation) return
        identityConfirmationPresenter = ChooseSelfVerificationModePresenter(client)
        backstack.addLast(NavTarget.IdentityConfirmation)
    }
}

class RootFlow(
    private val sessionStore: SessionStore,
    private val matrixSessionCache: MatrixSessionCache,
    private val announcementService: AnnouncementService,
    private val featureFlagService: FeatureFlagService,
    private val appPreferencesStore: AppPreferencesStore,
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

    var notLoggedInFlow: NotLoggedInFlow? = null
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

    fun navigateToAddAccount() {
        if (backstack.lastOrNull() == NavTarget.NotLoggedInFlow) return
        val flow = NotLoggedInFlow(
            sessionStore = sessionStore,
            featureFlagService = featureFlagService,
            announcementService = announcementService,
            onDone = ::popNotLoggedInFlow,
        )
        notLoggedInFlow = flow
        backstack.addLast(NavTarget.NotLoggedInFlow)
        flow.onBuilt()
    }

    fun navigateToSession(sessionId: SessionId) {
        sessionStore.setLatestSession(sessionId.value)
    }

    private fun popNotLoggedInFlow() {
        if (backstack.lastOrNull() == NavTarget.NotLoggedInFlow) {
            backstack.removeLast()
        }
        notLoggedInFlow = null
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
        val flow = NotLoggedInFlow(
            sessionStore = sessionStore,
            featureFlagService = featureFlagService,
            announcementService = announcementService,
            onDone = ::popNotLoggedInFlow,
        )
        notLoggedInFlow = flow
        backstack.clear()
        backstack.addLast(NavTarget.NotLoggedInFlow)
        flow.onBuilt()
    }

    private fun switchToLoggedInFlow(sessionId: SessionId) {
        val client = matrixSessionCache.getOrRestore(sessionId).getOrNull() ?: return switchToSignedOutFlow(sessionId)
        backstack.clear()
        backstack.addLast(NavTarget.LoggedInFlow(sessionId))
        notLoggedInFlow = null
        loggedInFlow = LoggedInFlow(
            sessionId = sessionId,
            client = client,
            sessionStore = sessionStore,
            matrixClientProvider = matrixSessionCache,
            announcementService = announcementService,
            featureFlagService = featureFlagService,
            appPreferencesStore = appPreferencesStore,
            onNavigateToAddAccount = ::navigateToAddAccount,
            onNavigateToSession = ::navigateToSession,
        )
        restoreAllSessions()
    }

    private fun switchToSignedOutFlow(sessionId: SessionId) {
        backstack.clear()
        backstack.addLast(NavTarget.SignedOutFlow(sessionId))
        loggedInFlow = null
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
