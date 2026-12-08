/*
 * Focused port of appnav/NotLoggedInFlowNode.kt and ConfirmAccountProviderNode.kt
 * from Element X Android v26.09.4.
 */
package io.element.android.features.login

import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionStore

class NotLoggedInFlow(
    private val sessionStore: SessionStore,
    private val onDone: () -> Unit,
) {
    /** v26.09.4: ConfirmAccountProviderView had no back button. */
    fun onConfirmAccountProviderBackClick() {
        // Not wired in v26.09.4
    }

    fun completeLogin(sessionData: SessionData) {
        sessionStore.addSession(sessionData)
        onDone()
    }
}
