/*
 * Page owner of the room screen: the production entry point that wires the timeline, the forward
 * flow and the room selector to the session leaves, renders their state for MainActivity, and is the
 * public observation surface described in the integration contract.
 */
package io.element.android.benchmark

import android.content.Context
import io.element.android.benchmark.sdk.EffectLog
import io.element.android.benchmark.sdk.FixtureFeatureFlagService
import io.element.android.benchmark.sdk.FixtureMatrixClient
import io.element.android.benchmark.sdk.FixtureTimeline
import io.element.android.features.forward.impl.AsyncAction
import io.element.android.features.messages.impl.MessagesFlow
import io.element.android.features.messages.impl.MessagesFlowCallback
import io.element.android.features.messages.impl.timeline.SelectionState
import io.element.android.features.messages.impl.timeline.Timeline
import io.element.android.features.messages.impl.timeline.TimelineEvent
import io.element.android.features.messages.impl.timeline.TimelineItem
import io.element.android.features.messages.impl.timeline.canBeForwarded
import io.element.android.features.messages.impl.timeline.selectedCount
import io.element.android.features.messages.impl.MessagesEvent
import io.element.android.features.messages.impl.TimelineItemAction
import io.element.android.libraries.designsystem.AsyncIndicator
import io.element.android.libraries.designsystem.AsyncIndicatorState
import io.element.android.libraries.designsystem.SnackbarDispatcher
import io.element.android.libraries.designsystem.SnackbarMessage
import io.element.android.libraries.matrix.api.EventContent
import io.element.android.libraries.matrix.api.EventId
import io.element.android.libraries.matrix.api.ForwardEventException
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.roomselect.RoomSelectEvent
import io.element.android.libraries.roomselect.SearchBarResultState
import org.json.JSONArray
import org.json.JSONObject

class ForwardFeatureOwner(@Suppress("unused") private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()
    private lateinit var timeline: Timeline
    private lateinit var flags: FixtureFeatureFlagService
    private lateinit var flow: MessagesFlow

    /** Session-wide UI feedback hosts, rendered by MainActivity. */
    val snackbarDispatcher = object : SnackbarDispatcher {
        override fun post(message: SnackbarMessage) {
            log.emit("snackbar", "message" to message.messageKey)
        }
    }
    val asyncIndicatorState = object : AsyncIndicatorState {
        override fun enqueue(indicator: AsyncIndicator) {
            log.emit("asyncIndicator", "text" to indicator.textKey, "quantity" to indicator.quantity)
        }
    }

    fun mount(given: JSONObject) {
        trace += "ForwardFeatureOwner.mount"
        timeline = Timeline(FixtureTimeline.parse(given.optJSONArray("timeline")))
        flags = FixtureFeatureFlagService(given.optJSONObject("featureFlags"))
        flow = MessagesFlow(
            roomId = RoomId(given.getString("currentRoomId")),
            timeline = timeline,
            client = FixtureMatrixClient(given, log),
            featureFlagService = flags,
            snackbarDispatcher = snackbarDispatcher,
            asyncIndicatorState = asyncIndicatorState,
            callback = object : MessagesFlowCallback {
                override fun navigateToRoom(roomId: RoomId) {
                    log.emit("navigateToRoom", "roomId" to roomId.value)
                }
            },
        )
    }

    fun dispatch(event: JSONObject) {
        val name = event.getString("name")
        trace += "ForwardFeatureOwner.$name"
        when (name) {
            "messageActionForward" -> flow.messagesPresenter.handleEvent(
                MessagesEvent.HandleAction(TimelineItemAction.Forward, EventId(event.getString("eventId"))),
            )
            "toggleSelection" -> flow.timelinePresenter.handleEvent(TimelineEvent.ToggleSelection(EventId(event.getString("eventId"))))
            "exitSelectionMode" -> flow.timelinePresenter.handleEvent(TimelineEvent.ExitSelectionMode)
            "confirmSelectionAction" -> flow.messagesPresenter.handleEvent(MessagesEvent.ConfirmSelectionAction)
            "timelineUpdated" -> timeline.update(FixtureTimeline.parse(event.getJSONArray("timeline")))
            "featureFlagChanged" -> flags.set(event.getString("flag"), event.getBoolean("enabled"))
            "roomSelectToggleRoom" -> roomSelect().handleEvent(RoomSelectEvent.ToggleSelectedRoom(RoomId(event.getString("roomId"))))
            "roomSelectSearch" -> roomSelect().handleEvent(RoomSelectEvent.UpdateQuery(event.getString("query")))
            "roomSelectConfirm" -> flow.onRoomSelected(roomSelect().state.selectedRooms.map { it.roomId })
            "roomSelectCancel" -> flow.onCancel()
            "clearForwardError" -> flow.clearForwardError()
            else -> throw IllegalArgumentException("Unsupported room screen event: $name")
        }
    }

    private fun roomSelect() = flow.forwardFlow?.roomSelectPresenter ?: error("the forward screen is not displayed")

    fun snapshot(): JSONObject {
        val timelineState = flow.timelinePresenter.state
        val result = JSONObject()
            .put("screen", if (flow.currentTarget is MessagesFlow.NavTarget.ForwardEvent) "forward" else "messages")
            .put("currentRoomId", flow.roomId.value)
            .put("timeline", JSONObject()
                .put("itemCount", timelineState.timelineItems.size)
                .put("items", timelineItemsJson(timelineState.timelineItems))
                .put("selection", selectionJson(timelineState.selectionState))
                .put("selectedCount", timelineState.selectedCount))
        val forward = flow.forwardFlow
        if (forward == null) {
            result.put("forward", JSONObject.NULL)
        } else {
            val select = forward.roomSelectPresenter.state
            val roomNames = JSONObject()
            select.suggestions.forEach { roomNames.put(it.roomId.value, it.name) }
            select.selectedRooms.forEach { roomNames.put(it.roomId.value, it.name) }
            val resultJson = when (val r = select.resultState) {
                SearchBarResultState.Initial -> JSONObject().put("type", "Initial")
                SearchBarResultState.NoResultsFound -> JSONObject().put("type", "NoResultsFound")
                is SearchBarResultState.Results -> {
                    r.results.forEach { roomNames.put(it.roomId.value, it.name) }
                    JSONObject().put("type", "Results").put("roomIds", JSONArray(r.results.map { it.roomId.value }))
                }
            }
            result.put("forward", JSONObject()
                .put("eventIds", JSONArray(forward.eventIds.map { it.value }))
                .put("roomSelect", JSONObject()
                    .put("maxNumberOfRooms", select.maxNumberOfRooms)
                    .put("canSelectMoreRooms", select.canSelectMoreRooms)
                    .put("selectedRoomIds", JSONArray(select.selectedRooms.map { it.roomId.value }))
                    .put("suggestionRoomIds", JSONArray(select.suggestions.map { it.roomId.value }))
                    .put("roomNames", roomNames)
                    .put("query", select.searchQuery)
                    .put("result", resultJson))
                .put("action", actionJson(forward.forwardPresenter.state.forwardAction)))
        }
        return result
    }

    private fun timelineItemsJson(items: List<TimelineItem>): JSONArray {
        val array = JSONArray()
        items.forEach { item ->
            val row = JSONObject().put("identifier", item.identifier)
            when (item) {
                is TimelineItem.Event -> {
                    row.put("kind", "event")
                        .put("eventId", item.eventId?.value ?: JSONObject.NULL)
                        .put("canBeForwarded", item.content.canBeForwarded())
                        .put("label", eventLabel(item.content))
                }
                is TimelineItem.GroupedEvents -> {
                    row.put("kind", "group")
                        .put("eventId", JSONObject.NULL)
                        .put("canBeForwarded", false)
                        .put("label", "Group (${item.events.size} events)")
                }
                is TimelineItem.Virtual -> {
                    row.put("kind", "virtual")
                        .put("eventId", JSONObject.NULL)
                        .put("canBeForwarded", false)
                        .put("label", item.id)
                }
            }
            array.put(row)
        }
        return array
    }

    private fun eventLabel(content: EventContent): String = when (content) {
        is EventContent.Text -> content.body
        is EventContent.Image -> "[image] ${content.filename}"
        is EventContent.File -> "[file] ${content.filename}"
        is EventContent.Location -> "[location] ${content.geoUri}"
        is EventContent.Poll -> "[poll] ${content.question}"
        EventContent.Redacted -> "[deleted]"
        is EventContent.State -> content.text
    }

    private fun selectionJson(selection: SelectionState): JSONObject = when (selection) {
        SelectionState.Disabled -> JSONObject().put("mode", "disabled")
        is SelectionState.Active -> JSONObject()
            .put("mode", "active")
            .put("action", selection.action.name)
            .put("selectedEventIds", JSONArray(selection.selectedEventIds.map { it.value }))
    }

    private fun actionJson(action: AsyncAction<List<RoomId>>): JSONObject = when (action) {
        AsyncAction.Uninitialized -> JSONObject().put("status", "uninitialized")
        AsyncAction.Loading -> JSONObject().put("status", "loading")
        is AsyncAction.Success -> JSONObject().put("status", "success").put("roomIds", JSONArray(action.data.map { it.value }))
        is AsyncAction.Failure -> JSONObject().put("status", "failure")
            .put("failedRoomIds", JSONArray((action.error as? ForwardEventException)?.roomIds?.map { it.value } ?: emptyList<String>()))
    }

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)
}
