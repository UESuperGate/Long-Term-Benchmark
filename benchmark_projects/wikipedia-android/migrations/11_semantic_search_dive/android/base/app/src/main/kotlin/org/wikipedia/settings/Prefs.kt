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
}

object Prefs {
    val appInstallId: String get() = WikipediaApp.instance.appInstallID

    fun observeKeys(vararg keys: String, listener: () -> Unit): Cancellable =
        WikipediaApp.instance.prefsIo.observeKeys(keys.toList(), listener)
}
