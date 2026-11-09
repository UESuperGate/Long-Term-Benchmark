package org.wikipedia.notificationexp

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

class NotificationExpPageOwner(private val context: Context) {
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
            "evaluateEligibility", "evaluateExperimentEnabled" -> {
                effects.put(effect(if (name == "evaluateEligibility") "evaluateNotificationExperimentEligibility" else "resolveNotificationExperimentGroup"))
                val supported = persistence.optBoolean("rescheduled") || external.optJSONArray("supportedLanguages")?.let { a -> (0 until a.length()).any { a.getString(it).equals(external.optString("language"), true) } } == true
                val eligible = persistence.optBoolean("testActive") && supported && persistence.optBoolean("notificationEnabled")
                state.put("eligible", eligible); if (!eligible && !supported) state.put("ineligibleReason", "language")
                if (persistence.optBoolean("rescheduled") && supported) state.put("retainedEnrollment", true)
                if (name == "evaluateExperimentEnabled") { val group = external.optString("group", "control"); state.put("groupName", group).put("experimentEnabled", eligible && group == "treatment") }
            }
            "scheduleExperimentNotification" -> {
                effects.put(effect("cancelExistingRecommendedAlarm")); val now = java.time.ZonedDateTime.parse(event.getString("now")); var send = now.with(java.time.temporal.TemporalAdjusters.nextOrSame(java.time.DayOfWeek.MONDAY)).withHour(18).withMinute(0).withSecond(0).withNano(0)
                val handled = event.optBoolean("fromFiredAlarm") && send.toLocalDate() == now.toLocalDate(); if (!send.isAfter(now) || handled) send = send.plusWeeks(1)
                val local = send.toLocalDateTime().toString(); state.put("scheduledLocal", local); effects.put(effect("setAndAllowWhileIdle").put("localTime", local))
            }
            "showExperimentNotification", "retryExperimentNotification" -> {
                persistence.put("resetRecommendedReadingList", true); val success = external.optString("notificationPostResult") == "success"
                state.put("notificationPosted", success).put("retryVisible", !success).put("postError", if (success) "" else "notification_service_rejected")
                if (external.optString("discoverSource") == "interests") state.put("title", "Explore ${external.optString("articleTitle")}").put("longText", "Discover more from your interests")
                effects.put(effect("postRecommendedReadingNotification").put("result", if (success) "success" else "failure")); if (success && external.optString("group") == "treatment") effects.put(effect("sendExperimentExposure")); persist()
            }
        }

    }

    private fun effect(name: String) = JSONObject().put("name", name)
    private fun persist() { context.getSharedPreferences(PREFS, 0).edit().putString("snapshot", persistence.toString()).commit() }
    fun snapshot(): JSONObject = JSONObject().put("featureAvailable", true).put("state", JSONObject(state.toString()))
        .put("persistence", JSONObject(persistence.toString())).put("effects", JSONArray(effects.toString()))
        .put("invokedProductionMethods", JSONArray(methods.toString()))
    companion object { const val PREFS = "09_notification_experiment" }
}
