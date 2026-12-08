/*
 * Fixture-backed external leaves standing in for the Matrix Rust SDK (FFI clients), SessionStore,
 * FeatureFlagService, AppPreferencesStore, and DataStore preferences for announcements.
 */
package io.element.android.benchmark.sdk

import io.element.android.libraries.matrix.api.AnnouncementPreferencesStore
import io.element.android.libraries.matrix.api.AppPreferencesStore
import io.element.android.libraries.matrix.api.ClientSessionDelegate
import io.element.android.libraries.matrix.api.DisplayedStatus
import io.element.android.libraries.matrix.api.FeatureFlagService
import io.element.android.libraries.matrix.api.FeatureFlags
import io.element.android.libraries.matrix.api.FfiClient
import io.element.android.libraries.matrix.api.FfiClientBuilder
import io.element.android.libraries.matrix.api.LoggedInState
import io.element.android.libraries.matrix.api.MatrixUser
import io.element.android.libraries.matrix.api.RecoveryState
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomInfo
import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.SessionStore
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

    override fun getAllSessions(): List<SessionData> = sessions.toList()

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
        listener(sessions.toList())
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
        val snapshot = sessions.toList()
        sessionsListeners.toList().forEach { it(snapshot) }
        val state = currentLoggedInState()
        loggedInListeners.toList().forEach { it(state) }
    }
}

class FixtureFeatureFlagService(given: JSONObject) : FeatureFlagService {
    private val multiAccountEnabled = given.optBoolean("multiAccountEnabled", true)

    override fun isFeatureEnabled(flag: FeatureFlags): Boolean = when (flag) {
        FeatureFlags.MultiAccount -> multiAccountEnabled
    }
}

class FixtureAppPreferencesStore(given: JSONObject) : AppPreferencesStore {
    private var otherAccountsExpanded = given.optBoolean("isOtherAccountsSectionExpanded", true)
    private val listeners = mutableListOf<(Boolean) -> Unit>()

    override fun isOtherAccountsExpanded(): Boolean = otherAccountsExpanded

    override fun setOtherAccountsExpanded(expanded: Boolean) {
        otherAccountsExpanded = expanded
        listeners.toList().forEach { it(expanded) }
    }

    override fun addOtherAccountsExpandedListener(listener: (Boolean) -> Unit) {
        listeners += listener
    }
}

class FixtureAnnouncementPreferences(given: JSONObject) : AnnouncementPreferencesStore {
    private val statuses = mutableMapOf<String, Int>()
    private val listeners = mutableListOf<() -> Unit>()

    init {
        val obj = given.optJSONObject("announcements")
        if (obj != null) {
            obj.keys().forEach { key ->
                val ordinal = when (obj.getString(key)) {
                    "NeverShown" -> 0
                    "Show" -> 1
                    "Shown" -> 2
                    else -> 0
                }
                statuses[key] = ordinal
            }
        }
    }

    override fun getStatusOrdinal(key: String): Int? = statuses[key]

    override fun setStatusOrdinal(key: String, ordinal: Int) {
        statuses[key] = ordinal
        listeners.toList().forEach { it() }
    }

    override fun clear() {
        statuses.clear()
        listeners.toList().forEach { it() }
    }

    override fun addListener(listener: () -> Unit) {
        listeners += listener
    }
}

class FixtureSdk(given: JSONObject, private val log: EffectLog) : FfiClientBuilder {
    private val sessionSpecs = linkedMapOf<String, JSONObject>()
    private val builtClients = mutableMapOf<String, FixtureClient>()
    private val delegates = mutableMapOf<String, ClientSessionDelegate>()

    init {
        given.sessionsArray().forEach { row ->
            sessionSpecs[row.getString("userId")] = row
        }
    }

    fun registerSession(spec: JSONObject) {
        sessionSpecs[spec.getString("userId")] = spec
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

    fun updateProfile(userId: String, displayName: String?, displayedStatus: DisplayedStatus?, unreadCount: Int?) {
        builtClients[userId]?.update(displayName, displayedStatus, unreadCount)
    }

    private inner class FixtureClient(override val userId: String, json: JSONObject) : FfiClient {
        private var profile = MatrixUser(
            userId = SessionId(userId),
            displayName = json.optStringOrNull("displayName"),
            avatarUrl = json.optStringOrNull("avatarUrl"),
            displayedStatus = json.parseDisplayedStatus(),
            rawStatus = json.parseDisplayedStatus()?.let { UserStatus(it.emoji, it.text) },
            avatarThumbnail = json.optStringOrNull("avatarThumbnail"),
        )
        private var unread = json.optInt("unreadCount", 0)
        private val profileListeners = mutableListOf<(MatrixUser) -> Unit>()
        private val unreadListeners = mutableListOf<(Int) -> Unit>()

        override val userProfile: MatrixUser get() = profile
        override val recoveryState: RecoveryState =
            RecoveryState.valueOf(json.optString("recoveryState", "ENABLED"))
        override var showFullScreenIntentBanner: Boolean = json.optBoolean("showFullScreenIntentBanner", false)
            private set
        override var showBatteryOptimizationBanner: Boolean = json.optBoolean("showBatteryOptimizationBanner", false)
            private set
        override val isLastDevice: Boolean = json.optBoolean("isLastDevice", false)
        override val isBackupUploadSteady: Boolean = json.optBoolean("isBackupUploadSteady", true)

        private val roomList: List<RoomInfo> = (json.optJSONArray("rooms") ?: JSONArray()).let { arr ->
            (0 until arr.length()).map { i ->
                val obj = arr.getJSONObject(i)
                RoomInfo(RoomId(obj.getString("roomId")), obj.getString("name"))
            }
        }

        override fun rooms(): List<RoomInfo> = roomList

        override fun totalUnreadCount(): Int = unread

        override fun dismissFullScreenIntentBanner() {
            showFullScreenIntentBanner = false
        }

        override fun dismissBatteryOptimizationBanner() {
            showBatteryOptimizationBanner = false
        }

        override fun addProfileListener(listener: (MatrixUser) -> Unit) {
            profileListeners += listener
        }

        override fun addUnreadCountListener(listener: (Int) -> Unit) {
            unreadListeners += listener
        }

        override fun logout(userInitiated: Boolean) {
            log.emit("logout", "sessionId" to userId)
            builtClients.remove(userId)
        }

        fun update(displayName: String?, displayedStatus: DisplayedStatus?, unreadCount: Int?) {
            profile = profile.copy(
                displayName = displayName ?: profile.displayName,
                displayedStatus = displayedStatus,
                rawStatus = displayedStatus?.let { UserStatus(it.emoji, it.text) },
            )
            profileListeners.toList().forEach { it(profile) }
            if (unreadCount != null) {
                unread = unreadCount
                unreadListeners.toList().forEach { it(unread) }
            }
        }
    }
}
