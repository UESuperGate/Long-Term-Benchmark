/*
 * Focused port of libraries/accountselect (Element X Android v26.10.1, before PR #7967).
 */
package io.element.android.libraries.accountselect

import io.element.android.libraries.matrix.api.MatrixUser
import io.element.android.libraries.matrix.api.SessionStore
import io.element.android.libraries.matrix.api.toMatrixUser

data class AccountSelectState(
    val accounts: List<MatrixUser>,
)

class AccountSelectPresenter(
    private val sessionStore: SessionStore,
) {
    val state: AccountSelectState
        get() = AccountSelectState(
            accounts = sessionStore.getAllSessions().map { it.toMatrixUser() },
        )
}
