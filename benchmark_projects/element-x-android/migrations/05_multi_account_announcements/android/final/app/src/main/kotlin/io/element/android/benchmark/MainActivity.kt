package io.element.android.benchmark

import android.app.Activity
import android.graphics.Color
import android.os.Bundle
import android.view.View
import android.view.Window
import android.view.WindowInsets
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject

/** Launcher activity for Element X final (v26.10.1): renders interactive UI controls bound to AppRootOwner. */
class MainActivity : Activity() {
    private lateinit var owner: AppRootOwner
    private lateinit var stepView: TextView
    private lateinit var contentContainer: LinearLayout
    private var currentStepLabel: String = "Ready"

    fun pageOwner(): AppRootOwner = owner

    fun renderLiveState(stepLabel: String, @Suppress("UNUSED_PARAMETER") snapshotJson: String) {
        currentStepLabel = stepLabel
        refreshUi()
    }

    private fun shortHandle(userId: String): String {
        return userId.removePrefix("@").substringBefore(":")
    }

    private fun formatStatus(status: JSONObject?): String {
        if (status == null) return ""
        val emoji = if (status.isNull("emoji")) "" else status.optString("emoji", "")
        val txt = if (status.isNull("text")) "" else status.optString("text", "")
        return listOf(emoji, txt).filter { it.isNotEmpty() }.joinToString(" ")
    }

    private fun makeActionButton(
        label: String,
        controlId: String,
        weight: Float? = null,
        onClick: () -> Unit,
    ): Button = Button(this).apply {
        text = label
        contentDescription = controlId
        tag = controlId
        if (weight != null) {
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, weight)
        }
        setOnClickListener { onClick() }
    }

    private fun refreshUi() {
        stepView.text = "Element X announcements (v26.10.1) · $currentStepLabel"
        contentContainer.removeAllViews()
        val snap = owner.snapshot()

        val backstack = snap.optJSONArray("backstack") ?: JSONArray()
        val topTarget = if (backstack.length() > 0) {
            backstack.getJSONObject(backstack.length() - 1).optString("target", "SplashScreen")
        } else {
            "SplashScreen"
        }
        val latestSession = if (snap.isNull("latestSessionId")) "none" else snap.optString("latestSessionId", "none")

        // Header summary
        contentContainer.addView(TextView(this).apply {
            text = "Screen: $topTarget · Active: $latestSession"
            textSize = 13f
            setPadding(12, 8, 12, 8)
            setBackgroundColor(Color.parseColor("#EEF2F7"))
        })

        when (topTarget) {
            "LoggedInFlow" -> renderHome(snap, latestSession)
            "NotLoggedInFlow" -> renderNotLoggedIn()
            "Settings" -> renderSettings(snap, latestSession)
            "Logout" -> renderLogout(snap)
            "IdentityConfirmation" -> renderIdentityConfirmation(snap)
            else -> {
                contentContainer.addView(TextView(this).apply {
                    text = "State: $topTarget"
                    textSize = 14f
                    setPadding(0, 12, 0, 12)
                })
            }
        }
    }

    private fun renderHome(snap: JSONObject, latestSession: String) {
        val home = snap.optJSONObject("home")
        val roomList = snap.optJSONObject("roomList")

        val actionRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 8, 0, 8)
        }
        actionRow.addView(makeActionButton("+ Add", "home_open_add_account", 1f) {
            owner.dispatch(JSONObject().put("name", "openAddAccount"))
            currentStepLabel = "ui: openAddAccount"
            refreshUi()
        })
        actionRow.addView(makeActionButton("Settings", "home_open_settings", 1f) {
            owner.dispatch(JSONObject().put("name", "openSettings"))
            currentStepLabel = "ui: openSettings"
            refreshUi()
        })
        actionRow.addView(makeActionButton("Verify", "home_open_identity_confirmation", 1f) {
            owner.dispatch(JSONObject().put("name", "openIdentityConfirmation"))
            currentStepLabel = "ui: openIdentityConfirmation"
            refreshUi()
        })
        contentContainer.addView(actionRow)

        if (home != null) {
            val neighbors = home.optJSONArray("currentUserAndNeighbors") ?: JSONArray()
            if (neighbors.length() > 0) {
                val pagerRow = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(0, 4, 0, 8)
                }
                for (i in 0 until neighbors.length()) {
                    val uid = neighbors.getString(i)
                    val short = shortHandle(uid)
                    val label = if (neighbors.length() == 1) {
                        short
                    } else when (i) {
                        0 -> "‹ $short"
                        neighbors.length() - 1 -> "$short ›"
                        else -> short
                    }
                    pagerRow.addView(makeActionButton(label, "home_avatar_page_$i", 1f) {
                        owner.dispatch(JSONObject().put("name", "homeSwipeAvatar").put("page", i))
                        currentStepLabel = "ui: homeSwipeAvatar $i"
                        refreshUi()
                    })
                }
                contentContainer.addView(pagerRow)
            }

            val unread = home.optInt("totalUnreadCount", 0)
            val contentType = roomList?.optString("contentType", "Rooms") ?: "Rooms"
            contentContainer.addView(TextView(this).apply {
                text = "Home ($latestSession) · $contentType · unread=$unread"
                textSize = 13f
                setPadding(8, 6, 8, 8)
            })

            if (home.optBoolean("showMultiAccountAnnouncement", false)) {
                val sheet = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    setPadding(16, 14, 16, 14)
                    setBackgroundColor(Color.parseColor("#E8F0FE"))
                }
                sheet.addView(TextView(this).apply {
                    text = "Introducing Multi-Account"
                    textSize = 15f
                    setPadding(0, 0, 0, 6)
                })
                val ctaRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                ctaRow.addView(makeActionButton("Add account", "home_announcement_add_account", 1f) {
                    owner.dispatch(JSONObject().put("name", "homeClickAddAccountFromAnnouncement"))
                    currentStepLabel = "ui: homeClickAddAccountFromAnnouncement"
                    refreshUi()
                })
                ctaRow.addView(makeActionButton("Dismiss", "home_announcement_dismiss", 1f) {
                    owner.dispatch(JSONObject().put("name", "homeDismissMultiAccountAnnouncement"))
                    currentStepLabel = "ui: homeDismissMultiAccountAnnouncement"
                    refreshUi()
                })
                sheet.addView(ctaRow)
                contentContainer.addView(sheet)
            }
        }

        val banner = if (roomList != null && !roomList.isNull("banner")) roomList.optString("banner", "") else ""
        if (banner.isNotEmpty()) {
            val (title, controlId, eventName) = when (banner) {
                "SetUpRecovery" -> Triple("Set up recovery", "room_list_dismiss_banner", "roomListDismissBanner")
                "RecoveryKeyConfirmation" -> Triple("Confirm recovery key", "room_list_dismiss_banner", "roomListDismissBanner")
                "FullScreenIntentPermission" -> Triple(
                    "Full-screen intent permission",
                    "room_list_dismiss_full_screen_intent_banner",
                    "roomListDismissFullScreenIntentBanner",
                )
                "BatteryOptimization" -> Triple(
                    "Battery optimization",
                    "room_list_dismiss_battery_optimization_banner",
                    "roomListDismissBatteryOptimizationBanner",
                )
                "NewNotificationSound" -> Triple(
                    "New notification sound",
                    "room_list_dismiss_new_notification_sound_banner",
                    "roomListDismissNewNotificationSoundBanner",
                )
                "SwipeAvatar" -> Triple(
                    "Swipe avatar to switch account",
                    "home_dismiss_swipe_avatar_banner",
                    "homeDismissSwipeAvatarBanner",
                )
                else -> Triple(banner, "", "")
            }
            val bannerCard = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(16, 12, 16, 12)
                setBackgroundColor(Color.parseColor("#FFF8EC"))
            }
            bannerCard.addView(TextView(this).apply {
                text = "Banner: $title"
                textSize = 13f
                setPadding(0, 0, 0, 6)
            })
            if (controlId.isNotEmpty()) {
                bannerCard.addView(makeActionButton("Dismiss", controlId) {
                    owner.dispatch(JSONObject().put("name", eventName))
                    currentStepLabel = "ui: $eventName"
                    refreshUi()
                })
            }
            contentContainer.addView(bannerCard)
        }
    }

    private fun renderNotLoggedIn() {
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(16, 16, 16, 16)
            setBackgroundColor(Color.parseColor("#F5F8FF"))
        }
        card.addView(TextView(this).apply {
            text = "Confirm Account Provider"
            textSize = 15f
            setPadding(0, 0, 0, 8)
        })
        card.addView(makeActionButton("Back / Cancel", "login_cancel_btn") {
            owner.dispatch(JSONObject().put("name", "loginCancel"))
            currentStepLabel = "ui: loginCancel"
            refreshUi()
        })
        contentContainer.addView(card)
    }

    private fun renderSettings(snap: JSONObject, latestSession: String) {
        val prefs = snap.optJSONObject("preferences") ?: return
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(16, 16, 16, 16)
            setBackgroundColor(Color.parseColor("#F5F8FF"))
        }
        card.addView(TextView(this).apply {
            text = "Settings · $latestSession"
            textSize = 15f
            setPadding(0, 0, 0, 8)
        })
        if (prefs.optBoolean("isMultiAccountEnabled", false)) {
            val expanded = prefs.optBoolean("isOtherAccountsSectionExpanded", false)
            card.addView(
                makeActionButton(
                    if (expanded) "Other accounts ▲" else "Other accounts ▼",
                    "settings_toggle_other_accounts",
                ) {
                    owner.dispatch(JSONObject().put("name", "settingsToggleOtherAccountsExpanded"))
                    currentStepLabel = "ui: settingsToggleOtherAccountsExpanded"
                    refreshUi()
                }
            )
            if (expanded) {
                val others = prefs.optJSONArray("otherSessions") ?: JSONArray()
                for (i in 0 until others.length()) {
                    val u = others.getJSONObject(i)
                    val uid = u.getString("userId")
                    val dname = if (u.isNull("displayName")) uid else u.optString("displayName", uid)
                    val st = formatStatus(u.optJSONObject("displayedStatus"))
                    val unread = u.optInt("unreadCount", 0)
                    val hasThumb = !u.isNull("avatarThumbnail") && u.optString("avatarThumbnail", "").isNotEmpty()
                    val label = "$dname ($uid)" +
                        (if (st.isNotEmpty()) " [$st]" else "") +
                        (if (unread > 0) " ($unread)" else "") +
                        (if (hasThumb) " [avatar]" else "")
                    card.addView(makeActionButton(label, "settings_account_row_$uid") {
                        owner.dispatch(JSONObject().put("name", "settingsSwitchToSession").put("sessionId", uid))
                        currentStepLabel = "ui: settingsSwitchToSession $uid"
                        refreshUi()
                    })
                }
            }
        }
        card.addView(makeActionButton("Sign out", "settings_sign_out_btn") {
            owner.dispatch(JSONObject().put("name", "settingsSignOutClick"))
            currentStepLabel = "ui: settingsSignOutClick"
            refreshUi()
        })
        contentContainer.addView(card)
    }

    private fun renderLogout(snap: JSONObject) {
        val logout = snap.optJSONObject("logout") ?: return
        val cur = logout.optJSONObject("currentUser")
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(16, 16, 16, 16)
            setBackgroundColor(Color.parseColor("#FFF2F2"))
        }
        card.addView(TextView(this).apply {
            text = "Sign out · isLastDevice=${logout.optBoolean("isLastDevice", false)}"
            textSize = 15f
            setPadding(0, 0, 0, 6)
        })
        if (cur != null) {
            val uid = cur.optString("userId", "")
            val dname = if (cur.isNull("displayName")) uid else cur.optString("displayName", uid)
            card.addView(TextView(this).apply {
                text = "Account: $dname ($uid)"
                textSize = 13f
                setPadding(0, 0, 0, 8)
            })
        }
        val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        row.addView(makeActionButton("Cancel", "logout_cancel_btn", 1f) {
            owner.dispatch(JSONObject().put("name", "logoutCancel"))
            currentStepLabel = "ui: logoutCancel"
            refreshUi()
        })
        row.addView(makeActionButton("Sign out", "logout_confirm_btn", 1f) {
            owner.dispatch(JSONObject().put("name", "logoutConfirm"))
            currentStepLabel = "ui: logoutConfirm"
            refreshUi()
        })
        card.addView(row)
        contentContainer.addView(card)
    }

    private fun renderIdentityConfirmation(snap: JSONObject) {
        val idConfirm = snap.optJSONObject("identityConfirmation") ?: return
        val cur = idConfirm.optJSONObject("currentUser")
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(16, 16, 16, 16)
            setBackgroundColor(Color.parseColor("#F0F7F4"))
        }
        card.addView(TextView(this).apply {
            val uid = cur?.optString("userId", "") ?: ""
            val dname = if (cur == null || cur.isNull("displayName")) uid else cur.optString("displayName", uid)
            val avatar = if (cur == null || cur.isNull("avatarUrl")) "" else cur.optString("avatarUrl", "")
            text = "Identity Confirmation · $dname ($uid)${if (avatar.isNotEmpty()) " [$avatar]" else ""}"
            textSize = 14f
        })
        contentContainer.addView(card)
    }

    /** targetSdk 37 lays out edge-to-edge, so the root must inset itself below the status bar. */
    private fun View.padForSystemBars() {
        val left = paddingLeft
        val top = paddingTop
        val right = paddingRight
        val bottom = paddingBottom
        setOnApplyWindowInsetsListener { v, insets ->
            val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
            v.setPadding(left + bars.left, top + bars.top, right + bars.right, bottom + bars.bottom)
            insets
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        owner = AppRootOwner(this)
        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            owner.mount(JSONObject())
            owner.dispatch(JSONObject().put("name", "appStarted"))
        }
        stepView = TextView(this).apply {
            text = "Element X announcements"
            textSize = 15f
            setPadding(0, 0, 0, 8)
        }
        contentContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(28, 44, 28, 28)
            addView(stepView)
            addView(ScrollView(this@MainActivity).apply { addView(contentContainer) })
        }
        root.padForSystemBars()
        setContentView(root)
        if (!managed) {
            currentStepLabel = "preview"
            refreshUi()
        }
    }
}
