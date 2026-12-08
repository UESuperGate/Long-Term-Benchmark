package io.element.android.benchmark

import android.app.Activity
import android.graphics.Color
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.text.Editable
import android.text.TextWatcher
import android.view.View
import android.view.ViewGroup
import android.view.Window
import android.view.WindowInsets
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject

/** Launcher activity for Element X final (v26.10.1): renders interactive multi-account share UI bound to AppRootOwner. */
class MainActivity : Activity() {
    private lateinit var owner: AppRootOwner
    private lateinit var stepView: TextView
    private lateinit var contentContainer: LinearLayout
    private lateinit var searchInputView: EditText
    private val mainHandler = Handler(Looper.getMainLooper())
    private var currentStepLabel: String = "Ready"
    private var suppressTextEvents: Boolean = false

    fun pageOwner(): AppRootOwner = owner

    fun renderLiveState(stepLabel: String, @Suppress("UNUSED_PARAMETER") snapshotJson: String) {
        currentStepLabel = stepLabel
        refreshUi()
    }

    private fun makeControlButton(label: String, controlId: String, onClick: () -> Unit): Button =
        Button(this).apply {
            text = label
            contentDescription = controlId
            tag = controlId
            setOnClickListener { onClick() }
        }

    private fun refreshUi() {
        stepView.text = "Element X share (v26.10.1) · $currentStepLabel"
        (searchInputView.parent as? ViewGroup)?.removeView(searchInputView)
        contentContainer.removeAllViews()

        val snap = owner.snapshot()
        val latestSession = if (snap.isNull("latestSessionId")) "none" else snap.optString("latestSessionId")
        contentContainer.addView(TextView(this).apply {
            text = "Active: $latestSession"
            textSize = 13f
            setPadding(0, 4, 0, 6)
        })

        val backstack = snap.optJSONArray("backstack") ?: JSONArray()
        var verifyingSession: String? = null
        val routesText = buildString {
            for (i in 0 until backstack.length()) {
                val item = backstack.getJSONObject(i)
                if (i > 0) append(" -> ")
                val tgt = item.optString("target")
                append(tgt)
                val sid = item.optString("sessionId", "")
                if (sid.isNotEmpty() && !item.isNull("sessionId")) append("($sid)")
                val room = item.optString("roomId", "")
                if (room.isNotEmpty() && !item.isNull("roomId")) append("[$room]")
                if (i == backstack.length() - 1 && tgt == "OtherAccountSessionVerification") {
                    verifyingSession = sid
                }
            }
        }
        contentContainer.addView(TextView(this).apply {
            text = "Route: ${if (routesText.isEmpty()) "empty" else routesText}"
            textSize = 12f
            setPadding(12, 8, 12, 12)
            setBackgroundColor(Color.parseColor("#EEF2F7"))
        })

        verifyingSession?.let { sid ->
            contentContainer.addView(TextView(this).apply {
                text = "Verifying session: $sid"
                textSize = 13f
                setPadding(12, 10, 12, 10)
                setBackgroundColor(Color.parseColor("#FFF3CD"))
            })
        }

        val share = snap.optJSONObject("share")
        if (share != null && share.optString("status") == "failure") {
            val errCard = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(16, 12, 16, 12)
                setBackgroundColor(Color.parseColor("#FDECEC"))
            }
            errCard.addView(TextView(this).apply {
                text = "Share failed"
                textSize = 14f
                setTextColor(Color.parseColor("#B00020"))
            })
            errCard.addView(makeControlButton("Dismiss Error", "share_clear_error_btn") {
                owner.dispatch(JSONObject().put("name", "shareClearError"))
                currentStepLabel = "ui: shareClearError"
                refreshUi()
            })
            contentContainer.addView(errCard)
        }

        val roomSelect = snap.optJSONObject("roomSelect")
        if (roomSelect != null) {
            val sheet = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(16, 16, 16, 16)
                setBackgroundColor(Color.parseColor("#F5F8FF"))
            }
            val selectedAccount = roomSelect.optString("selectedAccount", "")
            val showSwitch = roomSelect.optBoolean("showAccountSwitch", false)
            val expanded = roomSelect.optBoolean("isAccountListExpanded", false)
            if (selectedAccount.isNotEmpty()) {
                sheet.addView(TextView(this).apply {
                    text = "Account: $selectedAccount"
                    textSize = 14f
                    setPadding(0, 0, 0, 6)
                })
            }

            if (showSwitch) {
                sheet.addView(makeControlButton(
                    if (expanded) "Hide accounts ▲" else "Switch account ▼",
                    "room_select_account_toggle",
                ) {
                    owner.dispatch(JSONObject().put("name", "roomSelectToggleAccountList"))
                    currentStepLabel = "ui: roomSelectToggleAccountList"
                    refreshUi()
                })
                val others = roomSelect.optJSONArray("otherAccounts") ?: JSONArray()
                val acctBox = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    setPadding(10, 8, 10, 8)
                    setBackgroundColor(Color.parseColor(if (expanded) "#DCE8FF" else "#EBF1FA"))
                }
                acctBox.addView(TextView(this).apply {
                    text = if (expanded) "Other accounts (expanded):" else "Quick switch:"
                    textSize = 12f
                    setPadding(0, 0, 0, 4)
                })
                for (i in 0 until others.length()) {
                    val uid = others.getString(i)
                    acctBox.addView(makeControlButton(uid, "room_select_account_row_$uid") {
                        owner.dispatch(JSONObject().put("name", "roomSelectSelectAccount").put("sessionId", uid))
                        currentStepLabel = "ui: select $uid"
                        refreshUi()
                    })
                }
                sheet.addView(acctBox)
            }

            val actionRow = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 8, 0, 8)
            }
            actionRow.addView(makeControlButton("Cancel", "room_select_cancel_btn") {
                owner.dispatch(JSONObject().put("name", "roomSelectCancel"))
                currentStepLabel = "ui: roomSelectCancel"
                refreshUi()
            })
            actionRow.addView(makeControlButton("Confirm", "room_select_confirm_btn") {
                owner.dispatch(JSONObject().put("name", "roomSelectConfirm"))
                currentStepLabel = "ui: roomSelectConfirm"
                refreshUi()
            })
            sheet.addView(actionRow)

            val query = roomSelect.optString("query", "")
            if (searchInputView.text.toString() != query && !searchInputView.isFocused) {
                suppressTextEvents = true
                searchInputView.setText(query)
                searchInputView.setSelection(query.length)
                suppressTextEvents = false
            } else if (query.isEmpty() && searchInputView.text.isNotEmpty() && !searchInputView.isFocused) {
                suppressTextEvents = true
                searchInputView.setText("")
                suppressTextEvents = false
            }

            val searchRow = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 4, 0, 8)
            }
            searchInputView.layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            searchRow.addView(searchInputView)
            searchRow.addView(makeControlButton("Clear", "room_select_search_clear_btn") {
                suppressTextEvents = true
                searchInputView.setText("")
                suppressTextEvents = false
                owner.dispatch(JSONObject().put("name", "roomSelectSearch").put("query", ""))
                currentStepLabel = "ui: roomSelectSearch clear"
                refreshUi()
            })
            sheet.addView(searchRow)

            val hasRoomListError = roomSelect.optBoolean("hasRoomListError", false)
            if (hasRoomListError) {
                sheet.addView(TextView(this).apply {
                    text = "Error: Could not load rooms for $selectedAccount"
                    textSize = 13f
                    setTextColor(Color.parseColor("#B00020"))
                    setPadding(8, 8, 8, 8)
                })
            } else {
                val selectedIds = HashSet<String>()
                val selArr = roomSelect.optJSONArray("selectedRoomIds") ?: JSONArray()
                for (i in 0 until selArr.length()) {
                    selectedIds.add(selArr.getString(i))
                }
                val resultObj = roomSelect.optJSONObject("result")
                val resultType = resultObj?.optString("type", "Initial") ?: "Initial"
                if (resultType == "NoResultsFound") {
                    sheet.addView(TextView(this).apply {
                        text = "No results found"
                        textSize = 13f
                        setPadding(8, 8, 8, 8)
                    })
                } else {
                    val roomsArr = roomSelect.optJSONArray("rooms") ?: JSONArray()
                    for (i in 0 until roomsArr.length()) {
                        val room = roomsArr.getJSONObject(i)
                        val rid = room.getString("roomId")
                        val rname = room.optString("name", rid)
                        val checked = selectedIds.contains(rid)
                        sheet.addView(makeControlButton(
                            "${if (checked) "[x]" else "[ ]"} $rname ($rid)",
                            "room_select_room_row_$rid",
                        ) {
                            owner.dispatch(JSONObject().put("name", "roomSelectToggleRoom").put("roomId", rid))
                            currentStepLabel = "ui: toggle $rid"
                            refreshUi()
                        })
                    }
                }
            }
            contentContainer.addView(sheet)
        } else if (searchInputView.text.isNotEmpty()) {
            suppressTextEvents = true
            searchInputView.setText("")
            suppressTextEvents = false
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
        owner = AppRootOwner(this)
        searchInputView = EditText(this).apply {
            hint = "Search rooms..."
            contentDescription = "room_select_search_input"
            tag = "room_select_search_input"
            showSoftInputOnFocus = false
            textSize = 14f
            setPadding(12, 10, 12, 10)
            setBackgroundColor(Color.WHITE)
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
                override fun afterTextChanged(s: Editable?) {
                    if (suppressTextEvents) return
                    val q = s?.toString() ?: ""
                    owner.dispatch(JSONObject().put("name", "roomSelectSearch").put("query", q))
                    currentStepLabel = "ui: roomSelectSearch"
                    mainHandler.post { refreshUi() }
                }
            })
        }

        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            owner.mount(JSONObject())
            owner.dispatch(JSONObject().put("name", "appStarted"))
        }
        stepView = TextView(this).apply {
            text = "Element X share"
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
