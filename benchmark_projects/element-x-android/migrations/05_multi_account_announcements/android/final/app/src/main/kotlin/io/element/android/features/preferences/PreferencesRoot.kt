/*
 * Focused port of features/preferences/impl/root/{OtherAccount,PreferencesRootPresenter,PreferencesRootNode}.kt
 * from Element X Android v26.10.1 (PR #7788, #7917, #7922, #7961).
 */
package io.element.android.features.preferences

import io.element.android.libraries.matrix.api.AppPreferencesStore
import io.element.android.libraries.matrix.api.FeatureFlagService
import io.element.android.libraries.matrix.api.FeatureFlags
import io.element.android.libraries.matrix.api.MatrixClientProvider
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MatrixUser
import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.SessionStore
import io.element.android.libraries.matrix.api.toMatrixUser

data class OtherAccount(
    val user: MatrixUser,
    val unreadCount: Int,
)

sealed interface PreferencesRootEvent {
    data object ToggleOtherAccountsExpanded : PreferencesRootEvent
}

data class PreferencesRootState(
    val myUser: MatrixUser,
    val isMultiAccountEnabled: Boolean,
    val isOtherAccountsSectionExpanded: Boolean,
    val otherSessions: List<OtherAccount>,
)

class PreferencesRootPresenter(
    private val matrixClient: MatrixClient,
    private val featureFlagService: FeatureFlagService,
    private val sessionStore: SessionStore,
    private val matrixClientProvider: MatrixClientProvider,
    private val appPreferencesStore: AppPreferencesStore,
    private val onSwitchToSession: (SessionId) -> Unit,
) {
    private val observedOtherClients = mutableSetOf<SessionId>()

    var state: PreferencesRootState = computeState()
        private set

    init {
        sessionStore.addSessionsListener { refresh() }
        matrixClient.addProfileListener { refresh() }
        appPreferencesStore.addOtherAccountsExpandedListener { refresh() }
    }

    fun refresh() {
        state = computeState()
    }

    fun handleEvent(event: PreferencesRootEvent) {
        when (event) {
            PreferencesRootEvent.ToggleOtherAccountsExpanded -> {
                appPreferencesStore.setOtherAccountsExpanded(!appPreferencesStore.isOtherAccountsExpanded())
            }
        }
        refresh()
    }

    fun onOtherAccountClick(sessionId: SessionId) {
        onSwitchToSession(sessionId)
    }

    fun onSignOutClick(startSignOutFlow: () -> Unit) {
        // Always open the sign out screen from the settings (PR #7788)
        startSignOutFlow()
    }

    private fun computeState(): PreferencesRootState {
        val otherSessions = sessionStore.getAllSessions()
            .filter { it.userId != matrixClient.sessionId.value }
            .map { otherAccountFor(it) }
        return PreferencesRootState(
            myUser = matrixClient.userProfile,
            isMultiAccountEnabled = featureFlagService.isFeatureEnabled(FeatureFlags.MultiAccount),
            isOtherAccountsSectionExpanded = appPreferencesStore.isOtherAccountsExpanded(),
            otherSessions = otherSessions,
        )
    }

    private fun otherAccountFor(sessionData: SessionData): OtherAccount {
        val user = sessionData.toMatrixUser()
        val sid = SessionId(sessionData.userId)
        val client = matrixClientProvider.getOrNull(sid) ?: return OtherAccount(user = user, unreadCount = 0)
        if (observedOtherClients.add(sid)) {
            client.addProfileListener { refresh() }
            client.addUnreadCountListener { refresh() }
        }
        val profile = client.userProfile
        // Keep stored displayName and avatarThumbnail while attaching live status from client (PR #7961)
        return OtherAccount(
            user = user.copy(
                displayedStatus = profile.displayedStatus,
                rawStatus = profile.rawStatus,
            ),
            unreadCount = client.totalUnreadCount().getOrDefault(0L).toInt(),
        )
    }
}
