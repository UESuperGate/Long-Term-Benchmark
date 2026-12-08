package org.wikipedia.page

import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.HostedActivity
import org.wikipedia.sdk.ShownDialog

interface HostedDialog : ShownDialog {
    val hostActivity: HostedActivity?
}

object ExclusiveBottomSheetPresenter {
    fun show(dialog: ShownDialog) {
        WikipediaApp.instance.dialogs.shown?.let {
            WikipediaApp.instance.dialogs.dismiss(it)
        }
        WikipediaApp.instance.dialogs.show(dialog)
    }

    fun getCurrentBottomSheet(activity: HostedActivity? = null): ShownDialog? {
        val current = WikipediaApp.instance.dialogs.shown ?: return null
        if (activity == null) return current
        return if (current is HostedDialog && current.hostActivity !== null && current.hostActivity !== activity) null else current
    }

    fun dismiss(dialog: ShownDialog) {
        WikipediaApp.instance.dialogs.dismiss(dialog)
    }
}
