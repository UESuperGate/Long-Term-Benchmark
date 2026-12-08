/*
 * Owner of the application root for Android base (v26.10.1).
 */
package io.element.android.benchmark

import android.content.Context
import io.element.android.appnav.LoggedInFlow
import io.element.android.appnav.RootFlow
import io.element.android.appnav.intent.IntentResolver
import io.element.android.benchmark.sdk.EffectLog
import io.element.android.benchmark.sdk.FixtureSdk
import io.element.android.benchmark.sdk.FixtureSessionStore
import io.element.android.libraries.matrix.api.CurrentUserMembership
import io.element.android.libraries.matrix.api.DisplayedStatus
import io.element.android.libraries.matrix.api.MatrixUser
import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.impl.MatrixSessionCache
import io.element.android.libraries.matrix.impl.RustMatrixClientFactory
import io.element.android.libraries.matrix.impl.permalink.DefaultPermalinkParser
import org.json.JSONArray
import org.json.JSONObject

class PermalinkRoutingOwner(@Suppress("unused") private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()
    private lateinit var sdk: FixtureSdk
    private lateinit var sessionStore: FixtureSessionStore
    private lateinit var sessionCache: MatrixSessionCache
    private lateinit var rootFlow: RootFlow

    fun mount(given: JSONObject) {
        trace += "PermalinkRoutingOwner.mount"
        sdk = FixtureSdk(given, log)
        sessionStore = FixtureSessionStore(given)
        sessionCache = MatrixSessionCache(sessionStore, RustMatrixClientFactory(sdk, sessionStore))
        rootFlow = RootFlow(
            sessionStore = sessionStore,
            matrixSessionCache = sessionCache,
            intentResolver = IntentResolver(DefaultPermalinkParser()),
        )
    }

    fun dispatch(event: JSONObject) {
        val name = event.getString("name")
        trace += "PermalinkRoutingOwner.$name"
        when (name) {
            "rootSequence" -> {
                val steps = event.getJSONArray("steps")
                for (i in 0 until steps.length()) {
                    dispatch(steps.getJSONObject(i))
                }
            }
            "appStarted" -> rootFlow.onAppStarted()
            "openPermalink" -> rootFlow.handleIntent(event.getString("url"))
            // v26.10.1 AccountSelect has no expandable switch section or Continue button
            "accountSelectToggleExpanded" -> Unit
            "accountSelectSelectAccount" -> rootFlow.onAccountSelected(SessionId(event.getString("sessionId")))
            "accountSelectConfirm" -> Unit
            "accountSelectDismiss" -> rootFlow.onAccountSelectDismiss()
            "openAddAccount" -> rootFlow.navigateToAddAccount()
            "loginCompleted" -> {
                sdk.registerSession(event)
                val userId = event.getString("userId")
                val displayName = if (event.has("displayName") && !event.isNull("displayName")) event.getString("displayName") else null
                val avatarUrl = if (event.has("avatarUrl") && !event.isNull("avatarUrl")) event.getString("avatarUrl") else null
                val avatarThumbnail = if (event.has("avatarThumbnail") && !event.isNull("avatarThumbnail")) event.getString("avatarThumbnail") else null
                rootFlow.notLoggedInFlow?.completeLogin(
                    SessionData(
                        userId = userId,
                        displayName = displayName,
                        avatarUrl = avatarUrl,
                        userAvatarData = avatarThumbnail,
                        isTokenValid = true,
                    )
                )
            }
            "logoutSession" -> {
                val sid = SessionId(event.getString("sessionId"))
                val client = sessionCache.getOrRestore(sid).getOrNull()
                if (client != null) {
                    client.logout(userInitiated = true, ignoreSdkError = false)
                } else {
                    sessionStore.removeSession(sid.value)
                }
            }
            "roomMembershipChanged" -> {
                val sid = event.getString("sessionId")
                val roomId = event.getString("roomId")
                val membership = CurrentUserMembership.valueOf(event.getString("membership"))
                val rname = if (event.has("name") && !event.isNull("name")) event.getString("name") else null
                sdk.updateRoomMembership(sid, roomId, membership, rname)
            }
            "sdkProfileChanged" -> {
                val sid = event.getString("sessionId")
                val displayName = if (event.has("displayName") && !event.isNull("displayName")) event.getString("displayName") else null
                val statusObj = event.optJSONObject("displayedStatus")
                val status = statusObj?.let {
                    DisplayedStatus(
                        type = it.optString("type", "UserSet"),
                        emoji = it.optString("emoji").takeIf { s -> s.isNotEmpty() },
                        text = it.optString("text").takeIf { s -> s.isNotEmpty() },
                    )
                }
                sdk.updateProfile(sid, displayName, status)
            }
            "sessionRestoreStateChanged" -> {
                val sid = event.getString("sessionId")
                val restoreFails = if (event.has("restoreFails") && !event.isNull("restoreFails")) event.getBoolean("restoreFails") else null
                sdk.setRestoreState(sid, restoreFails)
                if (event.has("isTokenValid") && !event.isNull("isTokenValid")) {
                    sessionStore.getSession(sid)?.let { existing ->
                        sessionStore.updateData(existing.copy(isTokenValid = event.getBoolean("isTokenValid")))
                    }
                }
            }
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
                            is LoggedInFlow.NavTarget.Room -> backstack.put(
                                JSONObject()
                                    .put("target", "Room")
                                    .put("sessionId", target.sessionId.value)
                                    .put("roomIdOrAlias", child.roomIdOrAlias.identifier)
                                    .put("viaParameters", JSONArray(child.viaParameters))
                                    .put("eventId", child.eventId?.value ?: JSONObject.NULL)
                            )
                            is LoggedInFlow.NavTarget.Thread -> backstack.put(
                                JSONObject()
                                    .put("target", "Thread")
                                    .put("sessionId", target.sessionId.value)
                                    .put("roomIdOrAlias", child.roomIdOrAlias.identifier)
                                    .put("threadId", child.threadId.value)
                                    .put("eventId", child.focusedEventId?.value ?: JSONObject.NULL)
                            )
                            is LoggedInFlow.NavTarget.UserProfile -> backstack.put(
                                JSONObject()
                                    .put("target", "UserProfile")
                                    .put("sessionId", target.sessionId.value)
                                    .put("userId", child.userId.value)
                            )
                        }
                    }
                }
                is RootFlow.NavTarget.AccountSelect -> backstack.put(
                    JSONObject().put("target", "AccountSelect").put("sessionId", target.currentSessionId.value)
                )
                is RootFlow.NavTarget.SignedOutFlow ->
                    backstack.put(JSONObject().put("target", "SignedOutFlow").put("sessionId", target.sessionId.value))
                RootFlow.NavTarget.NotLoggedInFlow ->
                    backstack.put(JSONObject().put("target", "NotLoggedInFlow"))
                RootFlow.NavTarget.SplashScreen ->
                    backstack.put(JSONObject().put("target", "SplashScreen"))
            }
        }

        // v26.10.1 AccountSelectState only contains flat accounts list
        val accountSelectJson = if (rootFlow.backstack.any { it is RootFlow.NavTarget.AccountSelect }) {
            rootFlow.accountSelectPresenter?.state?.let { s ->
                JSONObject()
                    .put("accounts", JSONArray(s.accounts.map { userJson(it) }))
                    .put("linkPillText", JSONObject.NULL)
                    .put("isRoomLink", false)
                    .put("showRoomSubtitle", false)
                    .put("currentAccount", JSONObject.NULL)
                    .put("otherAccounts", JSONArray())
                    .put("isAccountListExpanded", false)
                    .put("continueEnabled", false)
                    .put("switchError", JSONObject.NULL)
            } ?: JSONObject.NULL
        } else {
            JSONObject.NULL
        }

        return JSONObject()
            .put("backstack", backstack)
            .put("latestSessionId", sessionStore.latestSessionId ?: JSONObject.NULL)
            .put("sessions", JSONArray(sessionStore.getAllSessions().map {
                JSONObject().put("sessionId", it.userId).put("isTokenValid", it.isTokenValid)
            }))
            .put("cachedSessionIds", JSONArray(sessionCache.cachedSessionIds.map { it.value }))
            .put("accountSelect", accountSelectJson)
    }

    private fun userJson(user: MatrixUser): JSONObject = JSONObject()
        .put("userId", user.userId.value)
        .put("displayName", user.displayName ?: JSONObject.NULL)
        .put("avatarUrl", user.avatarUrl ?: JSONObject.NULL)
        .put("avatarThumbnail", user.avatarThumbnail ?: JSONObject.NULL)
        .put("displayedStatus", JSONObject.NULL)

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)
}
