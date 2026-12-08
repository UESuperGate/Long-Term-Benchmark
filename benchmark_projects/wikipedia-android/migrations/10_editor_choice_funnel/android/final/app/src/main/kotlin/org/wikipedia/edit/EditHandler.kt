/*
 * Port of edit/EditHandler.kt (r/50610): handles the page's edit pencils (JavaScript bridge messages). The popup menu
 * anchored at the touch point becomes a PopupMenu shown through the DialogHost leaf.
 */
package org.wikipedia.edit

import org.json.JSONObject
import org.wikipedia.Constants
import org.wikipedia.page.Page
import org.wikipedia.page.PageFragment
import org.wikipedia.views.PopupMenu

class EditHandler(private val fragment: PageFragment) {

    private var currentPage: Page? = null
    private var menuItemClick = false

    fun onMessage(messageType: String, messagePayload: JSONObject?) {
        currentPage?.let {
            if (messageType == TYPE_EDIT_SECTION) {
                val sectionId = messagePayload?.optInt(PAYLOAD_SECTION_ID, 0) ?: 0
                if (sectionId == 0 && DescriptionEditUtil.isEditAllowed(it) && it.isArticle) {
                    val menu = PopupMenu(listOf(MENU_EDIT_DESCRIPTION, MENU_EDIT_LEAD_SECTION))
                    menu.setOnMenuItemClickListener(EditMenuClickListener())
                    menu.setOnDismissListener {
                        if (!menuItemClick) {
                            fragment.dismissEditHandlerMenu(fragment.title)
                        }
                    }
                    menu.show()
                } else {
                    startEditingSection(sectionId, null)
                }
            } else if (messageType == TYPE_ADD_TITLE_DESCRIPTION && DescriptionEditUtil.isEditAllowed(it)) {
                fragment.verifyBeforeEditingDescription(null, Constants.InvokeSource.PAGE_DESCRIPTION_CTA)
            }
        }
    }

    private inner class EditMenuClickListener : (String) -> Boolean {
        override fun invoke(item: String): Boolean {
            menuItemClick = when (item) {
                MENU_EDIT_DESCRIPTION -> {
                    fragment.verifyBeforeEditingDescription(null, Constants.InvokeSource.PAGE_EDIT_PENCIL)
                    true
                }
                MENU_EDIT_LEAD_SECTION -> {
                    startEditingSection(0, null)
                    true
                }
                else -> false
            }
            return menuItemClick
        }
    }

    fun setPage(page: Page?) {
        page?.let {
            currentPage = it
        }
    }

    fun startEditingSection(sectionID: Int, highlightText: String?) {
        currentPage?.let {
            if (sectionID < 0 || sectionID >= it.sections.size) {
                return
            }
            fragment.onRequestEditSection(it.sections[sectionID].id, it.sections[sectionID].anchor, it.title, highlightText)
        }
    }

    fun startEditingArticle() {
        currentPage?.let {
            fragment.onRequestEditSection(-1, null, it.title, null)
        }
    }

    companion object {
        const val TYPE_EDIT_SECTION = "edit_section"
        const val TYPE_ADD_TITLE_DESCRIPTION = "add_title_description"
        private const val PAYLOAD_SECTION_ID = "sectionId"
        const val MENU_EDIT_DESCRIPTION = "menu_page_header_edit_description"
        const val MENU_EDIT_LEAD_SECTION = "menu_page_header_edit_lead_section"
        const val RESULT_REFRESH_PAGE = 1
    }
}

object DescriptionEditUtil {
    fun isEditAllowed(page: Page): Boolean = page.descriptionEditable
}
