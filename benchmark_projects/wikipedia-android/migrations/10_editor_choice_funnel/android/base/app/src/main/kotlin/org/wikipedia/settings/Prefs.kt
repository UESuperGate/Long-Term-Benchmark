/* Port of settings/Prefs.kt (r/50600), reduced to the preferences of this slice. */
package org.wikipedia.settings

import org.wikipedia.WikipediaApp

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
}
