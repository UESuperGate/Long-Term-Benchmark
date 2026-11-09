package org.wikipedia.yearreview

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

class YearReviewPageOwner(private val context: Context) {
    private var state = JSONObject()
    private var persistence = JSONObject()
    private var external = JSONObject()
    private val effects = JSONArray()
    private val methods = JSONArray()

    fun mount(input: JSONObject) {
        methods.put("mount")
        state = JSONObject((input.optJSONObject("state") ?: JSONObject()).toString())
        state.put("sessionId", input.optString("sessionId"))
        persistence = JSONObject((input.optJSONObject("persistence") ?: JSONObject()).toString())
        external = JSONObject((input.optJSONObject("external") ?: JSONObject()).toString())
        persist()
    }

    fun dispatch(event: JSONObject) {
        val name = event.optString("name")
        methods.put(name)

        when (name) {
            "checkAvailability" -> {
                effects.put(effect("evaluateYearInReviewAvailability")); var available = true; var reason = ""
                if (!external.optBoolean("openGlEs3", true)) { available = false; reason = "opengl" }
                else if (external.optBoolean("developerOverride", false)) available = true
                else if (!external.optBoolean("configPresent", false)) { available = false; reason = "config" }
                else if (external.optJSONArray("hiddenCountries")?.let { a -> (0 until a.length()).any { a.getString(it) == external.optString("country") } } == true) { available = false; reason = "country" }
                else if (external.optInt("appVersion") < external.optInt("minAppVersion")) { available = false; reason = "version" }
                else { val now = java.time.Instant.parse(external.getString("now")); available = !now.isBefore(java.time.Instant.parse(external.getString("activeStart"))) && now.isBefore(java.time.Instant.parse(external.getString("activeEnd"))); if (!available) reason = "date" }
                state.put("available", available).put("entryVisible", available); if (!available) state.put("suppressionReason", reason)
            }
            "loadYearInReview", "retryYearInReview" -> {
                val attempt = if (name == "retryYearInReview") 2 else 1; effects.put(effect("loadYearInReviewSnapshot").put("attempt", attempt).put("result", external.optString("repositoryResult")))
                if (external.optString("repositoryResult") == "failure") state.put("loading", false).put("error", "snapshot_unavailable").put("retryVisible", true)
                else { val personalized = external.optBoolean("loggedIn") && external.optInt("personalizedInsights") >= 2; val flow = if (personalized) "personalized" else "collective"; val count = if (personalized) external.optInt("personalizedInsights") + 2 else 7 + (if (external.optBoolean("donationEligible")) 1 else 0) + 1
                    state.put("loading", false).put("error", "").put("retryVisible", false).put("year", external.optInt("year", 2026)).put("flow", flow).put("pageCount", count).put("pageIndex", 0).put("includesYouMatter", !personalized && external.optBoolean("donationEligible")).put("includesEnd", true); if (!personalized) state.put("collectiveInsightCount", 7); effects.put(effect("decideYearInReviewFlow").put("flow", flow)) }
            }
            "advancePage" -> { val next = minOf(state.optInt("pageIndex") + 1, state.optInt("pageCount") - 1); state.put("pageIndex", next).put("progress", (next + 1.0) / state.optInt("pageCount")); effects.put(effect("renderYearInReviewPage").put("index", next)) }
            "shareCurrentSlide" -> { state.put("shareSheetVisible", true).put("sharedSlideId", event.optString("slideId")); effects.put(effect("captureYearInReviewSlide").put("slideId", event.optString("slideId"))); effects.put(effect("openPlatformShareSheet")) }
            "clearReadingHistory" -> { val cache = persistence.optJSONObject("cache") ?: JSONObject(); cache.put("readingStats", JSONObject.NULL); persistence.put("cache", cache); state.put("cacheInvalidated", true); effects.put(effect("invalidateYearInReviewReadingStats")); persist() }
        }

    }

    private fun effect(name: String) = JSONObject().put("name", name)
    private fun persist() { context.getSharedPreferences(PREFS, 0).edit().putString("snapshot", persistence.toString()).commit() }
    fun snapshot(): JSONObject = JSONObject().put("featureAvailable", true).put("state", JSONObject(state.toString()))
        .put("persistence", JSONObject(persistence.toString())).put("effects", JSONArray(effects.toString()))
        .put("invokedProductionMethods", JSONArray(methods.toString()))
    companion object { const val PREFS = "08_year_in_review" }
}
