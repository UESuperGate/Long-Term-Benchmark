package org.wikipedia.notificationexp

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

class NotificationExpPageOwner(private val context: Context) {
    private var state = JSONObject()
    private var persistence = JSONObject()
    private val methods = JSONArray()
    fun mount(input: JSONObject) { methods.put("mount"); state = JSONObject((input.optJSONObject("state") ?: JSONObject()).toString()).put("sessionId", input.optString("sessionId")); persistence = JSONObject((input.optJSONObject("persistence") ?: JSONObject()).toString()); context.getSharedPreferences(PREFS, 0).edit().putString("snapshot", persistence.toString()).commit() }
    fun dispatch(event: JSONObject) { methods.put(event.optString("name")) }
    fun snapshot(): JSONObject = JSONObject().put("featureAvailable", false).put("state", JSONObject(state.toString())).put("persistence", JSONObject(persistence.toString())).put("effects", JSONArray()).put("invokedProductionMethods", JSONArray(methods.toString()))
    companion object { const val PREFS = "09_notification_experiment" }
}
