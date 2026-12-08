/*
 * Port of features/messages/impl/.../timeline/SelectionState.kt and TimelineSelectionOwner.kt (Element X Android v26.10.1).
 */
package io.element.android.features.messages.impl.timeline

import io.element.android.libraries.matrix.api.EventId

/** Maximum number of messages that can be selected at once. */
const val MAX_SELECTION_COUNT = 10

sealed interface SelectionState {
    /** Selection mode is not active. */
    data object Disabled : SelectionState

    /**
     * Selection mode is active for [action], with the given selection.
     * [selectedEventIds] can be empty: selection mode is never exited automatically, only when the user explicitly leaves it.
     */
    data class Active(
        val action: SelectionAction,
        val selectedEventIds: Set<EventId>,
    ) : SelectionState
}

/** An action which can be performed on several timeline events at once, and which selection mode can be entered for. */
enum class SelectionAction {
    Forward,
}

/** Whether [event] can be part of a selection made for this action. Each action mirrors the single event action. */
fun SelectionAction.canApplyTo(event: TimelineItem.Event): Boolean = when (this) {
    SelectionAction.Forward -> event.isRemote && event.content.canBeForwarded()
}

/** This selection without [eventIds]. Selection mode stays active even when nothing remains selected. */
fun SelectionState.deselect(eventIds: Set<EventId>): SelectionState = when (this) {
    SelectionState.Disabled -> this
    is SelectionState.Active -> copy(selectedEventIds = LinkedHashSet(selectedEventIds - eventIds))
}

/**
 * The ids of the selected events which the action cannot be applied to anymore, for instance because the message has been
 * deleted. They are meant to be given to [deselect].
 */
fun SelectionState.eventIdsToDeselect(timelineItems: List<TimelineItem>): Set<EventId> {
    val selection = this as? SelectionState.Active ?: return emptySet()
    if (selection.selectedEventIds.isEmpty()) return emptySet()
    val result = mutableSetOf<EventId>()

    fun process(event: TimelineItem.Event) {
        val eventId = event.eventId ?: return
        if (eventId in selection.selectedEventIds && !selection.action.canApplyTo(event)) {
            result.add(eventId)
        }
    }

    timelineItems.forEach { item ->
        when (item) {
            is TimelineItem.Event -> process(item)
            // A deleted message can be folded into a group of deleted messages, so look inside the groups too.
            is TimelineItem.GroupedEvents -> item.events.forEach(::process)
            is TimelineItem.Virtual -> Unit
        }
    }
    return result
}

/**
 * Implemented by the screens rendering a timeline which supports selection mode, so that their parent
 * can exit the selection mode once a flow started on their behalf, i.e. forwarding, is done.
 */
interface TimelineSelectionOwner {
    fun exitTimelineSelection()
}
