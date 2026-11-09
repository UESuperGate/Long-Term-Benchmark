package org.wikipedia.donation

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

class DonationPageOwner(private val context: Context) {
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
            "loadConfiguration", "retryConfiguration" -> {
                effects.put(effect("fetchDonationConfig").put("attempt", if (name == "retryConfiguration") 2 else 1)
                    .put("result", external.optString("configResult", "success")))
                if (external.optString("configResult", "success") == "failure") {
                    state.put("loading", false).put("error", "config_unavailable").put("retryVisible", true)
                } else {
                    state.put("surface", "settings").put("loading", false).put("error", "").put("retryVisible", false)
                        .put("amountPresets", JSONArray(listOf(1.0, 3.0, 5.0))).put("frequencyPresets", JSONArray(listOf(5, 10, 20)))
                        .put("selectedAmount", 1.0).put("selectedFrequency", 5)
                        .put("minimumAmount", external.optDouble("minimumAmount", 1.0)).put("maximumAmount", external.optDouble("maximumAmount", 100.0))
                }
            }
            "selectDonationPreset" -> state.put("selectedAmount", event.getDouble("amount")).put("amountSource", "preset:${event.getInt("index")}")
                .put("amountError", "").put("confirmEnabled", true).also { effects.put(effect("updateDonationAmountState").put("source", "preset")) }
            "enterCustomAmount" -> {
                val text = event.optString("text")
                val amount = text.toDoubleOrNull()
                val result = when { amount == null -> "required"; amount < state.optDouble("minimumAmount", 1.0) -> "below_minimum"; amount > state.optDouble("maximumAmount", 100.0) -> "above_maximum"; else -> "valid" }
                state.put("amountError", if (result == "valid") "" else result).put("confirmEnabled", result == "valid")
                if (amount != null) state.put("selectedAmount", amount).put("amountSource", "custom")
                effects.put(effect("validateCustomAmount").put("result", result))
            }
            "selectReadFrequency" -> state.put("selectedFrequency", event.getInt("frequency")).put("frequencySource", "preset:${event.getInt("index")}")
                .also { effects.put(effect("updateReadFrequencyState").put("source", "preset")) }
            "saveReminder" -> {
                persistence.put("userEnabled", true).put("donateAmount", state.optDouble("selectedAmount"))
                    .put("articleFrequency", state.optInt("selectedFrequency")).put("setupTimestamp", event.getLong("timestamp"))
                state.put("saved", true); effects.put(effect("persistDonationReminder")); effects.put(effect("logReminderConfirm").put("defaultMilestone", false)); persist()
            }
            "recordQualifiedRead" -> {
                effects.put(effect("countQualifiedArticleRead")); val next = persistence.optInt("articleVisit") + 1
                if (event.optInt("timeSpentSec") >= 5 && external.optBoolean("experimentEnabled", true) && next >= persistence.optInt("articleFrequency")) {
                    persistence.put("articleVisit", 0).put("isReminderReady", true).put("timesReminderShown", 0)
                        .put("goalReachedCount", persistence.optInt("goalReachedCount") + 1); effects.put(effect("activateDonationReminder")); persist()
                } else { persistence.put("articleVisit", next); persist() }
            }
            "consumeReminderPrompt" -> {
                val current = event.getLong("currentEpochDay"); val show = persistence.optBoolean("isReminderReady") && persistence.optInt("timesReminderShown") < 2 && current - persistence.optLong("promptLastSeen") > 0
                if (show) { val count = persistence.optInt("timesReminderShown") + 1; persistence.put("timesReminderShown", count).put("promptLastSeen", current).put("isReminderReady", count < 2)
                    state.put("surface", "donation_reminder").put("reminderVisible", true); effects.put(effect("showDonationReminder")); persist() }
            }
        }

    }

    private fun effect(name: String) = JSONObject().put("name", name)
    private fun persist() { context.getSharedPreferences(PREFS, 0).edit().putString("snapshot", persistence.toString()).commit() }
    fun snapshot(): JSONObject = JSONObject().put("featureAvailable", true).put("state", JSONObject(state.toString()))
        .put("persistence", JSONObject(persistence.toString())).put("effects", JSONArray(effects.toString()))
        .put("invokedProductionMethods", JSONArray(methods.toString()))
    companion object { const val PREFS = "06_donation_reminder_v3" }
}
