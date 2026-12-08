/*
 * Port of libraries/matrix/impl/.../room/RoomContentForwarder.kt (Element X Android v26.09.4).
 */
package io.element.android.libraries.matrix.impl.room

import io.element.android.libraries.matrix.api.EventId
import io.element.android.libraries.matrix.api.ForwardEventException
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomListService
import io.element.android.libraries.matrix.api.isMessageKind
import io.element.android.libraries.matrix.api.toMessageContentWithoutRelation
import io.element.android.features.messages.impl.timeline.Timeline

class RoomContentForwarder(
    private val roomListService: RoomListService,
) {
    /**
     * Forwards the event with the given [eventId] from the [fromTimeline] to the given [toRoomIds].
     * @param fromTimeline the room to forward the event from
     * @param eventId the id of the event to forward
     * @param toRoomIds the ids of the rooms to forward the event to
     */
    fun forward(
        fromTimeline: Timeline,
        eventId: EventId,
        toRoomIds: List<RoomId>,
    ) {
        val content = fromTimeline.getEventContentByEventId(eventId)
            ?.takeIf { it.isMessageKind() }
            ?: throw ForwardEventException(toRoomIds)

        val targetRooms = toRoomIds.toSet().mapNotNull { roomId -> roomListService.roomOrNull(roomId) }
        val failedForwardingTo = mutableSetOf<RoomId>()
        targetRooms.forEach { targetRoom ->
            runCatching {
                targetRoom.timeline().send(content.toMessageContentWithoutRelation())
            }.onFailure {
                failedForwardingTo.add(targetRoom.roomId)
            }
        }

        if (failedForwardingTo.isNotEmpty()) {
            throw ForwardEventException(failedForwardingTo.toList())
        }
    }
}
