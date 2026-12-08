package org.wikipedia.settings

import org.json.JSONArray
import org.json.JSONObject
import org.wikipedia.WikipediaApp
import org.wikipedia.feed.personalization.homepreference.HomePreferenceType
import org.wikipedia.sdk.Cancellable

data class SavedLocationAndZoom(
    val latitude: Double,
    val longitude: Double,
    val zoom: Float
)

object PreferenceKeys {
    const val HOME_LANGUAGE_CODE = "homeLanguageCode"
    const val HOME_PREFERENCE_SELECTION = "homePreferenceSelection"
    const val PLACES_LAST_LOCATION_AND_ZOOM = "placesLastLocation"
    const val HIDDEN_CARDS_LEGACY = "legacyHiddenCards"
    const val OTD_GAME_QUESTIONS_PER_DAY = "otdGameQuestionsPerDay"
}

object Prefs {
    private val io get() = WikipediaApp.instance.prefsIo

    var homeLanguageCode: String
        get() = io.getString(PreferenceKeys.HOME_LANGUAGE_CODE, WikipediaApp.instance.languageState.appLanguageCode)
            ?: WikipediaApp.instance.languageState.appLanguageCode
        set(value) = io.setString(PreferenceKeys.HOME_LANGUAGE_CODE, value)

    var homePreferenceSelection: HomePreferenceType
        get() {
            val raw = io.getString(PreferenceKeys.HOME_PREFERENCE_SELECTION, HomePreferenceType.PERSONALIZED.name)
            return HomePreferenceType.values().firstOrNull { it.name == raw } ?: HomePreferenceType.PERSONALIZED
        }
        set(value) = io.setString(PreferenceKeys.HOME_PREFERENCE_SELECTION, value.name)

    var hiddenCards: List<String>
        get() {
            val raw = io.getString(PreferenceKeys.HIDDEN_CARDS_LEGACY, null) ?: return emptyList()
            val arr = runCatching { JSONArray(raw) }.getOrNull() ?: return emptyList()
            return (0 until arr.length()).map { arr.getString(it) }
        }
        set(value) {
            val arr = JSONArray()
            value.forEach { arr.put(it) }
            io.setString(PreferenceKeys.HIDDEN_CARDS_LEGACY, arr.toString())
        }

    var placesLastLocationAndZoomLevel: SavedLocationAndZoom?
        get() {
            val raw = io.getString(PreferenceKeys.PLACES_LAST_LOCATION_AND_ZOOM, null) ?: return null
            val obj = runCatching { JSONObject(raw) }.getOrNull() ?: return null
            if (!obj.has("latitude") || !obj.has("longitude")) return null
            return SavedLocationAndZoom(
                latitude = obj.getDouble("latitude"),
                longitude = obj.getDouble("longitude"),
                zoom = obj.optDouble("zoom", 13.0).toFloat()
            )
        }
        set(value) {
            if (value == null) {
                io.setString(PreferenceKeys.PLACES_LAST_LOCATION_AND_ZOOM, null)
            } else {
                val obj = JSONObject()
                    .put("latitude", value.latitude)
                    .put("longitude", value.longitude)
                    .put("zoom", value.zoom.toDouble())
                io.setString(PreferenceKeys.PLACES_LAST_LOCATION_AND_ZOOM, obj.toString())
            }
        }

    /** Reactive Places last-location observer deduplicated by latitude and longitude. */
    fun observePlacesLastLocation(listener: (SavedLocationAndZoom?) -> Unit): Cancellable {
        var last = placesLastLocationAndZoomLevel
        listener(last)
        return io.observeKeys(listOf(PreferenceKeys.PLACES_LAST_LOCATION_AND_ZOOM)) {
            val current = placesLastLocationAndZoomLevel
            val sameCoords = last?.latitude == current?.latitude && last?.longitude == current?.longitude
            if (!sameCoords) {
                last = current
                listener(current)
            }
        }
    }

    var otdGameQuestionsPerDay: Int
        get() = io.getInt(PreferenceKeys.OTD_GAME_QUESTIONS_PER_DAY, 5)
        set(value) = io.setInt(PreferenceKeys.OTD_GAME_QUESTIONS_PER_DAY, value)
}
