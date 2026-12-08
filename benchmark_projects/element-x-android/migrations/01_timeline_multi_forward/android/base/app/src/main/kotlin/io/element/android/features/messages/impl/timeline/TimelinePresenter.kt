/*
 * Focused port of features/messages/impl/.../timeline/{TimelineEvent,TimelineState,TimelinePresenter}.kt
 * (Element X Android v26.09.4). Compose state is replaced by a plain state holder.
 */
package io.element.android.features.messages.impl.timeline

import io.element.android.libraries.featureflag.api.FeatureFlagService

sealed interface TimelineEvent {
    data object JumpToLive : TimelineEvent
}

data class TimelineState(
    val timelineItems: List<TimelineItem>,
    val isLive: Boolean,
)

class TimelinePresenter(
    private val timeline: Timeline,
    @Suppress("unused") private val featureFlagService: FeatureFlagService,
) {
    var state: TimelineState = TimelineState(timeline.items, isLive = true)
        private set

    init {
        timeline.addListener { items -> state = state.copy(timelineItems = items) }
    }

    fun handleEvent(event: TimelineEvent) {
        when (event) {
            TimelineEvent.JumpToLive -> state = state.copy(isLive = true)
        }
    }
}
