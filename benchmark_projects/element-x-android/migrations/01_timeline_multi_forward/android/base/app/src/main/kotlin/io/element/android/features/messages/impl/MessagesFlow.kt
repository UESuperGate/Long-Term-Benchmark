/*
 * Focused port of features/messages/impl/MessagesFlowNode.kt and features/forward/impl/ForwardMessagesNode.kt
 * (Element X Android v26.09.4): the back stack of the room screen and the forward flow it pushes.
 */
package io.element.android.features.messages.impl

import io.element.android.features.forward.impl.AsyncAction
import io.element.android.features.forward.impl.ForwardMessagesEvent
import io.element.android.features.forward.impl.ForwardMessagesPresenter
import io.element.android.features.messages.impl.timeline.Timeline
import io.element.android.features.messages.impl.timeline.TimelinePresenter
import io.element.android.libraries.featureflag.api.FeatureFlagService
import io.element.android.libraries.matrix.api.EventId
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.impl.room.RoomContentForwarder
import io.element.android.libraries.roomselect.DEFAULT_MAX_NUMBER_OF_ROOMS
import io.element.android.libraries.roomselect.RoomSelectMode
import io.element.android.libraries.roomselect.RoomSelectPresenter

/** Navigation requests leaving the room screen. */
interface MessagesFlowCallback {
    fun navigateToRoom(roomId: RoomId)
}

/** The forward screen: a room selector on top of the forward presenter. */
class ForwardFlow(
    val eventIds: List<EventId>,
    val roomSelectPresenter: RoomSelectPresenter,
    val forwardPresenter: ForwardMessagesPresenter,
)

class MessagesFlow(
    val roomId: RoomId,
    private val timeline: Timeline,
    private val client: MatrixClient,
    featureFlagService: FeatureFlagService,
    private val callback: MessagesFlowCallback,
) {
    sealed interface NavTarget {
        data object Messages : NavTarget
        data class ForwardEvent(val eventIds: List<EventId>) : NavTarget
    }

    private val backstack = ArrayDeque<NavTarget>().apply { addLast(NavTarget.Messages) }
    private val forwarder = RoomContentForwarder(client.roomListService)

    val timelinePresenter = TimelinePresenter(
        timeline = timeline,
        featureFlagService = featureFlagService,
    )

    val messagesPresenter = MessagesPresenter(
        timelinePresenter = timelinePresenter,
        featureFlagService = featureFlagService,
        navigator = object : MessagesNavigator {
            override fun forwardEvent(eventId: EventId) {
                backstack.addLast(NavTarget.ForwardEvent(listOf(eventId)))
                forwardFlow = createForwardFlow(listOf(eventId))
            }
        },
    )

    var forwardFlow: ForwardFlow? = null
        private set

    val currentTarget: NavTarget get() = backstack.last()

    private fun createForwardFlow(eventIds: List<EventId>): ForwardFlow = ForwardFlow(
        eventIds = eventIds,
        roomSelectPresenter = RoomSelectPresenter(
            mode = RoomSelectMode.Forward,
            maxNumberOfRooms = DEFAULT_MAX_NUMBER_OF_ROOMS,
            client = client,
        ),
        forwardPresenter = ForwardMessagesPresenter(eventIds.single().value, timeline, forwarder),
    )

    /** RoomSelectEntryPoint.Callback.onRoomSelected, wired by ForwardMessagesNode. */
    fun onRoomSelected(roomIds: List<RoomId>) {
        val flow = forwardFlow ?: return
        flow.forwardPresenter.onRoomSelected(roomIds)
        // ForwardMessagesView calls onForwardSuccess once the action succeeds.
        val action = flow.forwardPresenter.state.forwardAction
        if (action is AsyncAction.Success) {
            onDone(action.data)
        }
    }

    /** RoomSelectEntryPoint.Callback.onCancel. */
    fun onCancel() {
        popForward()
    }

    fun clearForwardError() {
        forwardFlow?.forwardPresenter?.handleEvent(ForwardMessagesEvent.ClearError)
    }

    /** ForwardEntryPoint.Callback.onDone. */
    private fun onDone(roomIds: List<RoomId>) {
        popForward()
        roomIds.singleOrNull()?.let { roomId ->
            callback.navigateToRoom(roomId)
        }
    }

    private fun popForward() {
        if (backstack.last() is NavTarget.ForwardEvent) backstack.removeLast()
        forwardFlow = null
    }
}
