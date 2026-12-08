/*
 * Owner of the application root for Android final (v26.10.1).
 */
package io.element.android.benchmark

import android.content.Context
import io.element.android.appnav.LoggedInFlow
import io.element.android.appnav.RootFlow
import io.element.android.benchmark.sdk.EffectLog
import io.element.android.benchmark.sdk.FixtureAnnouncementPreferences
import io.element.android.benchmark.sdk.FixtureAppPreferencesStore
import io.element.android.benchmark.sdk.FixtureFeatureFlagService
import io.element.android.benchmark.sdk.FixtureSdk
import io.element.android.benchmark.sdk.FixtureSessionStore
import io.element.android.features.announcement.DefaultAnnouncementService
import io.element.android.features.announcement.DefaultAnnouncementStore
import io.element.android.features.home.HomeEvent
import io.element.android.features.home.RoomListContentType
import io.element.android.features.home.RoomListEvent
import io.element.android.features.logout.LogoutEvent
import io.element.android.features.preferences.OtherAccount
import io.element.android.features.preferences.PreferencesRootEvent
import io.element.android.libraries.matrix.api.DisplayedStatus
import io.element.android.libraries.matrix.api.MatrixUser
import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionId
import io.element.android.libraries.matrix.impl.MatrixSessionCache
import io.element.android.libraries.matrix.impl.RustMatrixClientFactory
import org.json.JSONArray
import org.json.JSONObject

class AppRootOwner(@Suppress("unused") private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()
    private lateinit var sdk: FixtureSdk
    private lateinit var sessionStore: FixtureSessionStore
    private lateinit var sessionCache: MatrixSessionCache
    private lateinit var featureFlagService: FixtureFeatureFlagService
    private lateinit var appPreferencesStore: FixtureAppPreferencesStore
    private lateinit var announcementService: DefaultAnnouncementService
    private lateinit var rootFlow: RootFlow

    fun mount(given: JSONObject) {
        trace += "AppRootOwner.mount"
        sdk = FixtureSdk(given, log)
        sessionStore = FixtureSessionStore(given)
        sessionCache = MatrixSessionCache(sessionStore, RustMatrixClientFactory(sdk, sessionStore))
        featureFlagService = FixtureFeatureFlagService(given)
        appPreferencesStore = FixtureAppPreferencesStore(given)
        announcementService = DefaultAnnouncementService(
            DefaultAnnouncementStore(FixtureAnnouncementPreferences(given))
        )
        rootFlow = RootFlow(
            sessionStore = sessionStore,
            matrixSessionCache = sessionCache,
            announcementService = announcementService,
            featureFlagService = featureFlagService,
            appPreferencesStore = appPreferencesStore,
        )
    }

    fun dispatch(event: JSONObject) {
        val name = event.getString("name")
        trace += "AppRootOwner.$name"
        when (name) {
            "rootSequence" -> {
                val steps = event.getJSONArray("steps")
                for (i in 0 until steps.length()) {
                    dispatch(steps.getJSONObject(i))
                }
            }
            "appStarted" -> rootFlow.onAppStarted()
            "homeDismissMultiAccountAnnouncement" ->
                rootFlow.loggedInFlow?.homePresenter?.handleEvent(HomeEvent.DismissMultiAccountAnnouncement)
            "homeClickAddAccountFromAnnouncement" ->
                rootFlow.loggedInFlow?.homePresenter?.onClickAddAccountFromAnnouncement()
            "homeDismissSwipeAvatarBanner" ->
                rootFlow.loggedInFlow?.homePresenter?.roomListPresenter?.handleEvent(RoomListEvent.DismissSwipeAvatarBanner)
            "homeSwipeAvatar" ->
                rootFlow.loggedInFlow?.homePresenter?.onAvatarPagerSettled(event.getInt("page"))
            "roomListDismissBanner" ->
                rootFlow.loggedInFlow?.homePresenter?.roomListPresenter?.handleEvent(RoomListEvent.DismissBanner)
            "roomListDismissFullScreenIntentBanner" ->
                rootFlow.loggedInFlow?.homePresenter?.roomListPresenter?.handleEvent(RoomListEvent.DismissFullScreenIntentBanner)
            "roomListDismissBatteryOptimizationBanner" ->
                rootFlow.loggedInFlow?.homePresenter?.roomListPresenter?.handleEvent(RoomListEvent.DismissBatteryOptimizationBanner)
            "roomListDismissNewNotificationSoundBanner" ->
                rootFlow.loggedInFlow?.homePresenter?.roomListPresenter?.handleEvent(RoomListEvent.DismissNewNotificationSoundBanner)
            "openAddAccount" -> rootFlow.navigateToAddAccount()
            "loginCancel" -> rootFlow.notLoggedInFlow?.onConfirmAccountProviderBackClick()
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
            "openSettings" -> rootFlow.loggedInFlow?.openSettings(sessionStore)
            "settingsToggleOtherAccountsExpanded" ->
                rootFlow.loggedInFlow?.preferencesPresenter?.handleEvent(PreferencesRootEvent.ToggleOtherAccountsExpanded)
            "settingsSwitchToSession" ->
                rootFlow.loggedInFlow?.preferencesPresenter?.onOtherAccountClick(SessionId(event.getString("sessionId")))
            "settingsSignOutClick" -> rootFlow.loggedInFlow?.startSignOutFlow()
            "logoutCancel" -> rootFlow.loggedInFlow?.cancelLogout()
            "logoutConfirm" -> {
                val logoutPresenter = rootFlow.loggedInFlow?.logoutPresenter
                if (logoutPresenter != null) {
                    logoutPresenter.handleEvent(LogoutEvent.Logout(ignoreSdkError = false))
                    logoutPresenter.handleEvent(LogoutEvent.Logout(ignoreSdkError = false))
                }
            }
            "openIdentityConfirmation" -> rootFlow.loggedInFlow?.openIdentityConfirmation()
            "sessionRemoved" -> sessionStore.removeSession(event.getString("sessionId"))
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
                val unread = if (event.has("unreadCount") && !event.isNull("unreadCount")) event.getInt("unreadCount") else null
                sdk.updateProfile(sid, displayName, status, unread)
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
                            LoggedInFlow.NavTarget.Settings ->
                                backstack.put(JSONObject().put("target", "Settings").put("sessionId", target.sessionId.value))
                            LoggedInFlow.NavTarget.Logout ->
                                backstack.put(JSONObject().put("target", "Logout").put("sessionId", target.sessionId.value))
                            LoggedInFlow.NavTarget.IdentityConfirmation ->
                                backstack.put(JSONObject().put("target", "IdentityConfirmation").put("sessionId", target.sessionId.value))
                        }
                    }
                }
                is RootFlow.NavTarget.SignedOutFlow ->
                    backstack.put(JSONObject().put("target", "SignedOutFlow").put("sessionId", target.sessionId.value))
                RootFlow.NavTarget.NotLoggedInFlow ->
                    backstack.put(JSONObject().put("target", "NotLoggedInFlow"))
                RootFlow.NavTarget.SplashScreen ->
                    backstack.put(JSONObject().put("target", "SplashScreen"))
            }
        }
        val statusesJson = JSONObject()
        announcementService.allStatuses().forEach { (k, v) -> statusesJson.put(k, v.name) }

        val loggedIn = rootFlow.loggedInFlow
        val homeJson = loggedIn?.homePresenter?.state?.let { s ->
            JSONObject()
                .put("showMultiAccountAnnouncement", s.showMultiAccountAnnouncement)
                .put("currentUserAndNeighbors", JSONArray(s.currentUserAndNeighbors.map { it.userId.value }))
                .put("totalUnreadCount", s.totalUnreadCount)
        } ?: JSONObject.NULL

        val roomListJson = loggedIn?.homePresenter?.roomListPresenter?.state?.let { r ->
            JSONObject()
                .put("contentType", if (r.contentType == RoomListContentType.Empty) "Empty" else "Rooms")
                .put("showSwipeAvatarBanner", r.showSwipeAvatarBanner)
                .put("banner", r.activeBanner?.name ?: JSONObject.NULL)
        } ?: JSONObject.NULL

        val prefsJson = if (loggedIn?.backstack?.any { it == LoggedInFlow.NavTarget.Settings } == true) {
            loggedIn.preferencesPresenter?.state?.let { p ->
                JSONObject()
                    .put("isMultiAccountEnabled", p.isMultiAccountEnabled)
                    .put("isOtherAccountsSectionExpanded", p.isOtherAccountsSectionExpanded)
                    .put("otherSessions", JSONArray(p.otherSessions.map { a -> otherAccountJson(a) }))
            } ?: JSONObject.NULL
        } else {
            JSONObject.NULL
        }

        val logoutJson = if (loggedIn?.backstack?.any { it == LoggedInFlow.NavTarget.Logout } == true) {
            loggedIn.logoutPresenter?.state?.let { l ->
                JSONObject()
                    .put("currentUser", userJson(l.currentUser))
                    .put("isLastDevice", l.isLastDevice)
            } ?: JSONObject.NULL
        } else {
            JSONObject.NULL
        }

        val idConfirmJson = if (loggedIn?.backstack?.any { it == LoggedInFlow.NavTarget.IdentityConfirmation } == true) {
            loggedIn.identityConfirmationPresenter?.state?.let { c ->
                JSONObject().put("currentUser", userJson(c.currentUser))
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
            .put("announcementsToShow", JSONArray(announcementService.announcementsToShow().map { it.wireName }))
            .put("announcementStatuses", statusesJson)
            .put("home", homeJson)
            .put("roomList", roomListJson)
            .put("preferences", prefsJson)
            .put("logout", logoutJson)
            .put("identityConfirmation", idConfirmJson)
    }

    private fun userJson(user: MatrixUser): JSONObject = JSONObject()
        .put("userId", user.userId.value)
        .put("displayName", user.displayName ?: JSONObject.NULL)
        .put("avatarUrl", user.avatarUrl ?: JSONObject.NULL)

    private fun otherAccountJson(account: OtherAccount): JSONObject = JSONObject()
        .put("userId", account.user.userId.value)
        .put("displayName", account.user.displayName ?: JSONObject.NULL)
        .put("avatarThumbnail", account.user.avatarThumbnail ?: JSONObject.NULL)
        .put("displayedStatus", account.user.displayedStatus?.let {
            JSONObject()
                .put("type", it.type)
                .put("emoji", it.emoji ?: JSONObject.NULL)
                .put("text", it.text ?: JSONObject.NULL)
        } ?: JSONObject.NULL)
        .put("unreadCount", account.unreadCount)

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)
}
