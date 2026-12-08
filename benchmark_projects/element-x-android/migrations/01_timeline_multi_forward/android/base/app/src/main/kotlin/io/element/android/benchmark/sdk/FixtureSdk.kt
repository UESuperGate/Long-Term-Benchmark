/*
 * Fixture-backed external leaves standing in for the Matrix Rust SDK and platform services.
 * Production code only sees the interfaces from libraries/matrix/api and libraries/featureflag/api.
 * Every externally visible call is appended to the effect log.
 */
package io.element.android.benchmark.sdk

import io.element.android.features.messages.impl.timeline.TimelineItem
import io.element.android.libraries.featureflag.api.FeatureFlagService
import io.element.android.libraries.featureflag.api.FeatureFlags
import io.element.android.libraries.matrix.api.CurrentUserMembership
import io.element.android.libraries.matrix.api.EventContent
import io.element.android.libraries.matrix.api.EventId
import io.element.android.libraries.matrix.api.JoinedRoom
import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MessageContent
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomInfo
import io.element.android.libraries.matrix.api.RoomListService
import io.element.android.libraries.matrix.api.RoomTimeline
import io.element.android.libraries.matrix.api.SendTimeoutException
import org.json.JSONArray
import org.json.JSONObject

class EffectLog {
    val rows = JSONArray()
    fun emit(name: String, vararg fields: Pair<String, Any?>) {
        val row = JSONObject().put("name", name)
        fields.forEach { (k, v) -> row.put(k, v ?: JSONObject.NULL) }
        rows.put(row)
    }
}

private class FixtureRoom(private val info: JSONObject, private val log: EffectLog) : JoinedRoom {
    override val roomId = RoomId(info.getString("roomId"))
    override fun timeline(): RoomTimeline = object : RoomTimeline {
        override fun send(content: MessageContent) {
            val outcome = info.optString("send", "ok")
            log.emit("send", "roomId" to roomId.value, "body" to content.body, "result" to outcome)
            when (outcome) {
                "ok" -> Unit
                "timeout" -> throw SendTimeoutException(roomId)
                else -> throw IllegalStateException("homeserver rejected the event in ${roomId.value}")
            }
        }
    }
}

class FixtureMatrixClient(given: JSONObject, log: EffectLog) : MatrixClient {
    private val rooms = given.optJSONArray("rooms") ?: JSONArray()
    private val recent = given.optJSONArray("recentlyVisitedRoomIds") ?: JSONArray()

    override val roomListService: RoomListService = object : RoomListService {
        override fun roomSummaries(): List<RoomInfo> = (0 until rooms.length()).map { i ->
            val room = rooms.getJSONObject(i)
            RoomInfo(
                id = RoomId(room.getString("roomId")),
                name = room.optString("name", room.getString("roomId")),
                currentUserMembership = CurrentUserMembership.valueOf(room.optString("membership", "JOINED")),
                isSpace = room.optBoolean("isSpace", false),
            )
        }

        override fun roomOrNull(roomId: RoomId): JoinedRoom? = (0 until rooms.length())
            .map { rooms.getJSONObject(it) }
            .firstOrNull { it.getString("roomId") == roomId.value && it.optString("membership", "JOINED") == "JOINED" }
            ?.let { FixtureRoom(it, log) }
    }

    override fun recentlyVisitedRoomIds(): List<RoomId> = (0 until recent.length()).map { RoomId(recent.getString(it)) }
}

class FixtureFeatureFlagService(flags: JSONObject?) : FeatureFlagService {
    private val values = mutableMapOf<String, Boolean>()
    private val listeners = mutableMapOf<String, MutableList<(Boolean) -> Unit>>()

    init {
        flags?.keys()?.forEach { key -> values[key] = flags.getBoolean(key) }
    }

    override fun isFeatureEnabled(flag: FeatureFlags): Boolean = values[flag.name] ?: flag.defaultValue

    override fun observe(flag: FeatureFlags, listener: (Boolean) -> Unit) {
        listeners.getOrPut(flag.name) { mutableListOf() } += listener
        listener(isFeatureEnabled(flag))
    }

    /** A remote config or developer settings change. */
    fun set(name: String, enabled: Boolean) {
        values[name] = enabled
        listeners[name]?.toList()?.forEach { it(enabled) }
    }
}

object FixtureTimeline {
    fun parse(items: JSONArray?): List<TimelineItem> {
        if (items == null) return emptyList()
        return (0 until items.length()).map { parseItem(items.getJSONObject(it)) }
    }

    private fun parseItem(item: JSONObject): TimelineItem = when (item.getString("kind")) {
        "group" -> TimelineItem.GroupedEvents(item.getString("id"), parse(item.getJSONArray("events")).map { it as TimelineItem.Event })
        "virtual" -> TimelineItem.Virtual(item.getString("id"))
        else -> TimelineItem.Event(
            eventId = item.optString("eventId").takeIf { it.isNotEmpty() }?.let(::EventId),
            isRemote = item.optBoolean("isRemote", true),
            content = when (item.getString("kind")) {
                "text" -> EventContent.Text(item.getString("body"))
                "image" -> EventContent.Image(item.getString("filename"))
                "file" -> EventContent.File(item.getString("filename"))
                "location" -> EventContent.Location(item.getString("geoUri"), item.optBoolean("isLive", false))
                "poll" -> EventContent.Poll(item.getString("question"))
                "redacted" -> EventContent.Redacted
                "state" -> EventContent.State(item.optString("text"))
                else -> error("unknown timeline item kind ${item.getString("kind")}")
            },
        )
    }
}
