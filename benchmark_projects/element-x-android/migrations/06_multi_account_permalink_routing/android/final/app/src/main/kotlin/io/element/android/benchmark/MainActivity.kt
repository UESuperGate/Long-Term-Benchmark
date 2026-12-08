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

/** Launcher activity for Element X final (v26.11.0): renders interactive UI controls bound to PermalinkRoutingOwner. */
class MainActivity : Activity() {
    private lateinit var owner: PermalinkRoutingOwner
    private lateinit var stepView: TextView
    private lateinit var contentContainer: LinearLayout
    private var currentStepLabel: String = "Ready"

    fun pageOwner(): PermalinkRoutingOwner = owner

    fun renderLiveState(stepLabel: String, @Suppress("UNUSED_PARAMETER") snapshotJson: String) {
        currentStepLabel = stepLabel
        refreshUi()
    }

    private fun formatStatus(status: JSONObject?): String {
        if (status == null) return ""
        val emoji = if (status.isNull("emoji")) "" else status.optString("emoji", "")
        val txt = if (status.isNull("text")) "" else status.optString("text", "")
        return listOf(emoji, txt).filter { it.isNotEmpty() }.joinToString(" ")
    }

    private fun refreshUi() {
        stepView.text = "Element X permalink routing (v26.11.0) · $currentStepLabel"
        contentContainer.removeAllViews()
        val snap = owner.snapshot()

        // Header bar
        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 8, 0, 12)
        }
        val latestSession = if (snap.isNull("latestSessionId")) "none" else snap.optString("latestSessionId")
        val sessionBadge = TextView(this).apply {
            text = "Active: $latestSession"
            textSize = 13f
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        }
        val addAccountBtn = Button(this).apply {
            text = "+ Add account"
            contentDescription = "root_add_account"
            setOnClickListener {
                owner.dispatch(JSONObject().put("name", "openAddAccount"))
                currentStepLabel = "ui: openAddAccount"
                refreshUi()
            }
        }
        topRow.addView(sessionBadge)
        topRow.addView(addAccountBtn)
        contentContainer.addView(topRow)

        // Backstack route summary
        val backstack = snap.optJSONArray("backstack") ?: JSONArray()
        val routesText = buildString {
            for (i in 0 until backstack.length()) {
                val item = backstack.getJSONObject(i)
                if (i > 0) append(" -> ")
                append(item.optString("target"))
                val sid = item.optString("sessionId", "")
                if (sid.isNotEmpty() && !item.isNull("sessionId")) append("($sid)")
                val room = item.optString("roomIdOrAlias", "")
                if (room.isNotEmpty() && !item.isNull("roomIdOrAlias")) append("[$room]")
                val uid = item.optString("userId", "")
                if (uid.isNotEmpty() && !item.isNull("userId")) append("[$uid]")
            }
        }
        contentContainer.addView(TextView(this).apply {
            text = "Route: ${if (routesText.isEmpty()) "empty" else routesText}"
            textSize = 12f
            setPadding(12, 8, 12, 12)
            setBackgroundColor(Color.parseColor("#EEF2F7"))
        })

        // AccountSelect sheet (v26.11.0)
        val acctSelect = snap.optJSONObject("accountSelect")
        if (acctSelect != null) {
            val sheet = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(20, 20, 20, 20)
                setBackgroundColor(Color.parseColor("#F5F8FF"))
            }
            val pill = if (acctSelect.isNull("linkPillText")) "" else acctSelect.optString("linkPillText", "")
            if (pill.isNotEmpty()) {
                sheet.addView(TextView(this).apply {
                    text = "Link: $pill"
                    textSize = 14f
                    setPadding(12, 8, 12, 8)
                    setBackgroundColor(Color.parseColor("#DCE8FF"))
                })
            }
            if (acctSelect.optBoolean("showRoomSubtitle", false)) {
                sheet.addView(TextView(this).apply {
                    text = "You have not joined this room with any signed-in account yet."
                    textSize = 12f
                    setPadding(0, 6, 0, 8)
                })
            }
            val cur = acctSelect.optJSONObject("currentAccount")
            if (cur != null) {
                val curId = cur.getString("userId")
                val curName = if (cur.isNull("displayName")) curId else cur.optString("displayName", curId)
                val statusStr = formatStatus(cur.optJSONObject("displayedStatus"))
                sheet.addView(TextView(this).apply {
                    text = "Selected: $curName ($curId) ${if (statusStr.isNotEmpty()) "· $statusStr" else ""}"
                    textSize = 14f
                    setPadding(8, 8, 8, 8)
                })
            }
            val expanded = acctSelect.optBoolean("isAccountListExpanded", false)
            sheet.addView(Button(this).apply {
                text = if (expanded) "Hide other accounts ▲" else "Switch account ▼"
                contentDescription = "account_select_toggle"
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "accountSelectToggleExpanded"))
                    currentStepLabel = "ui: accountSelectToggleExpanded"
                    refreshUi()
                }
            })
            if (expanded) {
                val others = acctSelect.optJSONArray("otherAccounts") ?: JSONArray()
                for (i in 0 until others.length()) {
                    val row = others.getJSONObject(i)
                    val u = row.getJSONObject("user")
                    val uid = u.getString("userId")
                    val dname = if (u.isNull("displayName")) uid else u.optString("displayName", uid)
                    val st = formatStatus(u.optJSONObject("displayedStatus"))
                    val unread = row.optInt("unreadCount", 0)
                    sheet.addView(Button(this).apply {
                        text = "$dname ($uid)${if (st.isNotEmpty()) " [$st]" else ""}${if (unread > 0) " ($unread)" else ""}"
                        contentDescription = "account_select_row_$uid"
                        setOnClickListener {
                            owner.dispatch(
                                JSONObject().put("name", "accountSelectSelectAccount").put("sessionId", uid)
                            )
                            currentStepLabel = "ui: accountSelectSelectAccount $uid"
                            refreshUi()
                        }
                    })
                }
            }
            val switchErr = if (acctSelect.isNull("switchError")) "" else acctSelect.optString("switchError", "")
            if (switchErr.isNotEmpty()) {
                sheet.addView(TextView(this).apply {
                    text = "Error: $switchErr"
                    textSize = 13f
                    setTextColor(Color.parseColor("#B00020"))
                    setPadding(8, 8, 8, 8)
                })
            }
            val actionRow = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 12, 0, 0)
            }
            actionRow.addView(Button(this).apply {
                text = "Cancel"
                contentDescription = "account_select_dismiss"
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "accountSelectDismiss"))
                    currentStepLabel = "ui: accountSelectDismiss"
                    refreshUi()
                }
            })
            actionRow.addView(Button(this).apply {
                text = "Continue"
                contentDescription = "account_select_continue"
                isEnabled = acctSelect.optBoolean("continueEnabled", true)
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "accountSelectConfirm"))
                    currentStepLabel = "ui: accountSelectConfirm"
                    refreshUi()
                }
            })
            sheet.addView(actionRow)
            contentContainer.addView(sheet)
        }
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
        owner = PermalinkRoutingOwner(this)
        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            owner.mount(JSONObject())
            owner.dispatch(JSONObject().put("name", "appStarted"))
        }
        stepView = TextView(this).apply {
            text = "Element X permalink routing"
            textSize = 15f
            setPadding(0, 0, 0, 8)
        }
        contentContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 48, 32, 32)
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
