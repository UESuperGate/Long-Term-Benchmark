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

/** Launcher activity for Element X base (v26.10.1): renders interactive UI controls bound to PermalinkRoutingOwner. */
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

    private fun refreshUi() {
        stepView.text = "Element X permalink routing (v26.10.1 base) · $currentStepLabel"
        contentContainer.removeAllViews()
        val snap = owner.snapshot()

        // Top toolbar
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

        // Backstack summary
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
            }
        }
        contentContainer.addView(TextView(this).apply {
            text = "Route: ${if (routesText.isEmpty()) "empty" else routesText}"
            textSize = 12f
            setPadding(12, 8, 12, 12)
            setBackgroundColor(Color.parseColor("#EEF2F7"))
        })

        // v26.10.1 flat AccountSelect screen (no link pill, no expand toggle, no Continue button)
        val acctSelect = snap.optJSONObject("accountSelect")
        if (acctSelect != null) {
            val sheet = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(20, 20, 20, 20)
                setBackgroundColor(Color.parseColor("#FFF8EC"))
            }
            sheet.addView(TextView(this).apply {
                text = "Choose an account"
                textSize = 16f
                setPadding(0, 0, 0, 12)
            })
            val accounts = acctSelect.optJSONArray("accounts") ?: JSONArray()
            for (i in 0 until accounts.length()) {
                val u = accounts.getJSONObject(i)
                val uid = u.getString("userId")
                val dname = if (u.isNull("displayName")) uid else u.optString("displayName", uid)
                sheet.addView(Button(this).apply {
                    text = "$dname ($uid)"
                    contentDescription = "account_select_row_$uid"
                    setOnClickListener {
                        owner.dispatch(
                            JSONObject().put("name", "accountSelectSelectAccount").put("sessionId", uid)
                        )
                        currentStepLabel = "ui: select $uid"
                        refreshUi()
                    }
                })
            }
            sheet.addView(Button(this).apply {
                text = "Cancel"
                contentDescription = "account_select_dismiss"
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "accountSelectDismiss"))
                    currentStepLabel = "ui: dismiss"
                    refreshUi()
                }
            })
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
            text = "Element X permalink routing (base)"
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
