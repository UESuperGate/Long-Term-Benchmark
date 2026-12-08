/*
 * Owner of the application root: the production entry point that wires the session store, the session cache,
 * the root flow and its screens to the SDK leaves, renders their state for MainActivity, and is the public
 * observation surface described in the integration contract.
 */
package io.element.android.benchmark

import android.content.Context
import io.element.android.appnav.LoggedInFlow
import io.element.android.appnav.RootFlow
import io.element.android.appnav.ShareScreen
import io.element.android.benchmark.sdk.EffectLog
import io.element.android.benchmark.sdk.FixtureSdk
import io.element.android.benchmark.sdk.FixtureSessionStore
import io.element.android.features.share.AsyncAction
import io.element.android.features.share.ShareEvent
import io.element.android.features.share.ShareIntentData
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.api.SessionVerifiedStatus
import io.element.android.libraries.matrix.impl.MatrixSessionCache
import io.element.android.libraries.matrix.impl.RustMatrixClientFactory
import io.element.android.libraries.roomselect.RoomSelectEvent
import io.element.android.libraries.roomselect.SearchBarResultState
import org.json.JSONArray
import org.json.JSONObject

class AppRootOwner(@Suppress("unused") private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()
    private lateinit var sdk: FixtureSdk
    private lateinit var sessionStore: FixtureSessionStore
    private lateinit var sessionCache: MatrixSessionCache
    private lateinit var rootFlow: RootFlow

    fun mount(given: JSONObject) {
        trace += "AppRootOwner.mount"
        sdk = FixtureSdk(given, log)
        sessionStore = FixtureSessionStore(given)
        sessionCache = MatrixSessionCache(sessionStore, RustMatrixClientFactory(sdk, sessionStore))
        rootFlow = RootFlow(sessionStore, sessionCache)
    }

    private fun shareScreen(): ShareScreen? = rootFlow.shareScreen

    private fun requireShareScreen() = shareScreen() ?: error("the incoming share screen is not displayed")

    fun dispatch(event: JSONObject) {
        val name = event.getString("name")
        trace += "AppRootOwner.$name"
        when (name) {
            "appStarted" -> rootFlow.onAppStarted()
            "incomingShare" -> rootFlow.onIncomingShare(ShareIntentData(event.getString("text")))
            "roomSelectToggleRoom" -> requireShareScreen().roomSelectPresenter.handleEvent(RoomSelectEvent.ToggleSelectedRoom(RoomId(event.getString("roomId"))))
            "roomSelectSearch" -> requireShareScreen().roomSelectPresenter.handleEvent(RoomSelectEvent.UpdateQuery(event.getString("query")))
            "roomSelectConfirm" -> requireShareScreen().let { screen ->
                val state = screen.roomSelectPresenter.state
                screen.roomSelectCallback.onRoomSelected(state.selectedAccount, state.selectedRooms.map { it.roomId })
            }
            "roomSelectToggleAccountList" -> requireShareScreen().roomSelectPresenter.handleEvent(RoomSelectEvent.ToggleAccountListExpanded)
            "roomSelectSelectAccount" -> requireShareScreen().roomSelectPresenter.handleEvent(RoomSelectEvent.SelectAccount(SessionId(event.getString("sessionId"))))
            "verificationDone" -> rootFlow.onSessionVerificationDone(SessionId(event.getString("sessionId")))
            "roomSelectCancel" -> requireShareScreen().roomSelectCallback.onCancel()
            "shareClearError" -> requireShareScreen().sharePresenter.handleEvent(ShareEvent.ClearError)
            "sdkAuthError" -> sdk.authError(event.getString("sessionId"), event.optBoolean("isSoftLogout", false))
            "sdkVerificationChanged" -> sdk.setVerification(event.getString("sessionId"), SessionVerifiedStatus.valueOf(event.getString("status")))
            "sessionRemoved" -> sessionStore.removeSession(event.getString("sessionId"))
            else -> throw IllegalArgumentException("Unsupported root event: $name")
        }
    }

    fun snapshot(): JSONObject {
        val backstack = JSONArray()
        rootFlow.backstack.forEach { target ->
            when (target) {
                is RootFlow.NavTarget.LoggedInFlow -> {
                    backstack.put(JSONObject().put("target", "LoggedInFlow").put("sessionId", target.sessionId.value))
                    rootFlow.loggedInFlow?.backstack?.forEach { child ->
                        when (child) {
                            LoggedInFlow.NavTarget.Home -> Unit
                            is LoggedInFlow.NavTarget.Room -> backstack.put(JSONObject().put("target", "Room")
                                .put("sessionId", target.sessionId.value).put("roomId", child.roomId.value))
                        }
                    }
                }
                is RootFlow.NavTarget.IncomingShare -> backstack.put(JSONObject().put("target", "IncomingShare").put("sessionId", target.sessionId.value))
                is RootFlow.NavTarget.OtherAccountSessionVerification -> backstack.put(
                    JSONObject().put("target", "OtherAccountSessionVerification").put("sessionId", target.sessionId.value)
                )
                is RootFlow.NavTarget.SignedOutFlow -> backstack.put(JSONObject().put("target", "SignedOutFlow").put("sessionId", target.sessionId.value))
                RootFlow.NavTarget.NotLoggedInFlow -> backstack.put(JSONObject().put("target", "NotLoggedInFlow"))
                RootFlow.NavTarget.SplashScreen -> backstack.put(JSONObject().put("target", "SplashScreen"))
            }
        }
        val screen = shareScreen()
        return JSONObject()
            .put("backstack", backstack)
            .put("latestSessionId", sessionStore.latestSessionId ?: JSONObject.NULL)
            .put("sessions", JSONArray(sessionStore.getAllSessions().map { JSONObject().put("sessionId", it.userId).put("isTokenValid", it.isTokenValid) }))
            .put("cachedSessionIds", JSONArray(sessionCache.cachedSessionIds.map { it.value }))
            .put("share", screen?.let { shareJson(it) } ?: JSONObject.NULL)
            .put("roomSelect", screen?.let { roomSelectJson(it) } ?: JSONObject.NULL)
    }

    private fun shareJson(screen: ShareScreen): JSONObject = when (val action = screen.sharePresenter.state.shareAction) {
        AsyncAction.Uninitialized -> JSONObject().put("status", "uninitialized")
        AsyncAction.Loading -> JSONObject().put("status", "loading")
        is AsyncAction.Failure -> JSONObject().put("status", "failure")
        is AsyncAction.Success -> JSONObject().put("status", "success").put("sessionId", action.data.sessionId.value)
            .put("roomIds", JSONArray(action.data.roomIds.map { it.value }))
    }

    private fun roomSelectJson(screen: ShareScreen): JSONObject {
        val state = screen.roomSelectPresenter.state
        val roomsArr = JSONArray()
        val result = when (val r = state.resultState) {
            SearchBarResultState.Initial -> JSONObject().put("type", "Initial")
            SearchBarResultState.NoResultsFound -> JSONObject().put("type", "NoResultsFound")
            is SearchBarResultState.Results -> {
                r.results.forEach { room ->
                    roomsArr.put(JSONObject().put("roomId", room.roomId.value).put("name", room.name))
                }
                JSONObject().put("type", "Results").put("roomIds", JSONArray(r.results.map { it.roomId.value }))
            }
        }
        return JSONObject()
            .put("selectedRoomIds", JSONArray(state.selectedRooms.map { it.roomId.value }))
            .put("query", state.searchQuery)
            .put("result", result)
            .put("rooms", roomsArr)
            .put("selectedAccount", state.selectedAccount.value)
            .put("otherAccounts", JSONArray(state.otherAccounts.map { it.value }))
            .put("showAccountSwitch", state.showAccountSwitch)
            .put("isAccountListExpanded", state.isAccountListExpanded)
            .put("hasRoomListError", state.hasRoomListError)
    }

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)
}
