package org.wordpress.benchmark

import android.app.Activity
import android.graphics.Color
import android.os.Build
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

/** Launcher activity for WordPress final (27.7): renders interactive Posts screen controls bound to PostsScreenOwner. */
class MainActivity : Activity() {
    private lateinit var owner: PostsScreenOwner
    private lateinit var stepView: TextView
    private lateinit var contentContainer: LinearLayout
    private lateinit var searchInputView: EditText
    private val mainHandler = Handler(Looper.getMainLooper())
    private var currentStepLabel: String = "Ready"
    private var activeTab: String = "PUBLISHED"
    private var searchTab: String = "PUBLISHED"
    private var suppressTextEvents: Boolean = false

    fun pageOwner(): PostsScreenOwner = owner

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

    private fun compactButton(
        label: String,
        semanticId: String,
        enabled: Boolean = true,
        weight: Float? = null,
        onClick: () -> Unit,
    ): Button = Button(this).apply {
        text = label
        textSize = 11f
        isAllCaps = false
        isEnabled = enabled
        minHeight = 0
        minimumHeight = 0
        minWidth = 0
        minimumWidth = 0
        setPadding(12, 8, 12, 8)
        if (weight != null) {
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, weight)
        }
        bindSemanticId(semanticId)
        setOnClickListener { onClick() }
    }

    private fun dispatchAndRefresh(event: JSONObject, label: String) {
        owner.dispatch(event)
        currentStepLabel = label
        refreshUi()
    }

    private fun refreshUi() {
        stepView.text = "WordPress Posts (27.7 final) · $currentStepLabel"
        detachParent(searchInputView)
        contentContainer.removeAllViews()

        val snap = owner.snapshot()
        val screen = if (snap.isNull("screen")) "" else snap.optString("screen", "")
        val rs = snap.optJSONObject("rs")
        val legacy = snap.optJSONObject("legacy")
        val isSearchActive = rs?.optBoolean("isSearchActive", false) == true
        val displayTab = if (isSearchActive) searchTab else activeTab

        // Top action bar
        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 4, 0, 6)
        }
        topRow.addView(compactButton("Open Posts", "wp_open_posts") {
            activeTab = "PUBLISHED"
            searchTab = "PUBLISHED"
            dispatchAndRefresh(JSONObject().put("name", "openPosts"), "ui: openPosts")
        })
        val densityStr = if (rs == null || rs.isNull("density")) "none" else rs.optString("density")
        val filterStr = rs?.optString("authorFilter", "EVERYONE") ?: "EVERYONE"
        topRow.addView(TextView(this).apply {
            text = "  screen=${if (screen.isEmpty()) "none" else screen} | density=$densityStr | filter=$filterStr"
            textSize = 11f
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        })
        if (screen == "rs") {
            topRow.addView(compactButton("+ New", "create_post_btn") {
                dispatchAndRefresh(JSONObject().put("name", "createNewPost"), "ui: createNewPost")
            })
        }
        contentContainer.addView(topRow)

        if (screen.isNotEmpty()) {
            val tabsRow = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 2, 0, 2)
            }
            val refreshRow = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 0, 0, 6)
            }
            val tabDefs = listOf(
                "PUBLISHED" to "Pub",
                "DRAFTS" to "Drafts",
                "SCHEDULED" to "Sched",
                "TRASHED" to "Trash",
            )
            for ((tabKey, shortLabel) in tabDefs) {
                val marker = if (displayTab == tabKey) "*" else ""
                tabsRow.addView(compactButton("$marker$shortLabel", "tab_$tabKey", weight = 1f) {
                    activeTab = tabKey
                    dispatchAndRefresh(
                        JSONObject().put("name", "selectTab").put("tab", tabKey),
                        "ui: selectTab $tabKey",
                    )
                })
                refreshRow.addView(compactButton("↻ $shortLabel", "refresh_tab_$tabKey", weight = 1f) {
                    dispatchAndRefresh(
                        JSONObject().put("name", "pullToRefresh").put("tab", tabKey),
                        "ui: pullToRefresh $tabKey",
                    )
                })
            }
            contentContainer.addView(tabsRow)
            contentContainer.addView(refreshRow)
        }

        // Snackbar banner
        val snackbar = snap.optJSONObject("lastSnackbar")
        if (snackbar != null) {
            val sbCard = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(12, 8, 12, 8)
                setBackgroundColor(Color.parseColor("#323232"))
            }
            sbCard.addView(TextView(this).apply {
                text = snackbar.optString("message", "")
                setTextColor(Color.WHITE)
                textSize = 11f
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
            if (!snackbar.isNull("actionLabel")) {
                val label = snackbar.optString("actionLabel", "retry")
                sbCard.addView(compactButton(label, "snackbar_action_btn") {
                    dispatchAndRefresh(JSONObject().put("name", "snackbarAction"), "ui: snackbarAction")
                })
            }
            contentContainer.addView(sbCard)
        }

        if (screen == "rs" && rs != null) {
            val toolbar = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 4, 0, 4)
            }
            if (!isSearchActive) {
                toolbar.addView(compactButton("Search", "search_open_btn") {
                    searchTab = activeTab
                    dispatchAndRefresh(JSONObject().put("name", "openSearch"), "ui: openSearch")
                })
            }
            toolbar.addView(compactButton("Density", "density_toggle_btn") {
                dispatchAndRefresh(
                    JSONObject().put("name", "toggleDensity").put("tab", displayTab),
                    "ui: toggleDensity",
                )
            })
            if (rs.optBoolean("isAuthorFilterSupported", false)) {
                val curFilter = rs.optString("authorFilter", "EVERYONE")
                toolbar.addView(compactButton(
                    if (curFilter == "EVERYONE") "*All" else "All",
                    "author_filter_EVERYONE",
                ) {
                    dispatchAndRefresh(
                        JSONObject().put("name", "selectAuthorFilter").put("selection", "EVERYONE").put("tab", displayTab),
                        "ui: authorFilter EVERYONE",
                    )
                })
                toolbar.addView(compactButton(
                    if (curFilter == "ME") "*Me" else "Me",
                    "author_filter_ME",
                ) {
                    dispatchAndRefresh(
                        JSONObject().put("name", "selectAuthorFilter").put("selection", "ME").put("tab", displayTab),
                        "ui: authorFilter ME",
                    )
                })
            }
            contentContainer.addView(toolbar)

            if (isSearchActive) {
                val searchCard = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    setPadding(10, 8, 10, 8)
                    setBackgroundColor(Color.parseColor("#EEF4FF"))
                }
                val scopeRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                for (tabKey in listOf("PUBLISHED", "DRAFTS", "SCHEDULED", "TRASHED")) {
                    val mark = if (searchTab == tabKey) "*" else ""
                    scopeRow.addView(compactButton("$mark$tabKey", "search_tab_$tabKey", weight = 1f) {
                        searchTab = tabKey
                        currentStepLabel = "ui: searchScope $tabKey"
                        refreshUi()
                    })
                }
                searchCard.addView(scopeRow)
                val query = rs.optString("searchQuery", "")
                if (searchInputView.text.toString() != query && !searchInputView.isFocused) {
                    suppressTextEvents = true
                    searchInputView.setText(query)
                    searchInputView.setSelection(query.length)
                    suppressTextEvents = false
                }
                searchCard.addView(searchInputView)
                val searchBtns = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                searchBtns.addView(compactButton("Clear", "search_clear_btn") {
                    suppressTextEvents = true
                    searchInputView.setText("")
                    suppressTextEvents = false
                    dispatchAndRefresh(
                        JSONObject().put("name", "typeSearch").put("query", "").put("tab", searchTab),
                        "ui: clearSearch",
                    )
                })
                searchBtns.addView(compactButton("Close", "search_close_btn") {
                    suppressTextEvents = true
                    searchInputView.setText("")
                    suppressTextEvents = false
                    dispatchAndRefresh(
                        JSONObject().put("name", "closeSearch").put("tab", searchTab),
                        "ui: closeSearch",
                    )
                })
                searchCard.addView(searchBtns)
                contentContainer.addView(searchCard)
            } else if (searchInputView.text.isNotEmpty()) {
                suppressTextEvents = true
                searchInputView.setText("")
                suppressTextEvents = false
            }

            if (rs.optBoolean("isOpeningPost", false)) {
                val openBanner = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(10, 8, 10, 8)
                    setBackgroundColor(Color.parseColor("#FFF3CD"))
                }
                openBanner.addView(TextView(this).apply {
                    text = "Opening post..."
                    textSize = 12f
                    layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                })
                openBanner.addView(compactButton("Cancel", "cancel_opening_post_btn") {
                    dispatchAndRefresh(JSONObject().put("name", "cancelOpeningPost"), "ui: cancelOpeningPost")
                })
                contentContainer.addView(openBanner)
            }

            val pending = rs.optJSONObject("pendingConfirmation")
            if (pending != null) {
                val dlg = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    setPadding(12, 10, 12, 10)
                    setBackgroundColor(Color.parseColor("#FDECEA"))
                }
                val pType = pending.optString("type", "")
                val pId = pending.optLong("postId", 0L)
                dlg.addView(TextView(this).apply {
                    text = "Confirm $pType for post #$pId?"
                    textSize = 12f
                })
                val dlgBtns = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                dlgBtns.addView(compactButton("Dismiss", "dismiss_pending_action_btn", weight = 1f) {
                    dispatchAndRefresh(JSONObject().put("name", "dismissPendingAction"), "ui: dismissPendingAction")
                })
                dlgBtns.addView(compactButton("Confirm", "confirm_pending_action_btn", weight = 1f) {
                    dispatchAndRefresh(JSONObject().put("name", "confirmPendingAction"), "ui: confirmPendingAction")
                })
                dlg.addView(dlgBtns)
                contentContainer.addView(dlg)
            }

            val tabsObj = rs.optJSONObject("tabs") ?: JSONObject()
            val tabState = tabsObj.optJSONObject(displayTab)
            if (tabState != null) {
                val errStr = if (tabState.isNull("error")) "" else tabState.optString("error", "")
                contentContainer.addView(TextView(this).apply {
                    text = "$displayTab: loading=${tabState.optBoolean("isLoading")} refreshing=${tabState.optBoolean("isRefreshing")} more=${tabState.optBoolean("canLoadMore")}${if (errStr.isNotEmpty()) " err=$errStr" else ""}"
                    textSize = 11f
                    setPadding(0, 4, 0, 4)
                })
                val items = tabState.optJSONArray("items") ?: JSONArray()
                for (i in 0 until items.length()) {
                    val item = items.getJSONObject(i)
                    val rid = item.getLong("remoteId")
                    val title = item.optString("title", "").ifEmpty { "#$rid" }
                    val author = if (item.isNull("authorDisplayName")) "" else " · ${item.optString("authorDisplayName")}"
                    val statusLbl = if (item.isNull("statusLabel")) "" else " [${item.optString("statusLabel")}]"
                    val metrics = when {
                        item.optBoolean("areMetricsPending", false) -> " · metrics..."
                        !item.isNull("commentCount") || !item.isNull("viewCount") ->
                            " · V:${if (item.isNull("viewCount")) "-" else item.optLong("viewCount")} C:${if (item.isNull("commentCount")) "-" else item.optLong("commentCount")}"
                        else -> ""
                    }
                    contentContainer.addView(compactButton(
                        "$title (#$rid)$statusLbl$author$metrics",
                        "post_row_$rid",
                    ) {
                        dispatchAndRefresh(
                            JSONObject().put("name", "openPost").put("postId", rid).put("tab", displayTab),
                            "ui: openPost $rid",
                        )
                    })
                    val quickActions = item.optJSONArray("quickActions") ?: JSONArray()
                    if (quickActions.length() > 0) {
                        val qaRow = LinearLayout(this).apply {
                            orientation = LinearLayout.HORIZONTAL
                            setPadding(8, 0, 0, 4)
                        }
                        for (q in 0 until quickActions.length()) {
                            val qa = quickActions.getString(q)
                            qaRow.addView(compactButton(qa, "post_quick_${rid}_$qa") {
                                if (qa == "EDIT") {
                                    dispatchAndRefresh(
                                        JSONObject().put("name", "openPost").put("postId", rid).put("tab", displayTab),
                                        "ui: quickEdit $rid",
                                    )
                                } else {
                                    dispatchAndRefresh(
                                        JSONObject().put("name", "postMenuAction").put("postId", rid).put("action", qa),
                                        "ui: quick $qa $rid",
                                    )
                                }
                            })
                        }
                        contentContainer.addView(qaRow)
                    }
                }
            }
            contentContainer.addView(compactButton("Load More", "load_more_btn") {
                dispatchAndRefresh(
                    JSONObject().put("name", "scrollToEnd").put("tab", displayTab),
                    "ui: scrollToEnd $displayTab",
                )
            })
        } else if (screen == "legacy" && legacy != null) {
            contentContainer.addView(TextView(this).apply {
                text = "Legacy list: loading=${legacy.optBoolean("isLoading")} hasMore=${legacy.optBoolean("hasMore")}"
                textSize = 11f
                setPadding(0, 4, 0, 4)
            })
            val postIds = legacy.optJSONArray("postIds") ?: JSONArray()
            for (i in 0 until postIds.length()) {
                val rid = postIds.getLong(i)
                contentContainer.addView(compactButton("Legacy Post #$rid", "post_row_$rid") {
                    dispatchAndRefresh(
                        JSONObject().put("name", "openPost").put("postId", rid).put("tab", activeTab),
                        "ui: openPost $rid",
                    )
                })
            }
            contentContainer.addView(compactButton("Load More", "load_more_btn") {
                dispatchAndRefresh(
                    JSONObject().put("name", "scrollToEnd").put("tab", activeTab),
                    "ui: scrollToEnd $activeTab",
                )
            })
        }
    }

    /** targetSdk 37 lays out edge-to-edge, so the root must inset itself below the status bar. */
    private fun View.padForSystemBars() {
        if (Build.VERSION.SDK_INT < 30) return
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
        owner = PostsScreenOwner(this)
        searchInputView = EditText(this).apply {
            hint = "Search posts..."
            bindSemanticId("search_input")
            showSoftInputOnFocus = false
            textSize = 13f
            setPadding(10, 8, 10, 8)
            setBackgroundColor(Color.WHITE)
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
                override fun afterTextChanged(s: Editable?) {
                    if (suppressTextEvents) return
                    val txt = s?.toString() ?: ""
                    owner.dispatch(
                        JSONObject().put("name", "typeSearch").put("query", txt).put("tab", searchTab)
                    )
                    currentStepLabel = "ui: typeSearch"
                    mainHandler.post { refreshUi() }
                }
            })
        }

        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            owner.mount(JSONObject())
            owner.dispatch(JSONObject().put("name", "openPosts"))
        }
        stepView = TextView(this).apply {
            text = "WordPress Posts"
            textSize = 14f
            setPadding(0, 0, 0, 6)
        }
        contentContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(24, 36, 24, 24)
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
