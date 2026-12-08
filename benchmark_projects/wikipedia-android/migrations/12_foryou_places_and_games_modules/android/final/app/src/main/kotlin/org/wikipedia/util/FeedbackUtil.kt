package org.wikipedia.util

import org.wikipedia.WikipediaApp

object FeedbackUtil {
    class SnackbarBuilder(private val message: String) {
        private var actionLabel: String? = null
        private var onAction: (() -> Unit)? = null

        fun setAction(label: String, action: () -> Unit): SnackbarBuilder {
            actionLabel = label
            onAction = action
            return this
        }

        fun show() {
            WikipediaApp.instance.ui.showMessage(message, actionLabel, onAction)
        }
    }

    fun makeSnackbar(message: String): SnackbarBuilder = SnackbarBuilder(message)
}
