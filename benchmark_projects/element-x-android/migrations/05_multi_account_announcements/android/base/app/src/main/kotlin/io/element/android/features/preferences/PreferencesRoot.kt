/*
 * Focused port of features/preferences/impl/root/PreferencesRootPresenter.kt & PreferencesRootNode.kt
 * from Element X Android v26.09.4.
 */
package io.element.android.features.preferences

import io.element.android.features.logout.DirectLogoutEvent
import io.element.android.features.logout.DirectLogoutPresenter
import io.element.android.features.logout.DirectLogoutState
import io.element.android.libraries.matrix.api.AppPreferencesStore
import io.element.android.libraries.matrix.api.FeatureFlagService
import io.element.android.libraries.matrix.api.FeatureFlags
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MatrixUser
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.SessionStore

sealed interface PreferencesRootEvent {
    data class SwitchToSession(val sessionId: SessionId) : PreferencesRootEvent
    data object ToggleOtherAccountsExpanded : PreferencesRootEvent
}

data class PreferencesRootState(
    val myUser: MatrixUser,
    val directLogoutState: DirectLogoutState,
    val isMultiAccountEnabled: Boolean,
    val isOtherAccountsSectionExpanded: Boolean,
    val otherSessions: List<MatrixUser>,
)

class PreferencesRootPresenter(
    private val matrixClient: MatrixClient,
    private val featureFlagService: FeatureFlagService,
    private val sessionStore: SessionStore,
    private val appPreferencesStore: AppPreferencesStore,
) {
    private val directLogoutPresenter = DirectLogoutPresenter(matrixClient)

    var state: PreferencesRootState = computeState()
        private set

    init {
        sessionStore.addSessionsListener { refresh() }
        matrixClient.addProfileListener { refresh() }
        appPreferencesStore.addOtherAccountsExpandedListener { refresh() }
    }

    fun refresh() {
        directLogoutPresenter.refresh()
        state = computeState()
    }

    fun handleEvent(event: PreferencesRootEvent) {
        when (event) {
            is PreferencesRootEvent.SwitchToSession -> {
                sessionStore.setLatestSession(event.sessionId.value)
            }
            PreferencesRootEvent.ToggleOtherAccountsExpanded -> {
                appPreferencesStore.setOtherAccountsExpanded(!appPreferencesStore.isOtherAccountsExpanded())
            }
        }
        refresh()
    }

    fun onSignOutClick(startSignOutFlow: () -> Unit) {
        if (state.directLogoutState.canDoDirectSignOut) {
            directLogoutPresenter.handleEvent(DirectLogoutEvent.Logout(ignoreSdkError = false))
        } else {
            startSignOutFlow()
        }
    }

    private fun computeState(): PreferencesRootState {
        val otherSessions = sessionStore.getAllSessions()
            .filter { it.userId != matrixClient.sessionId.value }
            .map {
                MatrixUser(
                    userId = SessionId(it.userId),
                    displayName = it.displayName,
                    avatarUrl = it.avatarUrl,
                )
            }
        return PreferencesRootState(
            myUser = matrixClient.userProfile,
            directLogoutState = directLogoutPresenter.state,
            isMultiAccountEnabled = featureFlagService.isFeatureEnabled(FeatureFlags.MultiAccount),
            isOtherAccountsSectionExpanded = appPreferencesStore.isOtherAccountsExpanded(),
            otherSessions = otherSessions,
        )
    }
}
