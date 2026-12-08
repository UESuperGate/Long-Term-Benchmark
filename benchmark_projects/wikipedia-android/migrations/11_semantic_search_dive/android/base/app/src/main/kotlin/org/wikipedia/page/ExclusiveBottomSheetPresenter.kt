package org.wikipedia.page

import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.ShownDialog

object ExclusiveBottomSheetPresenter {
    fun show(dialog: ShownDialog) {
        WikipediaApp.instance.dialogs.shown?.let {
            WikipediaApp.instance.dialogs.dismiss(it)
        }
        WikipediaApp.instance.dialogs.show(dialog)
    }

    fun getCurrentBottomSheet(): ShownDialog? = WikipediaApp.instance.dialogs.shown

    fun dismiss(dialog: ShownDialog) {
        WikipediaApp.instance.dialogs.dismiss(dialog)
    }
}
