/*
 * Focused port of features/ftue/impl/sessionverification/choosemode/ChooseSelfVerificationModePresenter.kt
 * from Element X Android v26.10.1 (PR #7899).
 */
package io.element.android.features.ftue

import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MatrixUser

data class ChooseSelfVerificationModeState(
    val currentUser: MatrixUser,
)

class ChooseSelfVerificationModePresenter(
    private val matrixClient: MatrixClient,
) {
    var state: ChooseSelfVerificationModeState = ChooseSelfVerificationModeState(
        currentUser = matrixClient.userProfile,
    )
        private set

    init {
        matrixClient.addProfileListener {
            state = ChooseSelfVerificationModeState(currentUser = matrixClient.userProfile)
        }
    }
}
