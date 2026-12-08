/*
 * Focused port of Element X Android v26.09.4 Matrix API types used by timeline forwarding.
 * The Rust SDK sits behind these interfaces; the benchmark app binds them to fixture-backed leaves.
 */
package io.element.android.libraries.matrix.api

@JvmInline
value class EventId(val value: String)

@JvmInline
value class RoomId(val value: String)

enum class CurrentUserMembership { JOINED, INVITED, LEFT }

data class RoomInfo(
    val id: RoomId,
    val name: String,
    val currentUserMembership: CurrentUserMembership,
    val isSpace: Boolean,
)

/** Content of a message-like event, as the SDK exposes it. */
sealed interface EventContent {
    data class Text(val body: String) : EventContent
    data class Image(val filename: String) : EventContent
    data class File(val filename: String) : EventContent
    data class Location(val geoUri: String, val isLive: Boolean) : EventContent
    data class Poll(val question: String) : EventContent
    data object Redacted : EventContent
    data class State(val text: String) : EventContent
}

/** A message-like event whose kind is a plain message (text or media), i.e. what can be re-sent elsewhere. */
fun EventContent.isMessageKind(): Boolean = when (this) {
    is EventContent.Text, is EventContent.Image, is EventContent.File, is EventContent.Location -> true
    is EventContent.Poll, EventContent.Redacted, is EventContent.State -> false
}

/** Content sent to a room, without any relation to the original event. */
data class MessageContent(val body: String)

fun EventContent.toMessageContentWithoutRelation(): MessageContent = when (this) {
    is EventContent.Text -> MessageContent(body)
    is EventContent.Image -> MessageContent("image:$filename")
    is EventContent.File -> MessageContent("file:$filename")
    is EventContent.Location -> MessageContent("location:$geoUri")
    else -> error("$this is not a message")
}

class ForwardEventException(val roomIds: List<RoomId>) : Exception() {
    override val message: String = "Failed to deliver event to ${roomIds.map { it.value }} rooms"
}

class SendTimeoutException(roomId: RoomId) : Exception("Timed out sending to ${roomId.value}")

/** Timeline of a joined room, which messages can be sent through. */
interface RoomTimeline {
    /** Sends [content]. Throws when the homeserver rejects it or it times out. */
    fun send(content: MessageContent)
}

interface JoinedRoom {
    val roomId: RoomId
    fun timeline(): RoomTimeline
}

interface RoomListService {
    /** Every room known to the session, in room list order. */
    fun roomSummaries(): List<RoomInfo>

    fun roomOrNull(roomId: RoomId): JoinedRoom?
}

interface MatrixClient {
    val roomListService: RoomListService

    /** The ids of the most recently visited rooms, most recent first. */
    fun recentlyVisitedRoomIds(): List<RoomId>
}
