/*
 * Port of libraries/matrix/impl/.../room/RoomContentForwarder.kt (Element X Android v26.10.1).
 */
package io.element.android.libraries.matrix.impl.room

import io.element.android.features.messages.impl.timeline.Timeline
import io.element.android.libraries.matrix.api.EventId
import io.element.android.libraries.matrix.api.ForwardEventException
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomListService
import io.element.android.libraries.matrix.api.isMessageKind
import io.element.android.libraries.matrix.api.toMessageContentWithoutRelation

class RoomContentForwarder(
    private val roomListService: RoomListService,
) {
    /**
     * Forwards the events with the given [eventIds] from the [fromTimeline] to the given [toRoomIds].
     * The events are sent to each room in the order they are provided in [eventIds], it is up to the caller to sort them.
     * @param fromTimeline the room to forward the events from
     * @param eventIds the ids of the events to forward, in the order they must be sent
     * @param toRoomIds the ids of the rooms to forward the events to
     */
    fun forward(
        fromTimeline: Timeline,
        eventIds: List<EventId>,
        toRoomIds: List<RoomId>,
    ) {
        val contents = eventIds.map { eventId ->
            val content = fromTimeline.getEventContentByEventId(eventId)
                ?.takeIf { it.isMessageKind() }
                ?: throw ForwardEventException(toRoomIds)
            content.toMessageContentWithoutRelation()
        }
        val targetRooms = toRoomIds.toSet().mapNotNull { roomId -> roomListService.roomOrNull(roomId) }
        val failedForwardingTo = mutableSetOf<RoomId>()
        targetRooms.forEach { targetRoom ->
            runCatching {
                val timeline = targetRoom.timeline()
                // Send the contents sequentially, so that they are received in the same order
                contents.forEach { content ->
                    timeline.send(content)
                }
            }.onFailure {
                failedForwardingTo.add(targetRoom.roomId)
            }
        }

        if (failedForwardingTo.isNotEmpty()) {
            throw ForwardEventException(failedForwardingTo.toList())
        }
    }
}
