/*
 * Fixture-backed external leaves standing in for the Matrix Rust SDK (FFI clients) and SessionStore.
 */
package io.element.android.benchmark.sdk

import io.element.android.libraries.matrix.api.ClientSessionDelegate
import io.element.android.libraries.matrix.api.CurrentUserMembership
import io.element.android.libraries.matrix.api.DisplayedStatus
import io.element.android.libraries.matrix.api.FfiClient
import io.element.android.libraries.matrix.api.FfiClientBuilder
import io.element.android.libraries.matrix.api.LoggedInState
import io.element.android.libraries.matrix.api.MatrixUser
import io.element.android.libraries.matrix.api.ResolvedRoomAlias
import io.element.android.libraries.matrix.api.RoomAlias
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomInfo
import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.SessionStore
import io.element.android.libraries.matrix.api.UserId
import io.element.android.libraries.matrix.api.UserStatus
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

private fun JSONObject.optStringOrNull(key: String): String? {
    if (!has(key) || isNull(key)) return null
    return getString(key).takeIf { it.isNotEmpty() }
}

private fun JSONObject.parseDisplayedStatus(): DisplayedStatus? {
    if (!has("displayedStatus") || isNull("displayedStatus")) return null
    val obj = getJSONObject("displayedStatus")
    return DisplayedStatus(
        type = obj.optString("type", "UserSet"),
        emoji = obj.optStringOrNull("emoji"),
        text = obj.optStringOrNull("text"),
    )
}

class FixtureSessionStore(given: JSONObject) : SessionStore {
    private val sessions = mutableListOf<SessionData>()
    private val sessionsListeners = mutableListOf<(List<SessionData>) -> Unit>()
    private val loggedInListeners = mutableListOf<(LoggedInState) -> Unit>()

    init {
        val rows = given.sessionsArray()
        val explicitLatest = given.optStringOrNull("latestSessionId") ?: rows.firstOrNull()?.getString("userId")
        rows.forEachIndexed { index, it ->
            val userId = it.getString("userId")
            val pos = if (it.has("position")) it.getLong("position") else index.toLong()
            val usage = if (userId == explicitLatest) {
                rows.size.toLong() + 1L
            } else {
                (rows.size - index).toLong()
            }
            sessions += SessionData(
                userId = userId,
                displayName = it.optStringOrNull("displayName"),
                avatarUrl = it.optStringOrNull("avatarUrl"),
                userAvatarData = it.optStringOrNull("avatarThumbnail"),
                position = pos,
                lastUsageIndex = usage,
                isTokenValid = it.optBoolean("isTokenValid", true),
            )
        }
    }

    val latestSessionId: String?
        get() = getLatestSession()?.userId

    override fun getAllSessions(): List<SessionData> =
        sessions.sortedByDescending { it.lastUsageIndex }

    override fun getSession(sessionId: String): SessionData? =
        sessions.firstOrNull { it.userId == sessionId }

    override fun getLatestSession(): SessionData? =
        sessions.maxByOrNull { it.lastUsageIndex }

    override fun setLatestSession(sessionId: String) {
        val idx = sessions.indexOfFirst { it.userId == sessionId }
        if (idx < 0) return
        val maxUsage = sessions.maxOfOrNull { it.lastUsageIndex } ?: 0L
        if (sessions[idx].userId == getLatestSession()?.userId) return
        sessions[idx] = sessions[idx].copy(lastUsageIndex = maxUsage + 1L)
        notifyListeners()
    }

    override fun addSession(sessionData: SessionData) {
        val maxPos = sessions.maxOfOrNull { it.position } ?: -1L
        val maxUsage = sessions.maxOfOrNull { it.lastUsageIndex } ?: 0L
        val next = sessionData.copy(
            position = maxPos + 1L,
            lastUsageIndex = maxUsage + 1L,
        )
        sessions.removeAll { it.userId == sessionData.userId }
        sessions += next
        notifyListeners()
    }

    override fun updateData(sessionData: SessionData) {
        val idx = sessions.indexOfFirst { it.userId == sessionData.userId }
        if (idx < 0) return
        sessions[idx] = sessionData
        notifyListeners()
    }

    override fun removeSession(sessionId: String) {
        if (sessions.removeAll { it.userId == sessionId }) {
            notifyListeners()
        }
    }

    override fun addSessionsListener(listener: (List<SessionData>) -> Unit) {
        sessionsListeners += listener
        listener(getAllSessions())
    }

    override fun addLoggedInStateListener(listener: (LoggedInState) -> Unit) {
        loggedInListeners += listener
        listener(currentLoggedInState())
    }

    private fun currentLoggedInState(): LoggedInState {
        val latest = getLatestSession() ?: return LoggedInState.NotLoggedIn
        return LoggedInState.LoggedIn(latest.userId, latest.isTokenValid)
    }

    private fun notifyListeners() {
        val snapshot = getAllSessions()
        sessionsListeners.toList().forEach { it(snapshot) }
        val state = currentLoggedInState()
        loggedInListeners.toList().forEach { it(state) }
    }
}

class FixtureSdk(given: JSONObject, private val log: EffectLog) : FfiClientBuilder {
    private val sessionSpecs = linkedMapOf<String, JSONObject>()
    private val builtClients = mutableMapOf<String, FixtureClient>()
    private val delegates = mutableMapOf<String, ClientSessionDelegate>()

    init {
        given.sessionsArray().forEach { row ->
            sessionSpecs[row.getString("userId")] = JSONObject(row.toString())
        }
    }

    fun registerSession(spec: JSONObject) {
        sessionSpecs[spec.getString("userId")] = JSONObject(spec.toString())
    }

    fun setRestoreState(userId: String, restoreFails: Boolean?) {
        val spec = sessionSpecs[userId] ?: return
        if (restoreFails != null) {
            spec.put("restoreFails", restoreFails)
        }
    }

    fun updateRoomMembership(userId: String, roomId: String, membership: CurrentUserMembership, name: String?) {
        val existing = builtClients[userId]
        if (existing != null) {
            existing.updateRoomMembership(roomId, membership, name)
        }
        val spec = sessionSpecs[userId] ?: return
        val rooms = spec.optJSONArray("rooms") ?: JSONArray().also { spec.put("rooms", it) }
        var updated = false
        for (i in 0 until rooms.length()) {
            val obj = rooms.getJSONObject(i)
            if (obj.getString("roomId") == roomId) {
                obj.put("membership", membership.name)
                if (name != null) obj.put("name", name)
                updated = true
                break
            }
        }
        if (!updated) {
            rooms.put(
                JSONObject()
                    .put("roomId", roomId)
                    .put("name", name ?: roomId)
                    .put("membership", membership.name)
            )
        }
    }

    fun updateProfile(userId: String, displayName: String?, displayedStatus: DisplayedStatus?) {
        builtClients[userId]?.update(displayName, displayedStatus)
    }

    override fun build(userId: String, sessionDelegate: ClientSessionDelegate): Result<FfiClient> {
        val json = sessionSpecs[userId] ?: return Result.failure(IllegalStateException("No stored session for $userId"))
        if (json.optBoolean("restoreFails", false)) {
            return Result.failure(IllegalStateException("Could not restore $userId"))
        }
        delegates[userId] = sessionDelegate
        val client = builtClients.getOrPut(userId) { FixtureClient(userId, json) }
        return Result.success(client)
    }

    private data class RoomSpec(
        val info: RoomInfo,
        val lookupFails: Boolean,
    )

    private data class AliasSpec(
        val roomId: RoomId?,
        val fails: Boolean,
    )

    private data class DmSpec(
        val roomId: RoomId?,
        val fails: Boolean,
    )

    private inner class FixtureClient(override val userId: String, json: JSONObject) : FfiClient {
        private var profile = MatrixUser(
            userId = SessionId(userId),
            displayName = json.optStringOrNull("displayName"),
            avatarUrl = json.optStringOrNull("avatarUrl"),
            displayedStatus = json.parseDisplayedStatus(),
            rawStatus = json.parseDisplayedStatus()?.let { UserStatus(it.emoji, it.text) },
            avatarThumbnail = json.optStringOrNull("avatarThumbnail"),
        )
        private val profileListeners = mutableListOf<(MatrixUser) -> Unit>()
        private val roomsMap = linkedMapOf<String, RoomSpec>()
        private val aliasesMap = linkedMapOf<String, AliasSpec>()
        private val dmMap = linkedMapOf<String, DmSpec>()

        init {
            val roomsArr = json.optJSONArray("rooms") ?: JSONArray()
            for (i in 0 until roomsArr.length()) {
                val obj = roomsArr.getJSONObject(i)
                val rid = obj.getString("roomId")
                val rname = obj.optString("name", rid)
                val membership = CurrentUserMembership.valueOf(obj.optString("membership", "JOINED"))
                val fails = obj.optBoolean("lookupFails", false)
                roomsMap[rid] = RoomSpec(RoomInfo(RoomId(rid), rname, membership), fails)
            }
            val aliasesObj = json.optJSONObject("roomAliases")
            if (aliasesObj != null) {
                aliasesObj.keys().forEach { alias ->
                    val raw = aliasesObj.get(alias)
                    if (raw is JSONObject) {
                        aliasesMap[alias] = AliasSpec(
                            roomId = raw.optStringOrNull("roomId")?.let(::RoomId),
                            fails = raw.optBoolean("fails", false),
                        )
                    } else if (raw is String && raw.isNotEmpty()) {
                        aliasesMap[alias] = AliasSpec(RoomId(raw), false)
                    } else {
                        aliasesMap[alias] = AliasSpec(null, false)
                    }
                }
            }
            val dmObj = json.optJSONObject("dmRooms")
            if (dmObj != null) {
                dmObj.keys().forEach { targetUser ->
                    val raw = dmObj.get(targetUser)
                    if (raw is JSONObject) {
                        dmMap[targetUser] = DmSpec(
                            roomId = raw.optStringOrNull("roomId")?.let(::RoomId),
                            fails = raw.optBoolean("fails", false),
                        )
                    } else if (raw is String && raw.isNotEmpty()) {
                        dmMap[targetUser] = DmSpec(RoomId(raw), false)
                    } else {
                        dmMap[targetUser] = DmSpec(null, false)
                    }
                }
            }
        }

        override val userProfile: MatrixUser get() = profile

        override fun getRoomInfo(roomId: RoomId): Result<RoomInfo?> {
            val spec = roomsMap[roomId.value] ?: return Result.success(null)
            if (spec.lookupFails) return Result.failure(IllegalStateException("getRoomInfo failed for ${roomId.value}"))
            return Result.success(spec.info)
        }

        override fun resolveRoomAlias(roomAlias: RoomAlias): Result<ResolvedRoomAlias?> {
            val spec = aliasesMap[roomAlias.value] ?: return Result.success(null)
            if (spec.fails) return Result.failure(IllegalStateException("resolveRoomAlias failed for ${roomAlias.value}"))
            return Result.success(spec.roomId?.let { ResolvedRoomAlias(it) })
        }

        override fun findDM(userId: UserId): Result<RoomId?> {
            val spec = dmMap[userId.value] ?: return Result.success(null)
            if (spec.fails) return Result.failure(IllegalStateException("findDM failed for ${userId.value}"))
            return Result.success(spec.roomId)
        }

        override fun addProfileListener(listener: (MatrixUser) -> Unit) {
            profileListeners += listener
        }

        override fun logout(userInitiated: Boolean) {
            log.emit("logout", "sessionId" to userId)
            builtClients.remove(userId)
        }

        fun updateRoomMembership(roomId: String, membership: CurrentUserMembership, name: String?) {
            val existing = roomsMap[roomId]?.info
            val resolvedName = name ?: existing?.name ?: roomId
            roomsMap[roomId] = RoomSpec(RoomInfo(RoomId(roomId), resolvedName, membership), false)
        }

        fun update(displayName: String?, displayedStatus: DisplayedStatus?) {
            profile = profile.copy(
                displayName = displayName ?: profile.displayName,
                displayedStatus = displayedStatus,
                rawStatus = displayedStatus?.let { UserStatus(it.emoji, it.text) },
            )
            profileListeners.toList().forEach { it(profile) }
        }
    }
}
