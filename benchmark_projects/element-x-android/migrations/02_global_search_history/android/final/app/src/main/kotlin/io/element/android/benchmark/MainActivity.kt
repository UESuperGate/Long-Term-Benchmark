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

/** Launcher activity for Element X final (v26.10.0): renders interactive global search, results, and history UI. */
class MainActivity : Activity() {
    private lateinit var owner: GlobalSearchOwner
    private lateinit var stepView: TextView
    private lateinit var contentContainer: LinearLayout
    private lateinit var queryInputView: EditText
    private val mainHandler = Handler(Looper.getMainLooper())
    private var currentStepLabel: String = "Ready"
    private var suppressTextEvents: Boolean = false

    fun pageOwner(): GlobalSearchOwner = owner

    fun renderLiveState(stepLabel: String, @Suppress("UNUSED_PARAMETER") snapshotJson: String) {
        currentStepLabel = stepLabel
        refreshUi()
    }

    private fun View.bindControlId(id: String) {
        contentDescription = id
        tag = id
    }

    private fun detachParent(view: View) {
        (view.parent as? ViewGroup)?.removeView(view)
    }

    private fun dispatchUi(event: JSONObject, label: String) {
        owner.dispatch(event)
        currentStepLabel = label
        refreshUi()
    }

    private fun refreshUi() {
        stepView.text = "Element X search (v26.10.0) · $currentStepLabel"
        detachParent(queryInputView)
        contentContainer.removeAllViews()

        val snap = owner.snapshot()
        val isEnabled = snap.optBoolean("isEnabled", false)
        val isSearchActive = snap.optBoolean("isSearchActive", false)
        val query = snap.optString("query", "")
        val target = snap.optString("target", "ROOMS")

        // Header bar
        val headerRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 6, 0, 10)
        }
        headerRow.addView(TextView(this).apply {
            text = "MessageSearch=$isEnabled | Active=$isSearchActive"
            textSize = 12f
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        })
        headerRow.addView(Button(this).apply {
            text = if (isSearchActive) "Close Search" else "Open Search"
            bindControlId("search_visibility_toggle")
            setOnClickListener {
                queryInputView.clearFocus()
                dispatchUi(JSONObject().put("name", "toggleSearchVisibility"), "ui: toggleSearchVisibility")
            }
        })
        contentContainer.addView(headerRow)

        if (!isSearchActive) {
            queryInputView.clearFocus()
            if (queryInputView.text.isNotEmpty()) {
                suppressTextEvents = true
                queryInputView.setText("")
                suppressTextEvents = false
            }
            return
        }

        // Search bar
        if (queryInputView.text.toString() != query && !queryInputView.isFocused) {
            suppressTextEvents = true
            queryInputView.setText(query)
            queryInputView.setSelection(query.length)
            suppressTextEvents = false
        }
        val searchRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 4, 0, 8)
        }
        queryInputView.layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        searchRow.addView(queryInputView)
        searchRow.addView(Button(this).apply {
            text = "Clear"
            bindControlId("search_query_clear_btn")
            setOnClickListener {
                queryInputView.clearFocus()
                suppressTextEvents = true
                queryInputView.setText("")
                suppressTextEvents = false
                dispatchUi(JSONObject().put("name", "clearQuery"), "ui: clearQuery")
            }
        })
        searchRow.addView(Button(this).apply {
            text = "Search"
            bindControlId("search_submit_btn")
            setOnClickListener {
                dispatchUi(JSONObject().put("name", "submitSearch"), "ui: submitSearch")
            }
        })
        contentContainer.addView(searchRow)

        // Target selector
        val targetRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 10)
        }
        targetRow.addView(Button(this).apply {
            text = if (target == "ROOMS") "[Rooms]" else "Rooms"
            bindControlId("search_target_ROOMS")
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            setOnClickListener {
                dispatchUi(JSONObject().put("name", "selectTarget").put("target", "ROOMS"), "ui: selectTarget ROOMS")
            }
        })
        targetRow.addView(Button(this).apply {
            text = if (target == "MESSAGES") "[Messages]" else "Messages"
            bindControlId("search_target_MESSAGES")
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            setOnClickListener {
                dispatchUi(JSONObject().put("name", "selectTarget").put("target", "MESSAGES"), "ui: selectTarget MESSAGES")
            }
        })
        contentContainer.addView(targetRow)

        // Search results
        val results = snap.optJSONObject("results") ?: JSONObject()
        val status = results.optString("status", "uninitialized")
        if (status == "loading") {
            contentContainer.addView(TextView(this).apply {
                text = "Searching..."
                textSize = 13f
                setPadding(8, 8, 8, 8)
            })
        } else if (status == "success") {
            val type = results.optString("type", "")
            val resultsCard = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(12, 12, 12, 12)
                setBackgroundColor(Color.parseColor("#F5F8FF"))
            }
            if (type == "rooms") {
                val roomItems = results.optJSONArray("roomItems")
                val roomIds = results.optJSONArray("roomIds") ?: JSONArray()
                val count = roomItems?.length() ?: roomIds.length()
                resultsCard.addView(TextView(this).apply {
                    text = "Rooms ($count)"
                    textSize = 13f
                    setPadding(0, 0, 0, 6)
                })
                for (i in 0 until count) {
                    val obj = roomItems?.optJSONObject(i)
                    val rid = obj?.optString("roomId") ?: roomIds.getString(i)
                    val rname = obj?.optString("name", rid) ?: rid
                    resultsCard.addView(Button(this).apply {
                        text = "$rname ($rid)"
                        bindControlId("search_room_result_$rid")
                        setOnClickListener {
                            dispatchUi(JSONObject().put("name", "openRoomResult").put("roomId", rid), "ui: openRoomResult $rid")
                        }
                    })
                }
            } else if (type == "messages") {
                val msgItems = results.optJSONArray("messageItems") ?: JSONArray()
                resultsCard.addView(TextView(this).apply {
                    text = "Messages (${msgItems.length()})"
                    textSize = 13f
                    setPadding(0, 0, 0, 6)
                })
                for (i in 0 until msgItems.length()) {
                    val obj = msgItems.getJSONObject(i)
                    val rid = obj.getString("roomId")
                    val eid = obj.getString("eventId")
                    val body = obj.optString("body", eid)
                    val rname = obj.optString("roomName", rid)
                    resultsCard.addView(Button(this).apply {
                        text = "$rname: $body ($eid)"
                        bindControlId("search_message_result_${rid}_${eid}")
                        setOnClickListener {
                            dispatchUi(
                                JSONObject()
                                    .put("name", "openMessageResult")
                                    .put("roomId", rid)
                                    .put("eventId", eid),
                                "ui: openMessageResult $eid",
                            )
                        }
                    })
                }
            }
            contentContainer.addView(resultsCard)
        }

        // Recent searches (history)
        val history = snap.optJSONObject("history") ?: JSONObject()
        val historyItems = history.optJSONArray("items") ?: JSONArray()
        if (history.optString("status") == "success" && historyItems.length() > 0) {
            val historyCard = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(12, 12, 12, 12)
                setBackgroundColor(Color.parseColor("#F0F7F4"))
            }
            val hHeader = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 0, 0, 6)
            }
            hHeader.addView(TextView(this).apply {
                text = "Recent searches (${historyItems.length()})"
                textSize = 13f
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
            hHeader.addView(Button(this).apply {
                text = "Clear all"
                bindControlId("search_history_clear_btn")
                setOnClickListener {
                    dispatchUi(JSONObject().put("name", "clearHistory"), "ui: clearHistory")
                }
            })
            historyCard.addView(hHeader)

            for (i in 0 until historyItems.length()) {
                val entry = historyItems.getJSONObject(i)
                val kind = entry.getString("kind")
                val row = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                }
                if (kind == "query") {
                    val term = entry.getString("term")
                    row.addView(Button(this).apply {
                        text = "Query: $term"
                        bindControlId("search_history_select_query__$term")
                        layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                        setOnClickListener {
                            queryInputView.clearFocus()
                            dispatchUi(
                                JSONObject().put("name", "selectHistoryItem").put("kind", "query").put("term", term),
                                "ui: selectHistoryItem query $term",
                            )
                        }
                    })
                    row.addView(Button(this).apply {
                        text = "×"
                        bindControlId("search_history_remove_query__$term")
                        setOnClickListener {
                            dispatchUi(
                                JSONObject().put("name", "removeHistoryItem").put("kind", "query").put("term", term),
                                "ui: removeHistoryItem query $term",
                            )
                        }
                    })
                } else {
                    val rid = entry.getString("roomId")
                    val rname = entry.optString("name", rid)
                    row.addView(Button(this).apply {
                        text = "Room: $rname ($rid)"
                        bindControlId("search_history_select_room_${rid}_")
                        layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                        setOnClickListener {
                            dispatchUi(
                                JSONObject().put("name", "selectHistoryItem").put("kind", "room").put("roomId", rid),
                                "ui: selectHistoryItem room $rid",
                            )
                        }
                    })
                    row.addView(Button(this).apply {
                        text = "×"
                        bindControlId("search_history_remove_room_${rid}_")
                        setOnClickListener {
                            dispatchUi(
                                JSONObject().put("name", "removeHistoryItem").put("kind", "room").put("roomId", rid),
                                "ui: removeHistoryItem room $rid",
                            )
                        }
                    })
                }
                historyCard.addView(row)
            }
            contentContainer.addView(historyCard)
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
        owner = GlobalSearchOwner(this)
        queryInputView = EditText(this).apply {
            hint = "Search rooms or messages..."
            bindControlId("search_query_input")
            showSoftInputOnFocus = false
            isSingleLine = true
            textSize = 14f
            setPadding(12, 10, 12, 10)
            setBackgroundColor(Color.WHITE)
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
                override fun afterTextChanged(s: Editable?) {
                    if (suppressTextEvents) return
                    val txt = s?.toString() ?: ""
                    owner.dispatch(JSONObject().put("name", "typeQuery").put("query", txt))
                    currentStepLabel = "ui: typeQuery"
                    mainHandler.post { refreshUi() }
                }
            })
        }

        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            owner.mount(JSONObject())
        }
        stepView = TextView(this).apply {
            text = "Element X search"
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
