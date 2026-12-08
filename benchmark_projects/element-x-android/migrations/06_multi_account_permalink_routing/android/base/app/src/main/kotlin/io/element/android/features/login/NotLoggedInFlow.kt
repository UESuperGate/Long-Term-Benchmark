/*
 * Focused port of features/login/NotLoggedInFlow.
 */
package io.element.android.features.login

import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionStore

class NotLoggedInFlow(
    private val sessionStore: SessionStore,
    private val onDone: () -> Unit,
) {
    fun completeLogin(sessionData: SessionData) {
        sessionStore.addSession(sessionData)
        onDone()
    }
}
