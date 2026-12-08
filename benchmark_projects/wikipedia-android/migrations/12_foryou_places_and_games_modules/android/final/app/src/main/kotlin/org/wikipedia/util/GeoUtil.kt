package org.wikipedia.util

import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.round
import kotlin.math.sin
import kotlin.math.sqrt

object GeoUtil {
    private const val EARTH_RADIUS_METERS = 6371000.0
    private val MILES_COUNTRIES = setOf("US", "GB", "LR", "MM")

    fun distanceMeters(lat1: Double, lon1: Double, lat2: Double, lon2: Double): Double {
        val phi1 = Math.toRadians(lat1)
        val phi2 = Math.toRadians(lat2)
        val dPhi = Math.toRadians(lat2 - lat1)
        val dLambda = Math.toRadians(lon2 - lon1)
        val a = sin(dPhi / 2.0) * sin(dPhi / 2.0) +
            cos(phi1) * cos(phi2) * sin(dLambda / 2.0) * sin(dLambda / 2.0)
        return 2.0 * EARTH_RADIUS_METERS * atan2(sqrt(a), sqrt(1.0 - a))
    }

    fun getDistanceWithUnit(
        startLat: Double,
        startLon: Double,
        endLat: Double,
        endLon: Double,
        countryCode: String
    ): String {
        val usingMiles = countryCode in MILES_COUNTRIES
        var distance = distanceMeters(startLat, startLon, endLat, endLon) / 1000.0
        if (usingMiles) {
            distance *= 0.62137119
        }
        val rounded = round(distance * 100.0) / 100.0
        var formatted = String.format(java.util.Locale.US, "%.2f", rounded)
        formatted = formatted.trimEnd('0').trimEnd('.')
        return "$formatted ${if (usingMiles) "mi" else "km"}"
    }
}
