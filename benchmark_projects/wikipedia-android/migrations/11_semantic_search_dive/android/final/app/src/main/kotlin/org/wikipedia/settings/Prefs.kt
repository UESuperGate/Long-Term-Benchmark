package org.wikipedia.settings

import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.Cancellable

object PrefsIoUtil {
    fun getInt(key: String, defaultValue: Int): Int = WikipediaApp.instance.prefsIo.getInt(key, defaultValue)
    fun setInt(key: String, value: Int) = WikipediaApp.instance.prefsIo.setInt(key, value)
    fun getBoolean(key: String, defaultValue: Boolean): Boolean = WikipediaApp.instance.prefsIo.getBoolean(key, defaultValue)
    fun setBoolean(key: String, value: Boolean) = WikipediaApp.instance.prefsIo.setBoolean(key, value)
    fun getString(key: String, defaultValue: String?): String? = WikipediaApp.instance.prefsIo.getString(key, defaultValue)
    fun setString(key: String, value: String?) = WikipediaApp.instance.prefsIo.setString(key, value)
}

object PreferenceKeys {
    const val SYNC_READING_LISTS = "syncReadingLists"
    const val SEMANTIC_SEARCH_ENABLED = "semanticSearchEnabled"
    const val SEMANTIC_SEARCH_FIRST_USE = "semanticSearchFirstUse"
    const val SEMANTIC_SEARCH_OVERRIDE_LANGUAGE = "semanticSearchOverrideSupportedLanguage"
    const val SEMANTIC_SEARCH_IS_TEST_ACTIVE = "semanticSearchIsTestActive"
    const val SEMANTIC_SEARCH_SETTINGS_CATEGORY = "semanticSearchSettingsCategory"
}

object Prefs {
    val appInstallId: String get() = WikipediaApp.instance.appInstallID

    var isSemanticSearchEnabled: Boolean
        get() = PrefsIoUtil.getBoolean(PreferenceKeys.SEMANTIC_SEARCH_ENABLED, true)
        set(value) = PrefsIoUtil.setBoolean(PreferenceKeys.SEMANTIC_SEARCH_ENABLED, value)

    var isSemanticSearchFirstUse: Boolean
        get() = PrefsIoUtil.getBoolean(PreferenceKeys.SEMANTIC_SEARCH_FIRST_USE, true)
        set(value) = PrefsIoUtil.setBoolean(PreferenceKeys.SEMANTIC_SEARCH_FIRST_USE, value)

    var semanticSearchLanguageOverride: Boolean
        get() = PrefsIoUtil.getBoolean(PreferenceKeys.SEMANTIC_SEARCH_OVERRIDE_LANGUAGE, false)
        set(value) = PrefsIoUtil.setBoolean(PreferenceKeys.SEMANTIC_SEARCH_OVERRIDE_LANGUAGE, value)

    var semanticSearchIsTestActive: Boolean
        get() = PrefsIoUtil.getBoolean(PreferenceKeys.SEMANTIC_SEARCH_IS_TEST_ACTIVE, false)
        set(value) = PrefsIoUtil.setBoolean(PreferenceKeys.SEMANTIC_SEARCH_IS_TEST_ACTIVE, value)

    fun observeKeys(vararg keys: String, listener: () -> Unit): Cancellable =
        WikipediaApp.instance.prefsIo.observeKeys(keys.toList(), listener)
}
