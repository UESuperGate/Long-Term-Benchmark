/*
 * Focused port of features/messages/impl/{MessagesEvent,MessagesNavigator,MessagesPresenter}.kt
 * (Element X Android v26.10.1): the message action list and selection mode confirmation.
 */
package io.element.android.features.messages.impl

import io.element.android.features.messages.impl.timeline.SelectionAction
import io.element.android.features.messages.impl.timeline.SelectionState
import io.element.android.features.messages.impl.timeline.TimelineEvent
import io.element.android.features.messages.impl.timeline.TimelinePresenter
import io.element.android.features.messages.impl.timeline.selectedEventIdsInTimelineOrder
import io.element.android.libraries.featureflag.api.FeatureFlagService
import io.element.android.libraries.featureflag.api.FeatureFlags
import io.element.android.libraries.matrix.api.EventId

enum class TimelineItemAction { Forward, Copy, Reply }

sealed interface MessagesEvent {
    data class HandleAction(val action: TimelineItemAction, val eventId: EventId?) : MessagesEvent
    data object ConfirmSelectionAction : MessagesEvent
}

interface MessagesNavigator {
    fun forwardEvents(eventIds: List<EventId>)
}

class MessagesPresenter(
    private val timelinePresenter: TimelinePresenter,
    private val featureFlagService: FeatureFlagService,
    private val navigator: MessagesNavigator,
) {
    fun handleEvent(event: MessagesEvent) {
        when (event) {
            is MessagesEvent.HandleAction -> handleTimelineAction(event.action, event.eventId)
            MessagesEvent.ConfirmSelectionAction -> {
                val timelineState = timelinePresenter.state
                val selection = timelineState.selectionState as? SelectionState.Active
                if (selection != null) {
                    when (selection.action) {
                        SelectionAction.Forward -> navigator.forwardEvents(timelineState.selectedEventIdsInTimelineOrder())
                    }
                }
            }
        }
    }

    private fun handleTimelineAction(action: TimelineItemAction, eventId: EventId?) {
        when (action) {
            TimelineItemAction.Forward -> {
                if (eventId == null) return
                if (featureFlagService.isFeatureEnabled(FeatureFlags.MessageMultiSelect)) {
                    timelinePresenter.handleEvent(TimelineEvent.EnterSelectionMode(SelectionAction.Forward, eventId))
                } else {
                    navigator.forwardEvents(listOf(eventId))
                }
            }
            TimelineItemAction.Copy, TimelineItemAction.Reply -> Unit
        }
    }
}
