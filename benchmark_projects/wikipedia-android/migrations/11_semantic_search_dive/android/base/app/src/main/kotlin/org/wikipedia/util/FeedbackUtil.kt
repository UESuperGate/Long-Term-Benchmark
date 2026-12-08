package org.wikipedia.util

import org.wikipedia.WikipediaApp

object FeedbackUtil {
    fun showMessage(message: String, actionLabel: String? = null, onAction: (() -> Unit)? = null) {
        WikipediaApp.instance.ui.showMessage(message, actionLabel, onAction)
    }
}
