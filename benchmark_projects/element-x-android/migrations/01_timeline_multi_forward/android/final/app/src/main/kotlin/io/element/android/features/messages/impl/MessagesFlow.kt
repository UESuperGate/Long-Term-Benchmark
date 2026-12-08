/*
 * Focused port of features/messages/impl/MessagesFlowNode.kt and features/forward/impl/ForwardMessagesNode.kt
 * (Element X Android v26.10.1): the back stack of the room screen and the forward flow it pushes.
 */
package io.element.android.features.messages.impl

import io.element.android.features.forward.impl.AsyncAction
import io.element.android.features.forward.impl.ForwardMessagesEvent
import io.element.android.features.forward.impl.ForwardMessagesPresenter
import io.element.android.features.messages.impl.timeline.Timeline
import io.element.android.features.messages.impl.timeline.TimelinePresenter
import io.element.android.features.messages.impl.timeline.TimelineSelectionOwner
import io.element.android.libraries.designsystem.AsyncIndicator
import io.element.android.libraries.designsystem.AsyncIndicatorState
import io.element.android.libraries.designsystem.SnackbarDispatcher
import io.element.android.libraries.featureflag.api.FeatureFlagService
import io.element.android.libraries.matrix.api.EventId
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.impl.room.RoomContentForwarder
import io.element.android.libraries.roomselect.RoomSelectMode
import io.element.android.libraries.roomselect.RoomSelectPresenter

/** ForwardMessagesNode: the maximum number of rooms content can be forwarded to at once. */
private const val MAX_NUMBER_OF_ROOMS = 5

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
    snackbarDispatcher: SnackbarDispatcher,
    private val asyncIndicatorState: AsyncIndicatorState,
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
        snackbarDispatcher = snackbarDispatcher,
    )

    /** The stashed room screen, which owns the selection the forward flow was started for. */
    private val timelineSelectionOwner: TimelineSelectionOwner = timelinePresenter

    val messagesPresenter = MessagesPresenter(
        timelinePresenter = timelinePresenter,
        featureFlagService = featureFlagService,
        navigator = object : MessagesNavigator {
            override fun forwardEvents(eventIds: List<EventId>) {
                backstack.addLast(NavTarget.ForwardEvent(eventIds))
                forwardFlow = createForwardFlow(eventIds)
            }
        },
    )

    var forwardFlow: ForwardFlow? = null
        private set

    val currentTarget: NavTarget get() = backstack.last()

    private fun createForwardFlow(eventIds: List<EventId>): ForwardFlow = ForwardFlow(
        eventIds = eventIds,
        roomSelectPresenter = RoomSelectPresenter(
            mode = RoomSelectMode.Forward(fromRoomId = roomId),
            maxNumberOfRooms = MAX_NUMBER_OF_ROOMS,
            client = client,
        ),
        forwardPresenter = ForwardMessagesPresenter(eventIds, timeline, forwarder),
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

    /** RoomSelectEntryPoint.Callback.onCancel: the selection is kept, so the user can pick other rooms or messages. */
    fun onCancel() {
        popForward()
    }

    fun clearForwardError() {
        forwardFlow?.forwardPresenter?.handleEvent(ForwardMessagesEvent.ClearError)
    }

    /** ForwardEntryPoint.Callback.onDone. */
    private fun onDone(roomIds: List<RoomId>) {
        val numberOfMessages = forwardFlow?.eventIds?.size ?: 0
        popForward()
        // Exit selection mode only if forwarding actually happened.
        if (roomIds.isNotEmpty()) {
            timelineSelectionOwner.exitTimelineSelection()
        }
        val singleRoomId = roomIds.singleOrNull()
        when {
            singleRoomId != null -> callback.navigateToRoom(singleRoomId)
            roomIds.isNotEmpty() -> asyncIndicatorState.enqueue(
                AsyncIndicator(textKey = "screen_room_messages_forwarded", quantity = numberOfMessages),
            )
        }
    }

    private fun popForward() {
        if (backstack.last() is NavTarget.ForwardEvent) backstack.removeLast()
        forwardFlow = null
    }
}
