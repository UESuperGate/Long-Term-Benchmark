package org.wordpress.benchmark

import android.app.Activity
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.text.Editable
import android.text.TextUtils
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

/** Launcher activity (final 27.0): interactive RS & legacy comments list UI bound to CommentsScreenOwner. */
class MainActivity : Activity() {
    private lateinit var owner: CommentsScreenOwner
    private lateinit var stepView: TextView
    private lateinit var headerContainer: LinearLayout
    private lateinit var listContainer: LinearLayout
    private lateinit var searchInputView: EditText
    private lateinit var selectIdInputView: EditText
    private val mainHandler = Handler(Looper.getMainLooper())
    private var currentStepLabel: String = "Ready"
    private var suppressTextEvents: Boolean = false

    fun pageOwner(): CommentsScreenOwner = owner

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
            textSize = 11f
            isAllCaps = false
            isEnabled = enabled
            minHeight = 0
            minimumHeight = 0
            minWidth = 0
            minimumWidth = 0
            setPadding(14, 8, 14, 8)
            bindSemanticId(semanticId)
            setOnClickListener { onClick() }
        }

    private fun legacyBatchActionsForTab(tab: String): List<String> = when (tab) {
        "PENDING" -> listOf("APPROVE", "SPAM", "TRASH")
        "APPROVED" -> listOf("UNAPPROVE", "SPAM", "TRASH")
        "SPAM" -> listOf("NOT_SPAM", "TRASH")
        "TRASHED" -> listOf("UNTRASH", "DELETE")
        else -> listOf("APPROVE", "UNAPPROVE", "SPAM", "TRASH")
    }

    private fun refreshUi() {
        stepView.text = "WordPress comments (27.0) · $currentStepLabel"
        detachParent(searchInputView)
        detachParent(selectIdInputView)
        headerContainer.removeAllViews()
        listContainer.removeAllViews()

        val snap = owner.snapshot()
        val screen = if (snap.isNull("screen")) null else snap.optString("screen", "")
        val currentTab = owner.uiCurrentTab()

        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 2, 0, 6)
        }
        topRow.addView(compactButton("Open Comments", "wp_open_comments_btn") {
            owner.dispatch(JSONObject().put("name", "openComments"))
            currentStepLabel = "ui: openComments"
            refreshUi()
        })
        topRow.addView(TextView(this).apply {
            text = "  screen=${screen ?: "none"} · tab=$currentTab"
            textSize = 12f
        })
        headerContainer.addView(topRow)

        val rs = snap.optJSONObject("rs")
        val legacy = snap.optJSONObject("legacy")
        if (screen == "rs" && rs != null) {
            renderRsScreen(rs, currentTab)
        } else if (screen == "legacy" && legacy != null) {
            clearSearchInputIfNonEmpty()
            renderLegacyScreen(legacy, currentTab)
        } else {
            clearSearchInputIfNonEmpty()
            renderSnackbarBanner()
        }
    }

    private fun clearSearchInputIfNonEmpty() {
        if (searchInputView.text.isNotEmpty()) {
            suppressTextEvents = true
            searchInputView.setText("")
            suppressTextEvents = false
        }
    }

    private fun renderRsScreen(rs: JSONObject, currentTab: String) {
        renderTabsRow(currentTab)

        val isSearchActive = rs.optBoolean("isSearchActive", false)
        val searchQuery = rs.optString("searchQuery", "")

        val actionRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 2, 0, 4)
        }
        actionRow.addView(compactButton("Refresh", "comments_pull_refresh_btn") {
            owner.dispatch(JSONObject().put("name", "pullToRefresh").put("tab", currentTab))
            currentStepLabel = "ui: pullToRefresh"
            refreshUi()
        })
        if (!isSearchActive) {
            actionRow.addView(compactButton("Search", "comments_open_search_btn") {
                owner.dispatch(JSONObject().put("name", "openSearch"))
                currentStepLabel = "ui: openSearch"
                refreshUi()
            })
        }
        headerContainer.addView(actionRow)

        val selectIdRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 2, 0, 4)
        }
        selectIdInputView.layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        selectIdRow.addView(selectIdInputView)
        selectIdRow.addView(compactButton("Sel ID", "comments_select_id_btn") {
            val idVal = selectIdInputView.text.toString().trim().toLongOrNull()
            selectIdInputView.setText("")
            if (idVal != null) {
                owner.dispatch(JSONObject().put("name", "longPressComment").put("commentId", idVal))
                currentStepLabel = "ui: longPressComment $idVal"
                refreshUi()
            }
        })
        headerContainer.addView(selectIdRow)

        if (isSearchActive) {
            if (searchInputView.text.toString() != searchQuery && !searchInputView.isFocused) {
                suppressTextEvents = true
                searchInputView.setText(searchQuery)
                searchInputView.setSelection(searchQuery.length)
                suppressTextEvents = false
            }
            val searchRow = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 2, 0, 4)
            }
            searchInputView.layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            searchRow.addView(searchInputView)
            searchRow.addView(compactButton("Clear", "comments_search_clear_btn") {
                suppressTextEvents = true
                searchInputView.setText("")
                suppressTextEvents = false
                owner.dispatch(JSONObject().put("name", "typeSearch").put("query", ""))
                currentStepLabel = "ui: typeSearch clear"
                refreshUi()
            })
            searchRow.addView(compactButton("Close", "comments_close_search_btn") {
                owner.dispatch(JSONObject().put("name", "closeSearch").put("tab", currentTab))
                currentStepLabel = "ui: closeSearch"
                refreshUi()
            })
            headerContainer.addView(searchRow)
        } else {
            clearSearchInputIfNonEmpty()
        }

        val selectedArr = rs.optJSONArray("selectedIds") ?: JSONArray()
        val selectedSet = HashSet<Long>()
        for (i in 0 until selectedArr.length()) selectedSet.add(selectedArr.getLong(i))
        if (selectedSet.isNotEmpty()) {
            val selHeader = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(8, 4, 8, 4)
                setBackgroundColor(Color.parseColor("#E8F0FE"))
            }
            selHeader.addView(compactButton("Clear", "comments_clear_selection_btn") {
                owner.dispatch(JSONObject().put("name", "clearSelection"))
                currentStepLabel = "ui: clearSelection"
                refreshUi()
            })
            selHeader.addView(TextView(this).apply {
                text = "  ${selectedSet.size} selected"
                textSize = 12f
            })
            headerContainer.addView(selHeader)

            val actionsArr = rs.optJSONArray("selectionActions") ?: JSONArray()
            val actionItems = mutableListOf<Pair<String, Boolean>>()
            for (i in 0 until actionsArr.length()) {
                val obj = actionsArr.getJSONObject(i)
                actionItems += obj.getString("action") to obj.optBoolean("enabled", true)
            }
            for (chunk in actionItems.chunked(3)) {
                val row = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(8, 2, 8, 4)
                    setBackgroundColor(Color.parseColor("#E8F0FE"))
                }
                for ((action, enabled) in chunk) {
                    row.addView(compactButton(action, "comments_batch_action_$action", enabled = enabled) {
                        owner.dispatch(JSONObject().put("name", "batchAction").put("action", action).put("tab", currentTab))
                        currentStepLabel = "ui: batchAction $action"
                        refreshUi()
                    })
                }
                headerContainer.addView(row)
            }
        }

        val pending = rs.optJSONObject("pendingConfirmation")
        if (pending != null) {
            val pendingAction = pending.optString("action", "")
            val count = pending.optJSONArray("commentIds")?.length() ?: 0
            val dlg = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(8, 6, 8, 6)
                setBackgroundColor(Color.parseColor("#FFF4E5"))
            }
            dlg.addView(TextView(this).apply {
                text = "Confirm $pendingAction ($count)? "
                textSize = 12f
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
            dlg.addView(compactButton("Confirm", "comments_confirm_pending_btn") {
                owner.dispatch(JSONObject().put("name", "confirmPendingAction").put("tab", currentTab))
                currentStepLabel = "ui: confirmPendingAction"
                refreshUi()
            })
            dlg.addView(compactButton("Cancel", "comments_dismiss_pending_btn") {
                owner.dispatch(JSONObject().put("name", "dismissPendingAction"))
                currentStepLabel = "ui: dismissPendingAction"
                refreshUi()
            })
            headerContainer.addView(dlg)
        }

        renderSnackbarBanner()

        val tabsObj = rs.optJSONObject("tabs") ?: JSONObject()
        val tabState = tabsObj.optJSONObject(currentTab)
        if (tabState != null) {
            if (tabState.optBoolean("isLoading", false)) {
                listContainer.addView(TextView(this).apply { text = "Loading..."; textSize = 12f; setPadding(4, 4, 4, 4) })
            }
            if (tabState.optBoolean("isRefreshing", false)) {
                listContainer.addView(TextView(this).apply { text = "Refreshing..."; textSize = 12f; setPadding(4, 4, 4, 4) })
            }
            if (tabState.optBoolean("isLoadingMore", false)) {
                listContainer.addView(TextView(this).apply { text = "Loading more..."; textSize = 12f; setPadding(4, 4, 4, 4) })
            }
            if (!tabState.isNull("error") && tabState.optString("error", "").isNotEmpty()) {
                listContainer.addView(TextView(this).apply {
                    text = "Error: ${tabState.optString("error")}"
                    textSize = 12f
                    setTextColor(Color.parseColor("#B00020"))
                    setPadding(4, 4, 4, 4)
                })
            }
        } else if (isSearchActive && searchQuery.trim().length < 3) {
            listContainer.addView(TextView(this).apply {
                text = "Type at least 3 characters to search"
                textSize = 12f
                setTextColor(Color.parseColor("#666666"))
                setPadding(4, 4, 4, 4)
            })
        }

        renderCommentRows(selectedSet)

        listContainer.addView(compactButton("Load More", "comments_load_more_btn") {
            owner.dispatch(JSONObject().put("name", "scrollToEnd").put("tab", currentTab))
            currentStepLabel = "ui: scrollToEnd"
            refreshUi()
        })
    }

    private fun renderLegacyScreen(legacy: JSONObject, currentTab: String) {
        renderTabsRow(currentTab)

        val actionRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 2, 0, 4)
        }
        actionRow.addView(compactButton("Refresh", "comments_pull_refresh_btn") {
            owner.dispatch(JSONObject().put("name", "pullToRefresh").put("tab", currentTab))
            currentStepLabel = "ui: pullToRefresh"
            refreshUi()
        })
        headerContainer.addView(actionRow)

        val selectedArr = legacy.optJSONArray("selectedIds") ?: JSONArray()
        val selectedSet = HashSet<Long>()
        for (i in 0 until selectedArr.length()) selectedSet.add(selectedArr.getLong(i))
        if (selectedSet.isNotEmpty()) {
            val selHeader = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(8, 4, 8, 4)
                setBackgroundColor(Color.parseColor("#E8F0FE"))
            }
            selHeader.addView(compactButton("Clear", "comments_clear_selection_btn") {
                owner.dispatch(JSONObject().put("name", "clearSelection"))
                currentStepLabel = "ui: clearSelection"
                refreshUi()
            })
            selHeader.addView(TextView(this).apply {
                text = "  ${selectedSet.size} selected"
                textSize = 12f
            })
            headerContainer.addView(selHeader)

            for (chunk in legacyBatchActionsForTab(currentTab).chunked(3)) {
                val row = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(8, 2, 8, 4)
                    setBackgroundColor(Color.parseColor("#E8F0FE"))
                }
                for (action in chunk) {
                    row.addView(compactButton(action, "comments_batch_action_$action") {
                        owner.dispatch(JSONObject().put("name", "batchAction").put("action", action).put("tab", currentTab))
                        currentStepLabel = "ui: batchAction $action"
                        refreshUi()
                    })
                }
                headerContainer.addView(row)
            }
        }

        if (!legacy.isNull("pendingConfirmation")) {
            val pendingName = legacy.optString("pendingConfirmation", "")
            val dlg = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(8, 6, 8, 6)
                setBackgroundColor(Color.parseColor("#FFF4E5"))
            }
            dlg.addView(TextView(this).apply {
                text = "Confirm $pendingName? "
                textSize = 12f
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
            dlg.addView(compactButton("Confirm", "comments_confirm_pending_btn") {
                owner.dispatch(JSONObject().put("name", "confirmPendingAction").put("tab", currentTab))
                currentStepLabel = "ui: confirmPendingAction"
                refreshUi()
            })
            dlg.addView(compactButton("Cancel", "comments_dismiss_pending_btn") {
                owner.dispatch(JSONObject().put("name", "dismissPendingAction"))
                currentStepLabel = "ui: dismissPendingAction"
                refreshUi()
            })
            headerContainer.addView(dlg)
        }

        renderSnackbarBanner()

        if (legacy.optBoolean("isLoading", false)) {
            listContainer.addView(TextView(this).apply { text = "Loading..."; textSize = 12f; setPadding(4, 4, 4, 4) })
        }
        if (!legacy.isNull("error") && legacy.optString("error", "").isNotEmpty()) {
            listContainer.addView(TextView(this).apply {
                text = "Error: ${legacy.optString("error")}"
                textSize = 12f
                setTextColor(Color.parseColor("#B00020"))
                setPadding(4, 4, 4, 4)
            })
        }

        renderCommentRows(selectedSet)

        listContainer.addView(compactButton("Load More", "comments_load_more_btn") {
            owner.dispatch(JSONObject().put("name", "scrollToEnd").put("tab", currentTab))
            currentStepLabel = "ui: scrollToEnd"
            refreshUi()
        })
    }

    private fun renderTabsRow(currentTab: String) {
        val tabsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 2, 0, 4)
        }
        val tabs = listOf("ALL" to "All", "PENDING" to "Pend", "APPROVED" to "Appr", "SPAM" to "Spam", "TRASHED" to "Trash")
        for ((tab, label) in tabs) {
            val active = tab == currentTab
            tabsRow.addView(compactButton(if (active) "[$label]" else label, "comments_tab_$tab") {
                owner.dispatch(JSONObject().put("name", "selectTab").put("tab", tab))
                currentStepLabel = "ui: selectTab $tab"
                refreshUi()
            })
        }
        headerContainer.addView(tabsRow)
    }

    private fun renderSnackbarBanner() {
        val sb = owner.uiSnackbar() ?: return
        val bar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(8, 6, 8, 6)
            setBackgroundColor(Color.parseColor("#323232"))
        }
        bar.addView(TextView(this).apply {
            text = sb.message
            textSize = 12f
            setTextColor(Color.WHITE)
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        })
        if (!sb.actionLabel.isNullOrEmpty()) {
            bar.addView(compactButton(sb.actionLabel, "comments_snackbar_action_btn") {
                owner.dispatch(JSONObject().put("name", "snackbarAction"))
                currentStepLabel = "ui: snackbarAction"
                refreshUi()
            })
        }
        headerContainer.addView(bar)
    }

    private fun renderCommentRows(selectedSet: Set<Long>) {
        val rows = owner.uiVisibleComments()
        if (rows.isEmpty()) {
            listContainer.addView(TextView(this).apply {
                text = "No comments"
                textSize = 12f
                setTextColor(Color.parseColor("#666666"))
                setPadding(4, 4, 4, 4)
            })
            return
        }
        for (row in rows) {
            val isSelected = selectedSet.contains(row.id)
            val rowView = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(12, 10, 12, 10)
                setBackgroundColor(if (isSelected) Color.parseColor("#DCE8FF") else Color.parseColor("#F5F7FA"))
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ).apply { setMargins(0, 0, 0, 6) }
                isClickable = true
                isLongClickable = true
                bindSemanticId("comment_row_${row.id}")
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "tapComment").put("commentId", row.id))
                    currentStepLabel = "ui: tapComment ${row.id}"
                    refreshUi()
                }
                setOnLongClickListener {
                    owner.dispatch(JSONObject().put("name", "longPressComment").put("commentId", row.id))
                    currentStepLabel = "ui: longPressComment ${row.id}"
                    refreshUi()
                    true
                }
                addView(TextView(this@MainActivity).apply {
                    text = "${if (isSelected) "[x] " else ""}#${row.id} ${row.author} (${row.status}): ${row.snippet}"
                    textSize = 12f
                    maxLines = 1
                    ellipsize = TextUtils.TruncateAt.END
                })
            }
            listContainer.addView(rowView)
        }
    }

    /** targetSdk 37 lays out edge-to-edge, so the root must inset itself below the status bar. */
    private fun View.padForSystemBars() {
        val left = paddingLeft
        val top = paddingTop
        val right = paddingRight
        val bottom = paddingBottom
        setOnApplyWindowInsetsListener { v, insets ->
            if (Build.VERSION.SDK_INT >= 30) {
                val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
                v.setPadding(left + bars.left, top + bars.top, right + bars.right, bottom + bars.bottom)
            }
            insets
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        owner = CommentsScreenOwner(this)
        searchInputView = EditText(this).apply {
            hint = "Search comments..."
            bindSemanticId("comments_search_input")
            showSoftInputOnFocus = false
            isSingleLine = true
            textSize = 13f
            setPadding(12, 8, 12, 8)
            setBackgroundColor(Color.WHITE)
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
                override fun afterTextChanged(s: Editable?) {
                    if (suppressTextEvents) return
                    owner.dispatch(JSONObject().put("name", "typeSearch").put("query", s?.toString() ?: ""))
                    currentStepLabel = "ui: typeSearch"
                    mainHandler.post { refreshUi() }
                }
            })
        }
        selectIdInputView = EditText(this).apply {
            hint = "Select comment ID..."
            bindSemanticId("comments_select_id_input")
            showSoftInputOnFocus = false
            isSingleLine = true
            textSize = 12f
            setPadding(10, 6, 10, 6)
            setBackgroundColor(Color.WHITE)
        }

        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            owner.mount(JSONObject())
            owner.dispatch(JSONObject().put("name", "openComments"))
        }
        stepView = TextView(this).apply {
            text = "WordPress comments"
            textSize = 14f
            setPadding(0, 0, 0, 4)
        }
        headerContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        listContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        val scroll = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f,
            )
            addView(listContainer)
        }
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(24, 36, 24, 24)
            addView(stepView)
            addView(headerContainer)
            addView(scroll)
        }
        root.padForSystemBars()
        setContentView(root)
        if (!managed) {
            currentStepLabel = "preview"
            refreshUi()
        }
    }
}
