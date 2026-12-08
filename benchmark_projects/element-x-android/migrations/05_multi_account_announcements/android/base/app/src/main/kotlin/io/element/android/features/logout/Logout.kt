/*
 * Focused port of features/logout/impl (LogoutPresenter, DirectLogoutPresenter) from Element X Android v26.09.4.
 */
package io.element.android.features.logout

import io.element.android.libraries.matrix.api.MatrixClient

enum class AsyncActionStatus {
    Uninitialized,
    ConfirmingNoParams,
    Loading,
    Success,
    Failure,
}

sealed interface DirectLogoutEvent {
    data class Logout(val ignoreSdkError: Boolean) : DirectLogoutEvent
    data object CloseDialogs : DirectLogoutEvent
}

data class DirectLogoutState(
    val canDoDirectSignOut: Boolean,
    val logoutAction: AsyncActionStatus,
)

class DirectLogoutPresenter(
    private val matrixClient: MatrixClient,
) {
    private var logoutAction: AsyncActionStatus = AsyncActionStatus.Uninitialized

    var state: DirectLogoutState = computeState()
        private set

    fun refresh() {
        state = computeState()
    }

    fun handleEvent(event: DirectLogoutEvent) {
        when (event) {
            is DirectLogoutEvent.Logout -> {
                logoutAction = AsyncActionStatus.Loading
                matrixClient.logout(userInitiated = true, ignoreSdkError = event.ignoreSdkError)
                logoutAction = AsyncActionStatus.Success
            }
            DirectLogoutEvent.CloseDialogs -> {
                logoutAction = AsyncActionStatus.Uninitialized
            }
        }
        refresh()
    }

    private fun computeState(): DirectLogoutState = DirectLogoutState(
        canDoDirectSignOut = !matrixClient.isLastDevice && matrixClient.isBackupUploadSteady,
        logoutAction = logoutAction,
    )
}

sealed interface LogoutEvent {
    data class Logout(val ignoreSdkError: Boolean) : LogoutEvent
    data object CloseDialogs : LogoutEvent
}

data class LogoutState(
    val isLastDevice: Boolean,
    val logoutAction: AsyncActionStatus,
)

class LogoutPresenter(
    private val matrixClient: MatrixClient,
) {
    private var logoutAction: AsyncActionStatus = AsyncActionStatus.Uninitialized

    var state: LogoutState = computeState()
        private set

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
        isLastDevice = matrixClient.isLastDevice,
        logoutAction = logoutAction,
    )
}
