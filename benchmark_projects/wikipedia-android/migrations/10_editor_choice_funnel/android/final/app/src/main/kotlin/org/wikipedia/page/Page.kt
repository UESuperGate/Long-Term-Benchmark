/* Port of page/Page.kt and history/HistoryEntry.kt (r/50610), reduced to what the edit flow reads. */
package org.wikipedia.page

import org.wikipedia.sdk.SectionModel

class Page(
    val title: PageTitle,
    val revision: Long,
    val sections: List<SectionModel>,
    val isArticle: Boolean,
    val descriptionEditable: Boolean
) {
    val canEdit: Boolean get() = true
}

class HistoryEntry(val title: PageTitle, val source: Int) {
    companion object {
        const val SOURCE_INTERNAL_LINK = 1
        const val SOURCE_EXTERNAL_LINK = 2
    }
}

enum class TabPosition { CURRENT_TAB, CURRENT_TAB_SQUASH, NEW_TAB_BACKGROUND, NEW_TAB_FOREGROUND, EXISTING_TAB }
