/*
 * Port of libraries/designsystem/.../snackbar/SnackbarDispatcher and the AsyncIndicator host
 * (Element X Android v26.09.4), reduced to their message contracts.
 */
package io.element.android.libraries.designsystem

/** A transient message shown at the bottom of the screen. [messageKey] is the CommonStrings key. */
data class SnackbarMessage(val messageKey: String)

interface SnackbarDispatcher {
    fun post(message: SnackbarMessage)
}

/** A short-lived banner at the top of the screen. [textKey] is the CommonStrings/CommonPlurals key. */
data class AsyncIndicator(val textKey: String, val quantity: Int? = null)

interface AsyncIndicatorState {
    fun enqueue(indicator: AsyncIndicator)
}
