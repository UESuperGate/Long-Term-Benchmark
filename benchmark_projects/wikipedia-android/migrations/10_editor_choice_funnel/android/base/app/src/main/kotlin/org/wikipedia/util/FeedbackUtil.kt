/* Port of util/FeedbackUtil.kt (r/50610): snackbars by string resource key. */
package org.wikipedia.util

import org.wikipedia.WikipediaApp

object FeedbackUtil {
    fun showMessage(message: String) {
        WikipediaApp.instance.ui.showMessage(message)
    }
}
