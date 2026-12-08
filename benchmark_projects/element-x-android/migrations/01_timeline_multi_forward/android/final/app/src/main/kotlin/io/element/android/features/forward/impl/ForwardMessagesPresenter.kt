/*
 * Port of features/forward/impl/{ForwardMessagesPresenter,ForwardMessagesState,ForwardMessagesEvent}.kt
 * and libraries/architecture AsyncAction (Element X Android v26.10.1).
 */
package io.element.android.features.forward.impl

import io.element.android.features.messages.impl.timeline.Timeline
import io.element.android.libraries.matrix.api.EventId
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.impl.room.RoomContentForwarder

sealed interface AsyncAction<out T> {
    data object Uninitialized : AsyncAction<Nothing>
    data object Loading : AsyncAction<Nothing>
    data class Failure(val error: Throwable) : AsyncAction<Nothing>
    data class Success<T>(val data: T) : AsyncAction<T>
}

sealed interface ForwardMessagesEvent {
    data object ClearError : ForwardMessagesEvent
}

data class ForwardMessagesState(
    val forwardAction: AsyncAction<List<RoomId>>,
)

class ForwardMessagesPresenter(
    private val eventIds: List<EventId>,
    private val timeline: Timeline,
    private val forwarder: RoomContentForwarder,
) {
    private var forwardingActionState: AsyncAction<List<RoomId>> = AsyncAction.Uninitialized

    val state: ForwardMessagesState
        get() = ForwardMessagesState(forwardAction = forwardingActionState)

    fun onRoomSelected(roomIds: List<RoomId>) {
        forwardEvents(eventIds, roomIds)
    }

    fun handleEvent(event: ForwardMessagesEvent) {
        when (event) {
            ForwardMessagesEvent.ClearError -> forwardingActionState = AsyncAction.Uninitialized
        }
    }

    private fun forwardEvents(eventIds: List<EventId>, roomIds: List<RoomId>) {
        forwardingActionState = AsyncAction.Loading
        forwardingActionState = runCatching {
            forwarder.forward(timeline, eventIds, roomIds)
            roomIds
        }.fold(
            onSuccess = { AsyncAction.Success(it) },
            onFailure = { AsyncAction.Failure(it) },
        )
    }
}
