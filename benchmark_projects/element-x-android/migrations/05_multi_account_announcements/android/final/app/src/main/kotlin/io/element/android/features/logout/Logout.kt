/*
 * Focused port of features/logout/impl/LogoutPresenter.kt (Element X Android v26.10.1, PR #7788).
 */
package io.element.android.features.logout

import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MatrixUser

enum class AsyncActionStatus {
    Uninitialized,
    ConfirmingNoParams,
    Loading,
    Success,
    Failure,
}

sealed interface LogoutEvent {
    data class Logout(val ignoreSdkError: Boolean) : LogoutEvent
    data object CloseDialogs : LogoutEvent
}

data class LogoutState(
    val currentUser: MatrixUser,
    val isLastDevice: Boolean,
    val logoutAction: AsyncActionStatus,
)

class LogoutPresenter(
    private val matrixClient: MatrixClient,
) {
    private var logoutAction: AsyncActionStatus = AsyncActionStatus.Uninitialized

    var state: LogoutState = computeState()
        private set

    init {
        matrixClient.addProfileListener {
            state = computeState()
        }
    }

    fun handleEvent(event: LogoutEvent) {
        when (event) {
            is LogoutEvent.Logout -> {
                if (logoutAction == AsyncActionStatus.ConfirmingNoParams || event.ignoreSdkError) {
                    logoutAction = AsyncActionStatus.Loading
                    matrixClient.logout(userInitiated = true, ignoreSdkError = event.ignoreSdkError)
                    logoutAction = AsyncActionStatus.Success
                } else {
                    logoutAction = AsyncActionStatus.ConfirmingNoParams
                }
            }
            LogoutEvent.CloseDialogs -> {
                logoutAction = AsyncActionStatus.Uninitialized
            }
        }
        state = computeState()
    }

    private fun computeState(): LogoutState = LogoutState(
        currentUser = matrixClient.userProfile,
        isLastDevice = matrixClient.isLastDevice,
        logoutAction = logoutAction,
    )
}
