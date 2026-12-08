/*
 * Focused port of features/ftue/impl/sessionverification/choosemode/ChooseSelfVerificationModePresenter.kt
 * from Element X Android v26.09.4 (no currentUser field yet).
 */
package io.element.android.features.ftue

import io.element.android.features.logout.DirectLogoutPresenter
import io.element.android.features.logout.DirectLogoutState
import io.element.android.libraries.matrix.api.MatrixClient

data class ChooseSelfVerificationModeState(
    val directLogoutState: DirectLogoutState,
)

class ChooseSelfVerificationModePresenter(
    matrixClient: MatrixClient,
) {
    private val directLogoutPresenter = DirectLogoutPresenter(matrixClient)

    var state: ChooseSelfVerificationModeState = ChooseSelfVerificationModeState(
        directLogoutState = directLogoutPresenter.state,
    )
        private set
}
