/*
 * Focused port of the Element X Android v26.11.0 Matrix API, permalinks, and session storage.
 */
package io.element.android.libraries.matrix.api

@JvmInline
value class SessionId(val value: String)

@JvmInline
value class RoomId(val value: String)

@JvmInline
value class RoomAlias(val value: String)

@JvmInline
value class EventId(val value: String)

@JvmInline
value class ThreadId(val value: String)

@JvmInline
value class UserId(val value: String)

fun ThreadId.asEventId(): EventId = EventId(value)

sealed interface RoomIdOrAlias {
    val identifier: String

    data class Id(val roomId: RoomId) : RoomIdOrAlias {
        override val identifier: String get() = roomId.value
    }

    data class Alias(val roomAlias: RoomAlias) : RoomIdOrAlias {
        override val identifier: String get() = roomAlias.value
    }
}

enum class CurrentUserMembership { JOINED, INVITED, LEFT }

data class RoomInfo(
    val id: RoomId,
    val name: String,
    val currentUserMembership: CurrentUserMembership = CurrentUserMembership.JOINED,
)

data class ResolvedRoomAlias(
    val roomId: RoomId,
    val servers: List<String> = emptyList(),
)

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

sealed interface PermalinkData {
    data class RoomLink(
        val roomIdOrAlias: RoomIdOrAlias,
        val eventId: EventId? = null,
        val threadId: ThreadId? = null,
        val viaParameters: List<String> = emptyList(),
    ) : PermalinkData

    data class RoomEmailInviteLink(
        val roomId: RoomId,
        val email: String,
        val signUrl: String,
        val token: String,
    ) : PermalinkData

    data class UserLink(val userId: UserId) : PermalinkData

    data class FallbackLink(val uri: String) : PermalinkData
}

interface PermalinkParser {
    fun parse(uriString: String): PermalinkData
}

interface MatrixClient {
    val sessionId: SessionId
    val userProfile: MatrixUser

    fun getRoomInfo(roomId: RoomId): Result<RoomInfo?>
    fun resolveRoomAlias(roomAlias: RoomAlias): Result<ResolvedRoomAlias?>
    fun findDM(userId: UserId): Result<RoomId?>
    fun addProfileListener(listener: (MatrixUser) -> Unit)
    fun logout(userInitiated: Boolean, ignoreSdkError: Boolean)
}

fun MatrixClient.hasJoined(roomId: RoomId): Boolean {
    return getRoomInfo(roomId).getOrNull()?.currentUserMembership == CurrentUserMembership.JOINED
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

    fun getRoomInfo(roomId: RoomId): Result<RoomInfo?>
    fun resolveRoomAlias(roomAlias: RoomAlias): Result<ResolvedRoomAlias?>
    fun findDM(userId: UserId): Result<RoomId?>
    fun addProfileListener(listener: (MatrixUser) -> Unit)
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
    avatarThumbnail = userAvatarData,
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
