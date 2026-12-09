package org.wordpress.benchmark

import android.app.Activity
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.text.TextUtils
import android.view.View
import android.view.Window
import android.view.WindowInsets
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject

/** Launcher activity (base 26.9): interactive legacy comments list UI bound to CommentsScreenOwner. */
class MainActivity : Activity() {
    private lateinit var owner: CommentsScreenOwner
    private lateinit var stepView: TextView
    private lateinit var headerContainer: LinearLayout
    private lateinit var listContainer: LinearLayout
    private var currentStepLabel: String = "Ready"

    fun pageOwner(): CommentsScreenOwner = owner

    fun renderLiveState(stepLabel: String, @Suppress("UNUSED_PARAMETER") snapshotJson: String) {
        currentStepLabel = stepLabel
        refreshUi()
    }

    private fun View.bindSemanticId(id: String) {
        contentDescription = id
        tag = id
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
        stepView.text = "WordPress comments (26.9 base) · $currentStepLabel"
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

        val legacy = snap.optJSONObject("legacy")
        if (screen == "legacy" && legacy != null) {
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
                listContainer.addView(TextView(this).apply {
                    text = "Loading..."
                    textSize = 12f
                    setPadding(4, 4, 4, 4)
                })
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
        } else {
            renderSnackbarBanner()
        }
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
