package org.wikipedia.readaloud

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

class ReadAloudPageOwner(private val context: Context) {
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
            "openReadAloudModule" -> { state.put("surface", "read_aloud_card").put("moduleVisible", true).put("topicId", event.optString("topicId")); effects.put(effect("fetchReadAloudArticleCandidate").put("count", 1)) }
            "resolveMedia" -> { state.put("audioResolved", true).put("captionsLoaded", true).put("audioRevisionId", event.getLong("audioRevisionId")).put("durationMillis", event.getLong("durationMillis")).put("cueCount", event.getInt("cueCount")).put("hasError", false); effects.put(effect("resolveLeadSectionMedia")); effects.put(effect("loadVttCaptions")) }
            "pressPlay" -> { state.put("hasStartedPlayback", true); if (state.optBoolean("audioResolved")) { state.put("isPlaying", true); effects.put(effect("startPlayback")) } else { state.put("playWhenReady", true).put("isBuffering", true).put("isPlaying", false); effects.put(effect("requestPlayerPrepare")) } }
            "mediaResolved" -> { state.put("audioResolved", true).put("durationMillis", event.getLong("durationMillis")).put("isBuffering", false); effects.put(effect("setMediaItem")); if (state.optBoolean("playWhenReady")) { state.put("isPlaying", true).put("playWhenReady", false); effects.put(effect("startPlayback")) } }
            "pressPause" -> { state.put("isPlaying", false); effects.put(effect("pausePlayer").put("reason", "user")) }
            "loseCardFocus" -> { state.put("isPlaying", false).put("isInFocus", false); effects.put(effect("pausePlayer").put("reason", "focus_lost")) }
            "scrubToFraction" -> { val position = (state.getLong("durationMillis") * event.getDouble("fraction")).toLong(); state.put("positionMillis", position).put("displayPositionMillis", position); effects.put(effect("seekPlayer").put("positionMillis", position)) }
            "playbackEnded" -> { state.put("isPlaying", false).put("positionMillis", 0).put("hasFinishedPlayback", true); effects.put(effect("pausePlayer").put("reason", "ended")); effects.put(effect("seekPlayer").put("positionMillis", 0)) }
            "playerError" -> { state.put("isPlaying", false).put("isBuffering", false).put("hasError", true).put("retryVisible", true); effects.put(effect("recordPlaybackError").put("code", event.optString("code"))) }
            "retryPlayback" -> { val attempt = state.optInt("resolveAttempt") + 1; state.put("resolveAttempt", attempt); effects.put(effect("retryMediaResolution").put("attempt", attempt)); if (external.optString("retryResult") == "success") { state.put("hasError", false).put("retryVisible", false).put("isPlaying", true); effects.put(effect("startPlayback")) } }
        }

    }

    private fun effect(name: String) = JSONObject().put("name", name)
    private fun persist() { context.getSharedPreferences(PREFS, 0).edit().putString("snapshot", persistence.toString()).commit() }
    fun snapshot(): JSONObject = JSONObject().put("featureAvailable", true).put("state", JSONObject(state.toString()))
        .put("persistence", JSONObject(persistence.toString())).put("effects", JSONArray(effects.toString()))
        .put("invokedProductionMethods", JSONArray(methods.toString()))
    companion object { const val PREFS = "07_home_read_aloud" }
}
