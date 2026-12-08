/*
 * Focused port of the Element X Android Matrix API, preferences, feature flags, and session storage
 * used by announcements, home, login, preferences, logout, and identity confirmation.
 * External leaves sit behind Ffi* and Fixture* boundaries in benchmark/sdk.
 */
package io.element.android.libraries.matrix.api

@JvmInline
value class SessionId(val value: String)

@JvmInline
value class RoomId(val value: String)

enum class RecoveryState { UNKNOWN, WAITING_FOR_SYNC, DISABLED, INCOMPLETE, ENABLED }

data class UserStatus(
    val emoji: String? = null,
    val text: String? = null,
)

data class DisplayedStatus(
    val type: String,
    val emoji: String? = null,
    val text: String? = null,
)

data class MatrixUser(
    val userId: SessionId,
    val displayName: String? = null,
    val avatarUrl: String? = null,
    val displayedStatus: DisplayedStatus? = null,
    val rawStatus: UserStatus? = null,
    val avatarThumbnail: String? = null,
)

data class RoomInfo(
    val id: RoomId,
    val name: String,
)

interface MatrixClient {
    val sessionId: SessionId
    val userProfile: MatrixUser
    val recoveryState: RecoveryState
    val showFullScreenIntentBanner: Boolean
    val showBatteryOptimizationBanner: Boolean
    val isLastDevice: Boolean
    val isBackupUploadSteady: Boolean

    fun rooms(): List<RoomInfo>
    fun totalUnreadCount(): Result<Long>
    fun dismissFullScreenIntentBanner()
    fun dismissBatteryOptimizationBanner()
    fun addProfileListener(listener: (MatrixUser) -> Unit)
    fun addUnreadCountListener(listener: (Int) -> Unit)
    fun logout(userInitiated: Boolean, ignoreSdkError: Boolean)
}

interface MatrixClientProvider {
    fun getOrNull(sessionId: SessionId): MatrixClient?
    fun getOrRestore(sessionId: SessionId): Result<MatrixClient>
}

// --- SDK (FFI) boundary -----------------------------------------------------------------------------------------

interface ClientSessionDelegate {
    fun didReceiveAuthError(isSoftLogout: Boolean)
}

interface FfiClient {
    val userId: String
    val userProfile: MatrixUser
    val recoveryState: RecoveryState
    val showFullScreenIntentBanner: Boolean
    val showBatteryOptimizationBanner: Boolean
    val isLastDevice: Boolean
    val isBackupUploadSteady: Boolean

    fun rooms(): List<RoomInfo>
    fun totalUnreadCount(): Int
    fun dismissFullScreenIntentBanner()
    fun dismissBatteryOptimizationBanner()
    fun addProfileListener(listener: (MatrixUser) -> Unit)
    fun addUnreadCountListener(listener: (Int) -> Unit)
    fun logout(userInitiated: Boolean)
}

interface FfiClientBuilder {
    fun build(userId: String, sessionDelegate: ClientSessionDelegate): Result<FfiClient>
}

// --- libraries/sessionstorage ---------------------------------------------------------------------------------

data class SessionData(
    val userId: String,
    val displayName: String? = null,
    val avatarUrl: String? = null,
    val userAvatarData: String? = null,
    val position: Long = 0L,
    val lastUsageIndex: Long = 0L,
    val isTokenValid: Boolean = true,
)

fun SessionData.toMatrixUser(): MatrixUser = MatrixUser(
    userId = SessionId(userId),
    displayName = displayName,
    avatarUrl = avatarUrl,
)

sealed interface LoggedInState {
    data object NotLoggedIn : LoggedInState
    data class LoggedIn(val sessionId: String, val isTokenValid: Boolean) : LoggedInState
}

interface SessionStore {
    fun getAllSessions(): List<SessionData>
    fun getSession(sessionId: String): SessionData?
    fun getLatestSession(): SessionData?
    fun setLatestSession(sessionId: String)
    fun addSession(sessionData: SessionData)
    fun updateData(sessionData: SessionData)
    fun removeSession(sessionId: String)
    fun addSessionsListener(listener: (List<SessionData>) -> Unit)
    fun addLoggedInStateListener(listener: (LoggedInState) -> Unit)
}

// --- libraries/featureflag & preferences -----------------------------------------------------------------------

enum class FeatureFlags(val key: String) {
    MultiAccount("feature.multi_account"),
}

interface FeatureFlagService {
    fun isFeatureEnabled(flag: FeatureFlags): Boolean
}

interface AppPreferencesStore {
    fun isOtherAccountsExpanded(): Boolean
    fun setOtherAccountsExpanded(expanded: Boolean)
    fun addOtherAccountsExpandedListener(listener: (Boolean) -> Unit)
}

interface AnnouncementPreferencesStore {
    fun getStatusOrdinal(key: String): Int?
    fun setStatusOrdinal(key: String, ordinal: Int)
    fun clear()
    fun addListener(listener: () -> Unit)
}
