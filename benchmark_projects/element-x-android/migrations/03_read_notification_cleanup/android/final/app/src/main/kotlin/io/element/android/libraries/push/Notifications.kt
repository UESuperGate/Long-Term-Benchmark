/*
 * Focused port of libraries/push/{api,impl} notification bookkeeping (Element X Android v26.10.0):
 * NotificationIdProvider, NotificationCreator tags, ActiveNotificationsProvider, NotificationCleaner and the
 * clearing part of DefaultNotificationDrawerManager. Rendering of new notifications is out of scope.
 */
package io.element.android.libraries.push

import io.element.android.libraries.matrix.api.EventId
import io.element.android.libraries.matrix.api.MatrixClientProvider
import io.element.android.libraries.matrix.api.MatrixPatterns
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.ThreadId
import kotlin.math.abs

/** A notification displayed in the status bar, as reported by the system. */
data class StatusBarNotification(val tag: String?, val id: Int, val group: String)

/** The system notification manager. */
interface NotificationManager {
    val activeNotifications: List<StatusBarNotification>
}

interface NotificationDisplayer {
    fun cancelNotification(tag: String?, id: Int)
}

object NotificationIdProvider {
    fun getSummaryNotificationId(sessionId: SessionId): Int = getOffset(sessionId) + SUMMARY_NOTIFICATION_ID
    fun getRoomMessagesNotificationId(sessionId: SessionId): Int = getOffset(sessionId) + ROOM_MESSAGES_NOTIFICATION_ID
    fun getRoomEventNotificationId(sessionId: SessionId): Int = getOffset(sessionId) + ROOM_EVENT_NOTIFICATION_ID
    fun getRoomInvitationNotificationId(sessionId: SessionId): Int = getOffset(sessionId) + ROOM_INVITATION_NOTIFICATION_ID
    fun getFallbackNotificationId(sessionId: SessionId): Int = getOffset(sessionId) + FALLBACK_NOTIFICATION_ID

    private fun getOffset(sessionId: SessionId): Int {
        // Compute a int from a string with a low risk of collision.
        return abs(sessionId.value.hashCode() % 100_000) * 10
    }

    private const val FALLBACK_NOTIFICATION_ID = -1
    private const val SUMMARY_NOTIFICATION_ID = 0
    private const val ROOM_MESSAGES_NOTIFICATION_ID = 1
    private const val ROOM_EVENT_NOTIFICATION_ID = 2
    private const val ROOM_INVITATION_NOTIFICATION_ID = 3
}

object NotificationCreator {
    const val FALLBACK_NOTIFICATION_TAG = "FALLBACK"

    fun messageTag(roomId: RoomId, threadId: ThreadId?): String = buildString {
        append(roomId)
        threadId?.let {
            append(SEPARATOR)
            append(it)
        }
    }

    /**
     * Extracts the [RoomId] from a message notification [tag] created by [messageTag].
     * Returns null if the tag does not start with a valid room id.
     */
    fun getMessageNotificationRoomId(tag: String): RoomId? {
        return tag.substringBefore(SEPARATOR)
            .takeIf(MatrixPatterns::isRoomId)
            ?.let(::RoomId)
    }

    private const val SEPARATOR = "|"
}

interface ActiveNotificationsProvider {
    fun getNotificationsForSession(sessionId: SessionId): List<StatusBarNotification>
    fun getMembershipNotificationForRoom(sessionId: SessionId, roomId: RoomId): List<StatusBarNotification>
    fun getSummaryNotification(sessionId: SessionId): StatusBarNotification?
    fun count(sessionId: SessionId): Int
}

class DefaultActiveNotificationsProvider(
    private val notificationManager: NotificationManager,
) : ActiveNotificationsProvider {
    override fun getNotificationsForSession(sessionId: SessionId): List<StatusBarNotification> =
        runCatching { notificationManager.activeNotifications }.getOrElse { emptyList() }
            .filter { it.group == sessionId.value }

    override fun getMembershipNotificationForRoom(sessionId: SessionId, roomId: RoomId): List<StatusBarNotification> {
        val notificationId = NotificationIdProvider.getRoomInvitationNotificationId(sessionId)
        return getNotificationsForSession(sessionId).filter { it.id == notificationId && it.tag == roomId.value }
    }

    override fun getSummaryNotification(sessionId: SessionId): StatusBarNotification? {
        val summaryId = NotificationIdProvider.getSummaryNotificationId(sessionId)
        return getNotificationsForSession(sessionId).find { it.id == summaryId }
    }

    override fun count(sessionId: SessionId): Int = getNotificationsForSession(sessionId).size
}

interface NotificationCleaner {
    fun clearAllMessagesEvents(sessionId: SessionId)
    fun clearMessagesForRoom(sessionId: SessionId, roomId: RoomId)
    fun clearMessagesForThread(sessionId: SessionId, roomId: RoomId, threadId: ThreadId)
    fun clearEvent(sessionId: SessionId, eventId: EventId)
    fun clearMembershipNotificationForRoom(sessionId: SessionId, roomId: RoomId)

    /**
     * Dismisses the notifications of every read room.
     *
     * @param sessionId the session whose notifications should be dismissed.
     */
    fun clearReadRoomsNotifications(sessionId: SessionId)
}

/** Where the user currently is in the app. */
sealed interface NavigationState {
    data object Root : NavigationState
    data class Session(val sessionId: SessionId) : NavigationState
    data class Room(val sessionId: SessionId, val roomId: RoomId) : NavigationState
    data class Thread(val sessionId: SessionId, val roomId: RoomId, val threadId: ThreadId) : NavigationState
}

class DefaultNotificationDrawerManager(
    private val notificationDisplayer: NotificationDisplayer,
    private val matrixClientProvider: MatrixClientProvider,
    private val activeNotificationsProvider: ActiveNotificationsProvider,
) : NotificationCleaner {
    fun onAppNavigationStateChange(navigationState: NavigationState) {
        when (navigationState) {
            NavigationState.Root -> Unit
            is NavigationState.Session -> clearFallbackForSession(navigationState.sessionId)
            // Cleanup notification for current room
            is NavigationState.Room -> clearMessagesForRoom(navigationState.sessionId, navigationState.roomId)
            is NavigationState.Thread -> clearMessagesForThread(navigationState.sessionId, navigationState.roomId, navigationState.threadId)
        }
    }

    override fun clearAllMessagesEvents(sessionId: SessionId) {
        notificationDisplayer.cancelNotification(null, NotificationIdProvider.getRoomMessagesNotificationId(sessionId))
        clearSummaryNotificationIfNeeded(sessionId)
    }

    /** Clear all notifications related to the session. */
    fun clearAllEvents(sessionId: SessionId) {
        activeNotificationsProvider.getNotificationsForSession(sessionId)
            .forEach { notificationDisplayer.cancelNotification(it.tag, it.id) }
    }

    fun clearFallbackForSession(sessionId: SessionId) {
        notificationDisplayer.cancelNotification(
            NotificationCreator.FALLBACK_NOTIFICATION_TAG,
            NotificationIdProvider.getFallbackNotificationId(sessionId),
        )
        clearSummaryNotificationIfNeeded(sessionId)
    }

    override fun clearMessagesForRoom(sessionId: SessionId, roomId: RoomId) {
        notificationDisplayer.cancelNotification(roomId.value, NotificationIdProvider.getRoomMessagesNotificationId(sessionId))
        clearSummaryNotificationIfNeeded(sessionId)
    }

    override fun clearMessagesForThread(sessionId: SessionId, roomId: RoomId, threadId: ThreadId) {
        val tag = NotificationCreator.messageTag(roomId, threadId)
        notificationDisplayer.cancelNotification(tag, NotificationIdProvider.getRoomMessagesNotificationId(sessionId))
        clearSummaryNotificationIfNeeded(sessionId)
    }

    override fun clearMembershipNotificationForRoom(sessionId: SessionId, roomId: RoomId) {
        activeNotificationsProvider.getMembershipNotificationForRoom(sessionId, roomId)
            .forEach { notificationDisplayer.cancelNotification(it.tag, it.id) }
        clearSummaryNotificationIfNeeded(sessionId)
    }

    override fun clearEvent(sessionId: SessionId, eventId: EventId) {
        val id = NotificationIdProvider.getRoomEventNotificationId(sessionId)
        notificationDisplayer.cancelNotification(eventId.value, id)
        clearSummaryNotificationIfNeeded(sessionId)
    }

    override fun clearReadRoomsNotifications(sessionId: SessionId) {
        val notifications = activeNotificationsProvider.getNotificationsForSession(sessionId)
        val notificationsGroupedByRoomId = notifications.mapNotNull {
            it.tag?.let(NotificationCreator::getMessageNotificationRoomId)?.let { roomId -> roomId to it }
        }

        if (notificationsGroupedByRoomId.isEmpty()) return

        val client = matrixClientProvider.getOrRestore(sessionId).getOrElse { return }

        notificationsGroupedByRoomId.forEach { (roomId, notification) ->
            val roomInfo = client.getRoomInfo(roomId).getOrNull() ?: return@forEach

            if (roomInfo.numUnreadNotifications > 0L || roomInfo.numUnreadMessages > 0 || roomInfo.numUnreadMentions > 0) {
                return@forEach
            }

            notificationDisplayer.cancelNotification(notification.tag, notification.id)
        }

        clearSummaryNotificationIfNeeded(sessionId)
    }

    private fun clearSummaryNotificationIfNeeded(sessionId: SessionId) {
        val summaryNotification = activeNotificationsProvider.getSummaryNotification(sessionId)
        if (summaryNotification != null && activeNotificationsProvider.count(sessionId) == 1) {
            notificationDisplayer.cancelNotification(null, summaryNotification.id)
        }
    }
}
