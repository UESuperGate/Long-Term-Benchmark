/*
 * Focused port of features/messages/impl/.../timeline/{TimelineEvent,TimelineState,TimelinePresenter}.kt
 * (Element X Android v26.10.1). Compose state is replaced by a plain state holder.
 */
package io.element.android.features.messages.impl.timeline

import io.element.android.libraries.designsystem.SnackbarDispatcher
import io.element.android.libraries.designsystem.SnackbarMessage
import io.element.android.libraries.featureflag.api.FeatureFlagService
import io.element.android.libraries.featureflag.api.FeatureFlags
import io.element.android.libraries.matrix.api.EventId

sealed interface TimelineEvent {
    data object JumpToLive : TimelineEvent
    data class EnterSelectionMode(val action: SelectionAction, val eventId: EventId) : TimelineEvent
    data class ToggleSelection(val eventId: EventId) : TimelineEvent
    data object ExitSelectionMode : TimelineEvent
}

data class TimelineState(
    val timelineItems: List<TimelineItem>,
    val isLive: Boolean,
    val selectionState: SelectionState,
)

val TimelineState.isSelectionModeActive: Boolean
    get() = selectionState is SelectionState.Active

val TimelineState.selectedCount: Int
    get() = (selectionState as? SelectionState.Active)?.selectedEventIds?.size ?: 0

/**
 * The selected event ids, sorted from the oldest to the most recent one, as they appear in the timeline.
 * The selection itself is stored as a set, in the order the events were tapped, which is not necessarily the order they must be acted on.
 */
fun TimelineState.selectedEventIdsInTimelineOrder(): List<EventId> {
    val selectedEventIds = (selectionState as? SelectionState.Active)?.selectedEventIds ?: return emptyList()
    return timelineItems
        .filterIsInstance<TimelineItem.Event>()
        .mapNotNull { it.eventId }
        .filter { it in selectedEventIds }
        // Most recent item is first in the timeline, so reverse the result.
        .reversed()
}

class TimelinePresenter(
    private val timeline: Timeline,
    featureFlagService: FeatureFlagService,
    private val snackbarDispatcher: SnackbarDispatcher,
) : TimelineSelectionOwner {
    /**
     * Selection is held by the presenter instance, so that it survives this timeline being stashed
     * while another screen (i.e. the forward screen) is on top of it.
     */
    private var selectionState: SelectionState = SelectionState.Disabled
    private var isMultiSelectEnabled = false
    private var timelineItems: List<TimelineItem> = timeline.items
    private var isLive = true

    val state: TimelineState
        get() = TimelineState(timelineItems = timelineItems, isLive = isLive, selectionState = selectionState)

    init {
        featureFlagService.observe(FeatureFlags.MessageMultiSelect) { isEnabled ->
            isMultiSelectEnabled = isEnabled
            // When the feature flag is turned off, clear any active selection.
            if (!isEnabled) {
                exitSelectionMode()
            }
        }
        timeline.addListener { items ->
            timelineItems = items
            // Drop the selected events which the action cannot be applied to anymore, for instance because the message has been deleted.
            val eventIdsToDeselect = selectionState.eventIdsToDeselect(items)
            if (eventIdsToDeselect.isNotEmpty()) {
                selectionState = selectionState.deselect(eventIdsToDeselect)
            }
        }
    }

    /** Exit the selection mode. Can be called from outside the screen, see [TimelineSelectionOwner]. */
    fun exitSelectionMode() {
        selectionState = SelectionState.Disabled
    }

    override fun exitTimelineSelection() = exitSelectionMode()

    fun handleEvent(event: TimelineEvent) {
        when (event) {
            TimelineEvent.JumpToLive -> isLive = true
            is TimelineEvent.EnterSelectionMode -> {
                if (!isMultiSelectEnabled) return
                selectionState = SelectionState.Active(event.action, linkedSetOf(event.eventId))
            }
            is TimelineEvent.ToggleSelection -> {
                val current = selectionState as? SelectionState.Active ?: return
                val selected = current.selectedEventIds
                selectionState = when {
                    // Deselecting the last event does not exit selection mode: it is only left explicitly, as on iOS.
                    event.eventId in selected -> current.deselect(setOf(event.eventId))
                    selected.size >= MAX_SELECTION_COUNT -> {
                        snackbarDispatcher.post(SnackbarMessage("screen_room_maximum_messages_selected"))
                        current
                    }
                    else -> current.copy(selectedEventIds = LinkedHashSet(selected + event.eventId))
                }
            }
            TimelineEvent.ExitSelectionMode -> exitSelectionMode()
        }
    }
}
