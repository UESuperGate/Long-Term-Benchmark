/* Port of settings/Prefs.kt (r/50610), reduced to the preferences of this slice. */
package org.wikipedia.settings

import org.wikipedia.WikipediaApp
import org.wikipedia.edit.EDITOR_CHOICE_VE

object Prefs {
    private val io get() = WikipediaApp.instance.prefsIo

    var totalAnonDescriptionsEdited
        get() = io.getInt(PreferenceKeys.TOTAL_ANON_DESCRIPTIONS_EDITED, 0)
        set(value) = io.setInt(PreferenceKeys.TOTAL_ANON_DESCRIPTIONS_EDITED, value)

    var autoShowEditNotices
        get() = io.getBoolean(PreferenceKeys.AUTO_SHOW_EDIT_NOTICES, true)
        set(value) = io.setBoolean(PreferenceKeys.AUTO_SHOW_EDIT_NOTICES, value)

    var isReadingListSyncEnabled
        get() = io.getBoolean(PreferenceKeys.SYNC_READING_LISTS, false)
        set(enabled) = io.setBoolean(PreferenceKeys.SYNC_READING_LISTS, enabled)

    var editTypingSuggestions
        get() = io.getBoolean(PreferenceKeys.EDIT_TYPING_SUGGESTIONS, true)
        set(value) = io.setBoolean(PreferenceKeys.EDIT_TYPING_SUGGESTIONS, value)

    var editorModeChoice
        get() = io.getInt(PreferenceKeys.EDITOR_MODE_CHOICE, EDITOR_CHOICE_VE)
        set(value) = io.setInt(PreferenceKeys.EDITOR_MODE_CHOICE, value)

    var editorModeChoiceShowDialog
        get() = io.getBoolean(PreferenceKeys.EDITOR_MODE_CHOICE_SHOW_DIALOG, true)
        set(value) = io.setBoolean(PreferenceKeys.EDITOR_MODE_CHOICE_SHOW_DIALOG, value)
}
