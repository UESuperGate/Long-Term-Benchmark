/*
 * Port of the timeline item model and active timeline of features/messages/impl (Element X Android v26.09.4).
 */
package io.element.android.features.messages.impl.timeline

import io.element.android.libraries.matrix.api.EventContent
import io.element.android.libraries.matrix.api.EventId

sealed interface TimelineItem {
    val identifier: String

    data class Event(
        val eventId: EventId?,
        /** False for a local echo which has not been sent yet. */
        val isRemote: Boolean,
        val content: EventContent,
    ) : TimelineItem {
        override val identifier: String = eventId?.value ?: "local-${content.hashCode()}"
    }

    /** Consecutive state or deleted events folded into a single row. */
    data class GroupedEvents(
        val id: String,
        val events: List<Event>,
    ) : TimelineItem {
        override val identifier: String = id
    }

    /** Day separators, read markers, ... */
    data class Virtual(val id: String) : TimelineItem {
        override val identifier: String = id
    }
}

/** Mirrors TimelineItemEventContent.canBeForwarded(). */
fun EventContent.canBeForwarded(): Boolean = when (this) {
    is EventContent.Text, is EventContent.Image, is EventContent.File -> true
    // Live location shares can't be forwarded, the SDK rejects them.
    is EventContent.Location -> !isLive
    is EventContent.Poll, EventContent.Redacted, is EventContent.State -> false
}

/**
 * The live timeline of the current room. Items are ordered from the most recent one to the oldest one,
 * as the timeline renders them.
 */
class Timeline(items: List<TimelineItem>) {
    var items: List<TimelineItem> = items
        private set

    private val listeners = mutableListOf<(List<TimelineItem>) -> Unit>()

    fun addListener(listener: (List<TimelineItem>) -> Unit) {
        listeners += listener
    }

    /** Called by the SDK when the timeline changes, for instance when a message is redacted. */
    fun update(newItems: List<TimelineItem>) {
        items = newItems
        listeners.toList().forEach { it(newItems) }
    }

    fun getEventContentByEventId(eventId: EventId): EventContent? {
        items.forEach { item ->
            when (item) {
                is TimelineItem.Event -> if (item.eventId == eventId) return item.content
                is TimelineItem.GroupedEvents -> item.events.firstOrNull { it.eventId == eventId }?.let { return it.content }
                is TimelineItem.Virtual -> Unit
            }
        }
        return null
    }
}
