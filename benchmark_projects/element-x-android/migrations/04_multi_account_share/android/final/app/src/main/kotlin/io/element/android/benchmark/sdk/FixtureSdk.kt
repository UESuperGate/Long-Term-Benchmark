/*
 * Fixture-backed external leaves standing in for the Matrix Rust SDK (FFI clients) and the encrypted session store.
 * Production code only sees the interfaces from libraries/matrix/api. Every message sent is appended to the effect log.
 */
package io.element.android.benchmark.sdk

import io.element.android.libraries.matrix.api.ClientSessionDelegate
import io.element.android.libraries.matrix.api.CurrentUserMembership
import io.element.android.libraries.matrix.api.FfiClient
import io.element.android.libraries.matrix.api.FfiClientBuilder
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomInfo
import io.element.android.libraries.matrix.api.RoomListService
import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionStore
import io.element.android.libraries.matrix.api.SessionVerificationService
import io.element.android.libraries.matrix.api.SessionVerifiedStatus
import org.json.JSONArray
import org.json.JSONObject

class EffectLog {
    val rows = JSONArray()
    fun emit(name: String, vararg fields: Pair<String, Any?>) {
        val row = JSONObject().put("name", name)
        fields.forEach { (k, v) -> row.put(k, v ?: JSONObject.NULL) }
        rows.put(row)
    }
}

private fun JSONObject.sessionsArray(): List<JSONObject> =
    (optJSONArray("sessions") ?: JSONArray()).let { a -> (0 until a.length()).map { a.getJSONObject(it) } }

class FixtureSessionStore(given: JSONObject) : SessionStore {
    private val sessions = given.sessionsArray().map {
        SessionData(it.getString("userId"), it.optString("displayName").takeIf { n -> n.isNotEmpty() }, it.optBoolean("isTokenValid", true))
    }.toMutableList()
    private var latest: String? = given.optString("latestSessionId").takeIf { it.isNotEmpty() } ?: sessions.firstOrNull()?.userId
    private val listeners = mutableListOf<(List<SessionData>) -> Unit>()

    val latestSessionId: String? get() = latest

    override fun getAllSessions() = sessions.toList()
    override fun getSession(sessionId: String) = sessions.firstOrNull { it.userId == sessionId }
    override fun getLatestSession() = latest?.let(::getSession)
    override fun setLatestSession(sessionId: String) {
        latest = sessionId
    }

    override fun updateData(sessionData: SessionData) {
        val index = sessions.indexOfFirst { it.userId == sessionData.userId }
        if (index < 0) return
        sessions[index] = sessionData
        notifyListeners()
    }

    override fun removeSession(sessionId: String) {
        if (sessions.removeAll { it.userId == sessionId }) notifyListeners()
    }

    override fun addSessionsListener(listener: (List<SessionData>) -> Unit) {
        listeners += listener
        listener(sessions.toList())
    }

    private fun notifyListeners() = listeners.toList().forEach { it(sessions.toList()) }
}

/** The SDK side of every stored session: rooms, verification state and the delegate given when its client was built. */
class FixtureSdk(given: JSONObject, private val log: EffectLog) : FfiClientBuilder {
    private val sessions = given.sessionsArray().associateBy { it.getString("userId") }
    private val verification = mutableMapOf<String, SessionVerifiedStatus>()
    private val verificationListeners = mutableMapOf<String, MutableList<(SessionVerifiedStatus) -> Unit>>()
    private val delegates = mutableMapOf<String, ClientSessionDelegate>()

    init {
        sessions.forEach { (userId, json) -> verification[userId] = SessionVerifiedStatus.valueOf(json.optString("verification", "Verified")) }
    }

    override fun build(userId: String, sessionDelegate: ClientSessionDelegate): Result<FfiClient> {
        val json = sessions[userId] ?: return Result.failure(IllegalStateException("No stored session for $userId"))
        if (json.optBoolean("restoreFails", false)) return Result.failure(IllegalStateException("Could not restore $userId"))
        delegates[userId] = sessionDelegate
        return Result.success(FixtureClient(userId, json))
    }

    /** The homeserver rejected the access token of [userId]'s client. */
    fun authError(userId: String, isSoftLogout: Boolean) {
        delegates[userId]?.didReceiveAuthError(isSoftLogout)
    }

    /** The session of [userId] changed its verification state, for instance after verifying it. */
    fun setVerification(userId: String, status: SessionVerifiedStatus) {
        verification[userId] = status
        verificationListeners[userId]?.toList()?.forEach { it(status) }
    }

    private inner class FixtureClient(override val userId: String, private val json: JSONObject) : FfiClient {
        private val rooms: List<JSONObject> = (json.optJSONArray("rooms") ?: JSONArray()).let { a -> (0 until a.length()).map { a.getJSONObject(it) } }

        override val roomListService = object : RoomListService {
            override fun roomSummaries(): List<RoomInfo> = rooms.map {
                RoomInfo(RoomId(it.getString("roomId")), it.getString("name"),
                    CurrentUserMembership.valueOf(it.optString("membership", "JOINED")), it.optBoolean("isSpace", false))
            }
        }

        override val sessionVerificationService = object : SessionVerificationService {
            override val sessionVerifiedStatus: SessionVerifiedStatus get() = verification.getValue(userId)
            override fun addListener(listener: (SessionVerifiedStatus) -> Unit) {
                verificationListeners.getOrPut(userId) { mutableListOf() } += listener
            }
        }

        override fun sendText(roomId: RoomId, body: String): Result<Unit> {
            val room = rooms.firstOrNull { it.getString("roomId") == roomId.value }
            val outcome = if (room == null) "unknown_room" else room.optString("send", "ok")
            log.emit("send", "sessionId" to userId, "roomId" to roomId.value, "body" to body, "result" to outcome)
            return if (outcome == "ok") Result.success(Unit) else Result.failure(IllegalStateException("send failed: $outcome"))
        }
    }
}
