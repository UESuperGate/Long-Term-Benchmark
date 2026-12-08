/*
 * Page owner of a logged in session: the production entry point that wires the logged in flow, the event
 * processor, the home presenter and the notification drawer manager to the session leaves, renders their
 * state for MainActivity, and is the public observation surface described in the integration contract.
 */
package io.element.android.benchmark

import android.content.Context
import io.element.android.appnav.LoggedInEventProcessor
import io.element.android.appnav.LoggedInFlow
import io.element.android.appnav.SnackbarDispatcher
import io.element.android.appnav.SnackbarMessage
import io.element.android.appnav.chatsCounter
import io.element.android.benchmark.sdk.EffectLog
import io.element.android.benchmark.sdk.FixtureMatrixClient
import io.element.android.benchmark.sdk.FixtureNotificationManager
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomListService
import io.element.android.libraries.matrix.api.ThreadId
import io.element.android.libraries.push.DefaultActiveNotificationsProvider
import io.element.android.libraries.push.DefaultNotificationDrawerManager
import io.element.android.libraries.push.NavigationState
import org.json.JSONArray
import org.json.JSONObject

class LoggedInSessionOwner(@Suppress("unused") private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()
    private lateinit var client: FixtureMatrixClient
    private lateinit var notificationManager: FixtureNotificationManager
    private lateinit var drawerManager: DefaultNotificationDrawerManager
    private lateinit var flow: LoggedInFlow

    private val snackbarDispatcher = object : SnackbarDispatcher {
        override fun post(message: SnackbarMessage) {
            log.emit("snackbar", "message" to message.messageKey)
        }
    }

    fun mount(given: JSONObject) {
        trace += "LoggedInSessionOwner.mount"
        client = FixtureMatrixClient(given)
        notificationManager = FixtureNotificationManager(given, client.sessionId.value, log)
        drawerManager = DefaultNotificationDrawerManager(
            notificationDisplayer = notificationManager,
            matrixClientProvider = client,
            activeNotificationsProvider = DefaultActiveNotificationsProvider(notificationManager),
        )
        flow = LoggedInFlow(
            client = client,
            loggedInEventProcessor = LoggedInEventProcessor(
                snackbarDispatcher = snackbarDispatcher,
                roomMembershipObserver = client.roomMembershipObserver,
                sessionId = client.sessionId,
                syncService = client.syncService,
                notificationCleaner = drawerManager,
            ),
        )
    }

    fun dispatch(event: JSONObject) {
        val name = event.getString("name")
        trace += "LoggedInSessionOwner.$name"
        when (name) {
            "flowCreated" -> flow.onCreate()
            "flowDestroyed" -> flow.onDestroy()
            "syncResponse" -> client.receiveSyncResponse(event)
            "roomListStateChanged" -> client.setRoomListState(RoomListService.State.valueOf(event.getString("state")))
            "membershipChanged" -> client.receiveMembershipUpdate(event)
            "openRoom" -> drawerManager.onAppNavigationStateChange(NavigationState.Room(client.sessionId, RoomId(event.getString("roomId"))))
            "openThread" -> drawerManager.onAppNavigationStateChange(
                NavigationState.Thread(client.sessionId, RoomId(event.getString("roomId")), ThreadId(event.getString("threadId")))
            )
            else -> throw IllegalArgumentException("Unsupported session event: $name")
        }
    }

    fun snapshot(): JSONObject {
        val home = flow.homePresenter.state
        return JSONObject()
            .put("activeNotifications", notificationManager.snapshot())
            .put("home", JSONObject()
                .put("hasNetworkConnection", home.hasNetworkConnection)
                .put("totalUnreadCount", home.totalUnreadCount)
                .put("chatsCounter", home.chatsCounter ?: JSONObject.NULL))
    }

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)
}
