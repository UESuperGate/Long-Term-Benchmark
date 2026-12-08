/*
 * Focused port of the Element X Android v26.09.4 Matrix API used by notification cleanup and the home screen.
 * The Rust SDK sits behind these interfaces; the benchmark app binds them to fixture-backed leaves.
 */
package io.element.android.libraries.matrix.api

@JvmInline
value class SessionId(val value: String)

@JvmInline
value class RoomId(val value: String) {
    override fun toString() = value
}

@JvmInline
value class ThreadId(val value: String) {
    override fun toString() = value
}

@JvmInline
value class EventId(val value: String)

object MatrixPatterns {
    /** Whether [str] looks like a Matrix room id: `!opaque:server.name`. */
    fun isRoomId(str: String?): Boolean = str != null && Regex("^![^:|\\s]+:[A-Za-z0-9.\\-]+(:\\d+)?$").matches(str)
}

data class RoomInfo(
    val id: RoomId,
    val name: String,
    val numUnreadNotifications: Long,
    val numUnreadMessages: Long,
    val numUnreadMentions: Long,
)

/** A listener registration which can be removed. */
fun interface Subscription {
    fun cancel()
}

interface SyncService {
    /** Called every time the sync received a response from the server, even if it was empty. */
    fun addHeartBeatListener(listener: () -> Unit): Subscription
}

interface RoomListService {
    enum class State { Idle, Running, Error }

    fun addStateListener(listener: (State) -> Unit): Subscription
}

interface MatrixClient {
    val sessionId: SessionId
    val syncService: SyncService
    val roomListService: RoomListService

    fun getRoomInfo(roomId: RoomId): Result<RoomInfo>

    /** The total number of unread notifications across all rooms, as currently known by the client. */
    fun totalUnreadCount(): Result<Long>
}

interface MatrixClientProvider {
    /** The client of [sessionId], restoring the session if it is not in memory yet. */
    fun getOrRestore(sessionId: SessionId): Result<MatrixClient>
}

enum class MembershipChange { JOINED, LEFT, INVITATION_REJECTED, KNOCK_RETRACTED, KICKED, BANNED }

data class RoomMembershipUpdate(
    val roomId: RoomId,
    val isSpace: Boolean,
    val isUserInRoom: Boolean,
    val change: MembershipChange,
)

interface RoomMembershipObserver {
    fun addListener(listener: (RoomMembershipUpdate) -> Unit): Subscription
}
