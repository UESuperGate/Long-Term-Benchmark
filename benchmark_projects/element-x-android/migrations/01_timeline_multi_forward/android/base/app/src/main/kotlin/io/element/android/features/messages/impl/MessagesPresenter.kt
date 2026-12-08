/*
 * Focused port of features/messages/impl/{MessagesEvent,MessagesNavigator,MessagesPresenter}.kt
 * (Element X Android v26.09.4): the message action list handling relevant to forwarding.
 */
package io.element.android.features.messages.impl

import io.element.android.features.messages.impl.timeline.TimelinePresenter
import io.element.android.libraries.featureflag.api.FeatureFlagService
import io.element.android.libraries.matrix.api.EventId

enum class TimelineItemAction { Forward, Copy, Reply }

sealed interface MessagesEvent {
    data class HandleAction(val action: TimelineItemAction, val eventId: EventId?) : MessagesEvent
}

interface MessagesNavigator {
    fun forwardEvent(eventId: EventId)
}

class MessagesPresenter(
    @Suppress("unused") private val timelinePresenter: TimelinePresenter,
    @Suppress("unused") private val featureFlagService: FeatureFlagService,
    private val navigator: MessagesNavigator,
) {
    fun handleEvent(event: MessagesEvent) {
        when (event) {
            is MessagesEvent.HandleAction -> handleTimelineAction(event.action, event.eventId)
        }
    }

    private fun handleTimelineAction(action: TimelineItemAction, eventId: EventId?) {
        when (action) {
            TimelineItemAction.Forward -> handleForwardAction(eventId)
            TimelineItemAction.Copy, TimelineItemAction.Reply -> Unit
        }
    }

    private fun handleForwardAction(eventId: EventId?) {
        if (eventId == null) return
        navigator.forwardEvent(eventId = eventId)
    }
}
