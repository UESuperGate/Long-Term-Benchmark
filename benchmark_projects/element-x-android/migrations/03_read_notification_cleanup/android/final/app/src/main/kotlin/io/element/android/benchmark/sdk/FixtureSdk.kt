/*
 * Fixture-backed external leaves standing in for the Matrix Rust SDK and the Android notification manager.
 * Production code only sees the interfaces from libraries/matrix/api and libraries/push.
 * Every externally visible call is appended to the effect log.
 */
package io.element.android.benchmark.sdk

import io.element.android.libraries.matrix.api.MatrixClient
import io.element.android.libraries.matrix.api.MatrixClientProvider
import io.element.android.libraries.matrix.api.MembershipChange
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomInfo
import io.element.android.libraries.matrix.api.RoomListService
import io.element.android.libraries.matrix.api.RoomMembershipObserver
import io.element.android.libraries.matrix.api.RoomMembershipUpdate
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.Subscription
import io.element.android.libraries.matrix.api.SyncService
import io.element.android.libraries.push.NotificationDisplayer
import io.element.android.libraries.push.NotificationManager
import io.element.android.libraries.push.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.abs

class EffectLog {
    val rows = JSONArray()
    fun emit(name: String, vararg fields: Pair<String, Any?>) {
        val row = JSONObject().put("name", name)
        fields.forEach { (k, v) -> row.put(k, v ?: JSONObject.NULL) }
        rows.put(row)
    }
}

private class Listeners<T> {
    private val items = mutableListOf<(T) -> Unit>()
    fun add(listener: (T) -> Unit): Subscription {
        items += listener
        return Subscription { items -= listener }
    }

    fun fire(value: T) = items.toList().forEach { it(value) }
}

/** The system notification shade, seeded from the fixture. Ids follow the platform's per-session offsets. */
class FixtureNotificationManager(given: JSONObject, private val sessionId: String, private val log: EffectLog) :
    NotificationManager, NotificationDisplayer {
    private val offset = abs(sessionId.hashCode() % 100_000) * 10
    private val idsByKind = mapOf("fallback" to offset - 1, "summary" to offset, "message" to offset + 1, "event" to offset + 2, "invite" to offset + 3)
    private val shown = mutableListOf<StatusBarNotification>()

    init {
        val rows = given.optJSONArray("notifications") ?: JSONArray()
        for (i in 0 until rows.length()) {
            val row = rows.getJSONObject(i)
            val kind = row.getString("kind")
            val tag = if (row.isNull("tag")) null else row.optString("tag").takeIf { row.has("tag") }
            shown += StatusBarNotification(tag ?: if (kind == "fallback") "FALLBACK" else null, idsByKind.getValue(kind), sessionId)
        }
    }

    private fun kindOf(id: Int) = idsByKind.entries.firstOrNull { it.value == id }?.key ?: "unknown"

    override val activeNotifications: List<StatusBarNotification> get() = shown.toList()

    override fun cancelNotification(tag: String?, id: Int) {
        val removed = shown.removeAll { it.tag == tag && it.id == id }
        if (removed) log.emit("cancelNotification", "kind" to kindOf(id), "tag" to tag)
    }

    fun snapshot(): JSONArray = JSONArray(shown.map { JSONObject().put("kind", kindOf(it.id)).put("tag", it.tag ?: JSONObject.NULL) })
}

class FixtureMatrixClient(given: JSONObject) : MatrixClient, MatrixClientProvider {
    override val sessionId = SessionId(given.optString("sessionId", "@me:example.org"))
    private val rooms = mutableMapOf<String, RoomInfo>()
    private var totalUnread: Any = given.opt("totalUnreadCount") ?: 0
    private var restoreFailures = given.optInt("clientRestoreFailures", 0)
    private val heartBeat = Listeners<Unit>()
    private val roomListState = Listeners<RoomListService.State>()
    private val membership = Listeners<RoomMembershipUpdate>()

    init {
        applyRooms(given.optJSONArray("rooms"))
    }

    private fun applyRooms(rows: JSONArray?) {
        if (rows == null) return
        for (i in 0 until rows.length()) {
            val row = rows.getJSONObject(i)
            val unread = row.optJSONObject("unread") ?: JSONObject()
            rooms[row.getString("roomId")] = RoomInfo(
                RoomId(row.getString("roomId")), row.optString("name"),
                unread.optLong("notifications"), unread.optLong("messages"), unread.optLong("mentions"),
            )
        }
    }

    /** A sync response arrived: apply the room updates it carried, then notify heartbeat listeners. */
    fun receiveSyncResponse(event: JSONObject) {
        applyRooms(event.optJSONArray("rooms"))
        if (event.has("totalUnreadCount")) totalUnread = event.get("totalUnreadCount")
        heartBeat.fire(Unit)
    }

    fun setRoomListState(state: RoomListService.State) = roomListState.fire(state)

    fun receiveMembershipUpdate(event: JSONObject) = membership.fire(
        RoomMembershipUpdate(RoomId(event.getString("roomId")), event.optBoolean("isSpace"), event.optBoolean("isUserInRoom"),
            MembershipChange.valueOf(event.getString("change")))
    )

    override val syncService = object : SyncService {
        override fun addHeartBeatListener(listener: () -> Unit) = heartBeat.add { listener() }
    }

    override val roomListService = object : RoomListService {
        override fun addStateListener(listener: (RoomListService.State) -> Unit) = roomListState.add(listener)
    }

    val roomMembershipObserver = object : RoomMembershipObserver {
        override fun addListener(listener: (RoomMembershipUpdate) -> Unit) = membership.add(listener)
    }

    override fun getRoomInfo(roomId: RoomId): Result<RoomInfo> =
        rooms[roomId.value]?.let { Result.success(it) } ?: Result.failure(NoSuchElementException("Unknown room $roomId"))

    override fun totalUnreadCount(): Result<Long> = when (val value = totalUnread) {
        is Number -> Result.success(value.toLong())
        else -> Result.failure(IllegalStateException("unread count unavailable"))
    }

    override fun getOrRestore(sessionId: SessionId): Result<MatrixClient> {
        if (sessionId != this.sessionId) return Result.failure(IllegalArgumentException("Unknown session"))
        if (restoreFailures > 0) {
            restoreFailures--
            return Result.failure(IllegalStateException("Session restoration failed"))
        }
        return Result.success(this)
    }
}
