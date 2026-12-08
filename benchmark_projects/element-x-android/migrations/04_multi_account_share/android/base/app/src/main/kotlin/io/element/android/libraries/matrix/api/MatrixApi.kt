/*
 * Focused port of the Element X Android v26.09.4 Matrix API and session storage used by the root flow,
 * the share flow and the room selector. The Rust SDK sits behind the Ffi* interfaces, which the benchmark
 * app binds to fixture-backed leaves.
 */
package io.element.android.libraries.matrix.api

@JvmInline
value class SessionId(val value: String)

@JvmInline
value class RoomId(val value: String)

enum class CurrentUserMembership { JOINED, INVITED, LEFT }

data class RoomInfo(
    val id: RoomId,
    val name: String,
    val currentUserMembership: CurrentUserMembership,
    val isSpace: Boolean,
)

enum class SessionVerifiedStatus { Unknown, NotVerified, Verified }

interface SessionVerificationService {
    val sessionVerifiedStatus: SessionVerifiedStatus
    fun addListener(listener: (SessionVerifiedStatus) -> Unit)
}

interface RoomListService {
    /** Every room of the session, in room list order. */
    fun roomSummaries(): List<RoomInfo>
}

interface MatrixClient {
    val sessionId: SessionId
    val roomListService: RoomListService
    val sessionVerificationService: SessionVerificationService

    /** Sends a plain text message to a joined room of this session. */
    fun sendText(roomId: RoomId, body: String): Result<Unit>
}

/** Gives access to the client of any stored session. */
interface MatrixClientProvider {
    /** The client of [sessionId] if it is already in memory. */
    fun getOrNull(sessionId: SessionId): MatrixClient?

    /** The client of [sessionId], restoring the session if it is not in memory yet. */
    fun getOrRestore(sessionId: SessionId): Result<MatrixClient>
}

// --- SDK (FFI) boundary -----------------------------------------------------------------------------------------

/** Called by the SDK client when the homeserver rejects its access token. */
interface ClientSessionDelegate {
    fun didReceiveAuthError(isSoftLogout: Boolean)
}

/** A client built by the SDK for one stored session. */
interface FfiClient {
    val userId: String
    val roomListService: RoomListService
    val sessionVerificationService: SessionVerificationService
    fun sendText(roomId: RoomId, body: String): Result<Unit>
}

interface FfiClientBuilder {
    /** Restores the stored session of [userId]. The SDK reports auth errors of that client to [sessionDelegate]. */
    fun build(userId: String, sessionDelegate: ClientSessionDelegate): Result<FfiClient>
}

// --- libraries/sessionstorage ---------------------------------------------------------------------------------

data class SessionData(
    val userId: String,
    val displayName: String?,
    val isTokenValid: Boolean,
)

interface SessionStore {
    fun getAllSessions(): List<SessionData>
    fun getSession(sessionId: String): SessionData?
    fun getLatestSession(): SessionData?
    fun setLatestSession(sessionId: String)
    fun updateData(sessionData: SessionData)
    fun removeSession(sessionId: String)

    /** Called with the stored sessions whenever they change. */
    fun addSessionsListener(listener: (List<SessionData>) -> Unit)
}
