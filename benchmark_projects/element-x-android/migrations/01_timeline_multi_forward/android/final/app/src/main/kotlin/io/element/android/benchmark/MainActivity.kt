package io.element.android.benchmark

import android.app.Activity
import android.graphics.Color
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.text.Editable
import android.text.TextWatcher
import android.view.View
import android.view.Window
import android.view.WindowInsets
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject

/** Launcher activity for Element X final (v26.10.1): renders interactive timeline selection & forward UI controls. */
class MainActivity : Activity() {
    private lateinit var owner: ForwardFeatureOwner
    private lateinit var stepView: TextView
    private lateinit var contentContainer: LinearLayout
    private lateinit var searchInputView: EditText
    private val mainHandler = Handler(Looper.getMainLooper())
    private var currentStepLabel: String = "Ready"
    private var suppressTextEvents: Boolean = false

    fun pageOwner(): ForwardFeatureOwner = owner

    fun renderLiveState(stepLabel: String, @Suppress("UNUSED_PARAMETER") snapshotJson: String) {
        currentStepLabel = stepLabel
        refreshUi()
    }

    private fun View.bindSemanticId(id: String) {
        contentDescription = id
        tag = id
    }

    private fun detachParent(view: EditText) {
        (view.parent as? LinearLayout)?.removeView(view)
    }

    private fun compactButton(label: String, semanticId: String, enabled: Boolean = true, onClick: () -> Unit): Button =
        Button(this).apply {
            text = label
            textSize = 12f
            isAllCaps = false
            isEnabled = enabled
            minHeight = 0
            minimumHeight = 0
            setPadding(16, 10, 16, 10)
            bindSemanticId(semanticId)
            setOnClickListener { onClick() }
        }

    private fun refreshUi() {
        stepView.text = "Element X forward (v26.10.1) · $currentStepLabel"
        detachParent(searchInputView)
        contentContainer.removeAllViews()

        val snap = owner.snapshot()
        val screen = snap.optString("screen", "messages")
        val roomId = snap.optString("currentRoomId", "")

        contentContainer.addView(TextView(this).apply {
            text = "Room: $roomId · screen=$screen"
            textSize = 12f
            setPadding(0, 0, 0, 6)
        })

        val forward = snap.optJSONObject("forward")
        if (screen == "forward" && forward != null) {
            renderForwardScreen(forward)
        } else {
            if (searchInputView.text.isNotEmpty()) {
                suppressTextEvents = true
                searchInputView.setText("")
                suppressTextEvents = false
            }
            val timeline = snap.optJSONObject("timeline") ?: JSONObject()
            renderMessagesScreen(timeline)
        }
    }

    private fun renderMessagesScreen(timeline: JSONObject) {
        val selection = timeline.optJSONObject("selection") ?: JSONObject()
        val selectionActive = selection.optString("mode") == "active"
        val selectedArr = selection.optJSONArray("selectedEventIds") ?: JSONArray()
        val selectedSet = HashSet<String>()
        for (i in 0 until selectedArr.length()) selectedSet.add(selectedArr.getString(i))
        val selectedCount = timeline.optInt("selectedCount", selectedSet.size)

        if (selectionActive) {
            val selBar = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(8, 6, 8, 6)
                setBackgroundColor(Color.parseColor("#E8F0FE"))
            }
            selBar.addView(compactButton("Close", "selection_exit_btn") {
                owner.dispatch(JSONObject().put("name", "exitSelectionMode"))
                currentStepLabel = "ui: exitSelectionMode"
                refreshUi()
            })
            selBar.addView(TextView(this).apply {
                text = "  $selectedCount selected"
                textSize = 13f
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
            selBar.addView(compactButton("Forward ($selectedCount)", "selection_confirm_btn", enabled = selectedCount > 0) {
                owner.dispatch(JSONObject().put("name", "confirmSelectionAction"))
                currentStepLabel = "ui: confirmSelectionAction"
                refreshUi()
            })
            contentContainer.addView(selBar)
        }

        val items = timeline.optJSONArray("items") ?: JSONArray()
        for (i in 0 until items.length()) {
            val item = items.getJSONObject(i)
            val label = item.optString("label", item.optString("identifier", ""))
            val eventId = if (item.isNull("eventId")) "" else item.optString("eventId", "")
            val canForward = item.optBoolean("canBeForwarded", false)

            if (selectionActive && eventId.isNotEmpty() && canForward) {
                val isSelected = selectedSet.contains(eventId)
                contentContainer.addView(compactButton(
                    label = "${if (isSelected) "[x]" else "[ ]"} $label ($eventId)",
                    semanticId = "timeline_message_$eventId",
                ) {
                    owner.dispatch(JSONObject().put("name", "toggleSelection").put("eventId", eventId))
                    currentStepLabel = "ui: toggleSelection $eventId"
                    refreshUi()
                })
            } else if (!selectionActive && eventId.isNotEmpty() && canForward) {
                val row = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(6, 2, 6, 2)
                    setBackgroundColor(Color.parseColor("#F5F7FA"))
                }
                row.addView(TextView(this).apply {
                    text = "$label ($eventId)"
                    textSize = 12f
                    layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                    setPadding(4, 4, 8, 4)
                })
                row.addView(compactButton("Forward", "message_action_forward_$eventId") {
                    owner.dispatch(JSONObject().put("name", "messageActionForward").put("eventId", eventId))
                    currentStepLabel = "ui: messageActionForward $eventId"
                    refreshUi()
                })
                contentContainer.addView(row)
            } else {
                contentContainer.addView(TextView(this).apply {
                    text = label
                    textSize = 11f
                    setTextColor(Color.parseColor("#666666"))
                    setPadding(8, 3, 8, 3)
                })
            }
        }
    }

    private fun renderForwardScreen(forward: JSONObject) {
        val roomSelect = forward.optJSONObject("roomSelect") ?: JSONObject()
        val eventIds = forward.optJSONArray("eventIds") ?: JSONArray()
        val selectedArr = roomSelect.optJSONArray("selectedRoomIds") ?: JSONArray()
        val selectedSet = HashSet<String>()
        for (i in 0 until selectedArr.length()) selectedSet.add(selectedArr.getString(i))
        val canSelectMore = roomSelect.optBoolean("canSelectMoreRooms", true)
        val roomNames = roomSelect.optJSONObject("roomNames") ?: JSONObject()

        val bar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 4, 0, 8)
        }
        bar.addView(compactButton("Cancel", "room_select_cancel_btn") {
            owner.dispatch(JSONObject().put("name", "roomSelectCancel"))
            currentStepLabel = "ui: roomSelectCancel"
            refreshUi()
        })
        bar.addView(TextView(this).apply {
            text = "  Forward (${eventIds.length()})"
            textSize = 13f
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        })
        bar.addView(compactButton("Send (${selectedSet.size})", "room_select_confirm_btn", enabled = selectedSet.isNotEmpty()) {
            owner.dispatch(JSONObject().put("name", "roomSelectConfirm"))
            currentStepLabel = "ui: roomSelectConfirm"
            refreshUi()
        })
        contentContainer.addView(bar)

        val searchRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 4, 0, 8)
        }
        val query = roomSelect.optString("query", "")
        if (searchInputView.text.toString() != query && !searchInputView.isFocused) {
            suppressTextEvents = true
            searchInputView.setText(query)
            searchInputView.setSelection(query.length)
            suppressTextEvents = false
        }
        searchInputView.layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        searchRow.addView(searchInputView)
        searchRow.addView(compactButton("Clear", "room_select_search_clear_btn") {
            suppressTextEvents = true
            searchInputView.setText("")
            suppressTextEvents = false
            owner.dispatch(JSONObject().put("name", "roomSelectSearch").put("query", ""))
            currentStepLabel = "ui: roomSelectSearch clear"
            refreshUi()
        })
        contentContainer.addView(searchRow)

        val action = forward.optJSONObject("action") ?: JSONObject()
        if (action.optString("status") == "failure") {
            val errCard = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(12, 8, 12, 8)
                setBackgroundColor(Color.parseColor("#FFEBEE"))
            }
            val failed = action.optJSONArray("failedRoomIds") ?: JSONArray()
            errCard.addView(TextView(this).apply {
                text = "Forward failed: $failed"
                textSize = 12f
                setTextColor(Color.parseColor("#B00020"))
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
            errCard.addView(compactButton("OK", "forward_error_clear_btn") {
                owner.dispatch(JSONObject().put("name", "clearForwardError"))
                currentStepLabel = "ui: clearForwardError"
                refreshUi()
            })
            contentContainer.addView(errCard)
        }

        val suggestions = roomSelect.optJSONArray("suggestionRoomIds") ?: JSONArray()
        if (suggestions.length() > 0) {
            contentContainer.addView(TextView(this).apply {
                text = "Suggestions"
                textSize = 12f
                setPadding(4, 6, 4, 4)
            })
            for (i in 0 until suggestions.length()) {
                val rid = suggestions.getString(i)
                val name = roomNames.optString(rid, rid)
                val isSelected = selectedSet.contains(rid)
                contentContainer.addView(compactButton(
                    label = "${if (isSelected) "[x]" else "[ ]"} $name ($rid)",
                    semanticId = "room_select_row_$rid",
                    enabled = isSelected || canSelectMore,
                ) {
                    owner.dispatch(JSONObject().put("name", "roomSelectToggleRoom").put("roomId", rid))
                    currentStepLabel = "ui: roomSelectToggleRoom $rid"
                    refreshUi()
                })
            }
        }

        val result = roomSelect.optJSONObject("result") ?: JSONObject()
        when (result.optString("type")) {
            "NoResultsFound" -> contentContainer.addView(TextView(this).apply {
                text = "No results found"
                textSize = 12f
                setPadding(8, 8, 8, 8)
            })
            "Results" -> {
                val roomIds = result.optJSONArray("roomIds") ?: JSONArray()
                if (roomIds.length() > 0) {
                    contentContainer.addView(TextView(this).apply {
                        text = "Rooms"
                        textSize = 12f
                        setPadding(4, 6, 4, 4)
                    })
                }
                for (i in 0 until roomIds.length()) {
                    val rid = roomIds.getString(i)
                    val name = roomNames.optString(rid, rid)
                    val isSelected = selectedSet.contains(rid)
                    contentContainer.addView(compactButton(
                        label = "${if (isSelected) "[x]" else "[ ]"} $name ($rid)",
                        semanticId = "room_select_row_$rid",
                        enabled = isSelected || canSelectMore,
                    ) {
                        owner.dispatch(JSONObject().put("name", "roomSelectToggleRoom").put("roomId", rid))
                        currentStepLabel = "ui: roomSelectToggleRoom $rid"
                        refreshUi()
                    })
                }
            }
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
        owner = ForwardFeatureOwner(this)
        searchInputView = EditText(this).apply {
            hint = "Search rooms..."
            showSoftInputOnFocus = false
            isSingleLine = true
            textSize = 13f
            setPadding(12, 8, 12, 8)
            setBackgroundColor(Color.WHITE)
            bindSemanticId("room_select_search_input")
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
                override fun afterTextChanged(s: Editable?) {
                    if (suppressTextEvents) return
                    owner.dispatch(JSONObject().put("name", "roomSelectSearch").put("query", s?.toString() ?: ""))
                    currentStepLabel = "ui: roomSelectSearch"
                    mainHandler.post { refreshUi() }
                }
            })
        }

        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            owner.mount(JSONObject().put("currentRoomId", "!room:example.org"))
        }
        stepView = TextView(this).apply {
            text = "Element X forward"
            textSize = 15f
            setPadding(0, 0, 0, 8)
        }
        contentContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(24, 36, 24, 24)
            addView(stepView)
            addView(ScrollView(this@MainActivity).apply { addView(contentContainer) })
        }
        container.padForSystemBars()
        setContentView(container)
        if (!managed) {
            currentStepLabel = "preview"
            refreshUi()
        }
    }
}
