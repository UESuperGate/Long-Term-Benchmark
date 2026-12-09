package org.wikipedia.benchmark

import android.app.Activity
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.text.Editable
import android.text.TextUtils
import android.text.TextWatcher
import android.view.KeyEvent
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

/** Launcher activity: owns SearchOwner and renders interactive real-UI controls for search, dialogs, page, and settings. */
class LauncherActivity : Activity() {
    private lateinit var owner: SearchOwner
    private lateinit var stepView: TextView
    private lateinit var contentContainer: LinearLayout
    private lateinit var queryInputView: EditText
    private lateinit var recentSearchInputView: EditText
    private lateinit var semanticFeedbackInputView: EditText
    private lateinit var feedbackDialogInputView: EditText
    private val mainHandler = Handler(Looper.getMainLooper())
    private var currentStepLabel: String = "Ready"
    private var suppressTextEvents: Boolean = false
    private var lastSyncedQuery: String = ""

    fun pageOwner(): SearchOwner = owner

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

    private fun makePersistentInput(id: String, hintText: String): EditText = EditText(this).apply {
        hint = hintText
        bindControlId(id)
        showSoftInputOnFocus = false
        isSingleLine = true
        maxLines = 1
        textSize = 13f
        setPadding(12, 8, 12, 8)
        setBackgroundColor(Color.WHITE)
    }

    private fun compactButton(
        label: String,
        semanticId: String,
        enabled: Boolean = true,
        onClick: () -> Unit,
    ): Button = Button(this).apply {
        text = label
        textSize = 12f
        isAllCaps = false
        isEnabled = enabled
        maxLines = 1
        ellipsize = TextUtils.TruncateAt.END
        minHeight = 0
        minimumHeight = 0
        minWidth = 0
        minimumWidth = 0
        setPadding(14, 8, 14, 8)
        bindControlId(semanticId)
        setOnClickListener { onClick() }
    }

    private fun compactText(label: String, size: Float = 12f, color: Int? = null): TextView = TextView(this).apply {
        text = label
        textSize = size
        maxLines = 1
        ellipsize = TextUtils.TruncateAt.END
        color?.let { setTextColor(it) }
    }

    private fun dispatchUi(event: JSONObject, label: String) {
        owner.dispatch(event)
        currentStepLabel = label
        refreshUi()
    }

    private fun handleSystemBack() {
        dispatchUi(JSONObject().put("name", "pressBack"), "ui: pressBack")
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.keyCode == KeyEvent.KEYCODE_BACK && event.action == KeyEvent.ACTION_UP) {
            handleSystemBack()
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        handleSystemBack()
    }

    private fun refreshUi() {
        stepView.text = "Wikipedia semantic search · $currentStepLabel"
        detachParent(queryInputView)
        detachParent(recentSearchInputView)
        detachParent(semanticFeedbackInputView)
        detachParent(feedbackDialogInputView)
        contentContainer.removeAllViews()

        val snap = owner.snapshot()
        val activityName = if (snap.isNull("activity")) "none" else snap.optString("activity", "none")

        // Top action bar
        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 2, 0, 6)
        }
        for (src in listOf("feed_bar", "search", "places")) {
            val label = when (src) {
                "feed_bar" -> "Feed"
                "places" -> "Places"
                else -> "Search"
            }
            topRow.addView(compactButton(label, "open_search_$src") {
                dispatchUi(JSONObject().put("name", "openSearch").put("invokeSource", src), "ui: openSearch $src")
            })
        }
        topRow.addView(compactButton("Settings", "open_settings_btn") {
            dispatchUi(JSONObject().put("name", "openSettings"), "ui: openSettings")
        })
        contentContainer.addView(topRow)

        contentContainer.addView(compactText("Activity: $activityName", 11f, Color.parseColor("#444444")))

        // Active snackbar banner
        val snackbar = snap.optJSONObject("activeSnackbar")
        if (snackbar != null) {
            val sbRow = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(10, 6, 10, 6)
                setBackgroundColor(Color.parseColor("#323232"))
            }
            val msg = if (snackbar.isNull("message")) "" else snackbar.optString("message", "")
            sbRow.addView(compactText(msg, 12f, Color.WHITE).apply {
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
            val actionLabel = if (snackbar.isNull("actionLabel")) "" else snackbar.optString("actionLabel", "")
            if (actionLabel.isNotEmpty()) {
                sbRow.addView(compactButton(actionLabel, "snackbar_action_btn") {
                    dispatchUi(JSONObject().put("name", "tapSnackbarAction"), "ui: tapSnackbarAction")
                })
            }
            contentContainer.addView(sbRow)
        }

        // Active dialog card (rendered near top so actions stay visible)
        val dialog = snap.optJSONObject("dialog")
        if (dialog != null) {
            renderDialog(dialog)
        }

        // Page screen
        val page = snap.optJSONObject("page")
        if (page != null && activityName == "PageActivity") {
            renderPageCard(page)
        }

        // Search screen
        val search = snap.optJSONObject("search")
        if (search != null) {
            renderSearchCard(search)
        } else {
            lastSyncedQuery = ""
            if (queryInputView.text.isNotEmpty()) {
                suppressTextEvents = true
                queryInputView.setText("")
                suppressTextEvents = false
            }
        }

        // Settings screen
        val settings = snap.optJSONObject("settings")
        if (settings != null) {
            renderSettingsCard(settings)
        }
    }

    private fun renderDialog(dialog: JSONObject) {
        val dtype = dialog.optString("type", "")
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(12, 10, 12, 10)
            setBackgroundColor(Color.parseColor("#EEF4FF"))
        }
        if (dtype == "semanticResults") {
            val status = dialog.optString("status", "loading")
            val lang = dialog.optString("languageCode", "")
            val dir = dialog.optString("layoutDirection", "ltr")
            val header = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            header.addView(compactText("Semantic Results [$status] ($lang/$dir)", 13f).apply {
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
            if (status == "error") {
                header.addView(compactButton("Retry", "semantic_results_retry_btn") {
                    dispatchUi(JSONObject().put("name", "retrySemanticSearch"), "ui: retrySemanticSearch")
                })
            }
            header.addView(compactButton("Close", "semantic_results_close_btn") {
                dispatchUi(JSONObject().put("name", "closeSemanticResults"), "ui: closeSemanticResults")
            })
            card.addView(header)

            val results = dialog.optJSONArray("results") ?: JSONArray()
            for (i in 0 until results.length()) {
                val r = results.getJSONObject(i)
                val title = r.optString("title", "")
                val sec = if (r.isNull("sectionTitle")) "" else r.optString("sectionTitle", "")
                val label = if (sec.isNotEmpty()) "$title · $sec" else title
                card.addView(compactButton(label, "semantic_result_$i") {
                    dispatchUi(JSONObject().put("name", "tapSemanticResult").put("index", i), "ui: tapSemanticResult $i")
                })
            }

            val fb = dialog.optJSONObject("feedback")
            if (fb != null && fb.optBoolean("isVisible", false)) {
                val fbRow = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(0, 6, 0, 4)
                }
                val ratingVal = if (fb.isNull("isPositive")) null else fb.optBoolean("isPositive")
                fbRow.addView(compactButton(
                    if (ratingVal == true) "[Helpful]" else "Helpful",
                    "semantic_feedback_rate_true",
                ) {
                    dispatchUi(
                        JSONObject().put("name", "rateSemanticFeedback").put("isPositive", true),
                        "ui: rateSemanticFeedback true",
                    )
                })
                fbRow.addView(compactButton(
                    if (ratingVal == false) "[Not helpful]" else "Not helpful",
                    "semantic_feedback_rate_false",
                ) {
                    dispatchUi(
                        JSONObject().put("name", "rateSemanticFeedback").put("isPositive", false),
                        "ui: rateSemanticFeedback false",
                    )
                })
                card.addView(fbRow)

                val submitRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                semanticFeedbackInputView.layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                submitRow.addView(semanticFeedbackInputView)
                submitRow.addView(compactButton("Submit", "semantic_feedback_submit_btn") {
                    val txt = semanticFeedbackInputView.text?.toString() ?: ""
                    semanticFeedbackInputView.setText("")
                    dispatchUi(
                        JSONObject().put("name", "submitSemanticFeedback").put("text", txt),
                        "ui: submitSemanticFeedback",
                    )
                })
                card.addView(submitRow)
            }
        } else if (dtype == "semanticInfo") {
            val lang = dialog.optString("languageCode", "")
            val sample = dialog.optString("sampleTitle", "")
            card.addView(compactText("About Semantic Search ($lang) · $sample", 13f))
            val btnRow = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 6, 0, 0)
            }
            btnRow.addView(compactButton("Learn more", "info_learn_more_btn") {
                dispatchUi(JSONObject().put("name", "tapInfoLearnMore"), "ui: tapInfoLearnMore")
            })
            btnRow.addView(compactButton("Close", "info_close_btn") {
                dispatchUi(JSONObject().put("name", "closeInfoDialog"), "ui: closeInfoDialog")
            })
            card.addView(btnRow)
        } else if (dtype == "semanticFeedback") {
            val rating = if (dialog.isNull("selectedRating")) "none" else dialog.optBoolean("selectedRating").toString()
            card.addView(compactText("Article Feedback · rating=$rating", 13f))
            val rateRow = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 6, 0, 4)
            }
            rateRow.addView(compactButton("Helpful", "feedback_dialog_rate_true") {
                dispatchUi(
                    JSONObject().put("name", "rateFeedbackDialog").put("isPositive", true),
                    "ui: rateFeedbackDialog true",
                )
            })
            rateRow.addView(compactButton("Not helpful", "feedback_dialog_rate_false") {
                dispatchUi(
                    JSONObject().put("name", "rateFeedbackDialog").put("isPositive", false),
                    "ui: rateFeedbackDialog false",
                )
            })
            rateRow.addView(compactButton("Close", "feedback_dialog_close_btn") {
                dispatchUi(JSONObject().put("name", "closeFeedbackDialog"), "ui: closeFeedbackDialog")
            })
            card.addView(rateRow)

            val submitRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            feedbackDialogInputView.layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            submitRow.addView(feedbackDialogInputView)
            submitRow.addView(compactButton("Submit", "feedback_dialog_submit_btn") {
                val txt = feedbackDialogInputView.text?.toString() ?: ""
                feedbackDialogInputView.setText("")
                dispatchUi(
                    JSONObject().put("name", "submitFeedbackDialog").put("text", txt),
                    "ui: submitFeedbackDialog",
                )
            })
            card.addView(submitRow)
        }
        contentContainer.addView(card)
    }

    private fun renderPageCard(page: JSONObject) {
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(12, 10, 12, 10)
            setBackgroundColor(Color.parseColor("#F4F8F2"))
        }
        val title = if (page.isNull("title")) "none" else page.optString("title", "none")
        val fragment = if (page.isNull("fragment")) "" else "#" + page.optString("fragment", "")
        card.addView(compactText("Page: $title$fragment", 13f))
        val btnRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 6, 0, 0)
        }
        btnRow.addView(compactButton("Open Side Panel", "page_open_side_panel_btn") {
            dispatchUi(JSONObject().put("name", "openSidePanel"), "ui: openSidePanel")
        })
        btnRow.addView(compactButton("Text Selection", "page_open_text_selection_btn") {
            dispatchUi(JSONObject().put("name", "openTextSelection"), "ui: openTextSelection")
        })
        card.addView(btnRow)
        contentContainer.addView(card)
    }

    private fun renderSearchCard(search: JSONObject) {
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(12, 8, 12, 8)
            setBackgroundColor(Color.parseColor("#F7F7F7"))
        }
        val activeLang = search.optString("languageCode", "en")
        val langCodes = search.optJSONArray("languageCodes") ?: JSONArray().put(activeLang)
        val langRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 6)
        }
        for (i in 0 until langCodes.length()) {
            val code = langCodes.getString(i)
            val label = if (code == activeLang) "[$code]" else code
            langRow.addView(compactButton(label, "search_lang_tab_$code") {
                dispatchUi(
                    JSONObject().put("name", "selectSearchLanguage").put("language", code),
                    "ui: selectSearchLanguage $code",
                )
            })
        }
        card.addView(langRow)

        val snapQuery = if (search.isNull("query")) "" else search.optString("query", "")
        if (snapQuery != lastSyncedQuery && !queryInputView.isFocused) {
            suppressTextEvents = true
            queryInputView.setText(snapQuery)
            queryInputView.setSelection(snapQuery.length)
            suppressTextEvents = false
        }
        lastSyncedQuery = snapQuery

        val searchRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 6)
        }
        queryInputView.layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        searchRow.addView(queryInputView)
        searchRow.addView(compactButton("Clear", "search_query_clear_btn") {
            queryInputView.clearFocus()
            suppressTextEvents = true
            queryInputView.setText("")
            suppressTextEvents = false
            lastSyncedQuery = ""
        })
        card.addView(searchRow)

        val recentRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 6)
        }
        recentSearchInputView.layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        recentRow.addView(recentSearchInputView)
        recentRow.addView(compactButton("Recent Go", "recent_search_submit_btn") {
            val q = recentSearchInputView.text?.toString() ?: ""
            recentSearchInputView.setText("")
            dispatchUi(JSONObject().put("name", "tapRecentSearch").put("query", q), "ui: tapRecentSearch")
        })
        card.addView(recentRow)

        val entryCard = search.optJSONObject("entryCard")
        if (entryCard != null) {
            val term = if (entryCard.isNull("searchTerm")) "" else entryCard.optString("searchTerm", "")
            val entryRow = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(6, 4, 6, 4)
                setBackgroundColor(Color.parseColor("#E6F0FF"))
            }
            entryRow.addView(compactButton("Semantic: $term", "semantic_entry_card_btn") {
                dispatchUi(JSONObject().put("name", "tapSemanticSearchEntryCard"), "ui: tapSemanticSearchEntryCard")
            }.apply {
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
            entryRow.addView(compactButton("Info", "semantic_entry_info_btn") {
                dispatchUi(JSONObject().put("name", "tapSemanticSearchInfo"), "ui: tapSemanticSearchInfo")
            })
            entryRow.addView(compactButton("X", "semantic_entry_close_btn") {
                dispatchUi(JSONObject().put("name", "tapSemanticSearchClose"), "ui: tapSemanticSearchClose")
            })
            card.addView(entryRow)
        }

        val lexical = search.optJSONArray("lexicalResults") ?: JSONArray()
        for (i in 0 until lexical.length()) {
            val item = lexical.getJSONObject(i)
            val title = item.optString("title", "")
            card.addView(compactButton(title, "lexical_result_$i") {
                dispatchUi(JSONObject().put("name", "tapLexicalResult").put("index", i), "ui: tapLexicalResult $i")
            })
        }

        if (search.optBoolean("noResultsVisible", false)) {
            card.addView(compactText("No results found", 12f, Color.parseColor("#666666")))
        }
        contentContainer.addView(card)
    }

    private fun renderSettingsCard(settings: JSONObject) {
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(12, 10, 12, 10)
            setBackgroundColor(Color.parseColor("#FFF6EC"))
        }
        card.addView(compactText("Settings", 13f))
        val sem = settings.optJSONObject("semanticSearch")
        if (sem != null && sem.optBoolean("visible", false)) {
            val enabled = sem.optBoolean("enabled", false)
            card.addView(compactButton(
                "Semantic Search: ${if (enabled) "ON" else "OFF"}",
                "pref_toggle_semanticSearchEnabled",
            ) {
                dispatchUi(
                    JSONObject()
                        .put("name", "togglePreference")
                        .put("key", "semanticSearchEnabled")
                        .put("value", !enabled),
                    "ui: togglePreference ${!enabled}",
                )
            })
        }
        contentContainer.addView(card)
    }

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
        owner = SearchOwner(this)
        if (Build.VERSION.SDK_INT >= 33) {
            onBackInvokedDispatcher.registerOnBackInvokedCallback(0) {
                handleSystemBack()
            }
        }
        queryInputView = makePersistentInput("search_query_input", "Search Wikipedia...").apply {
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
        recentSearchInputView = makePersistentInput("recent_search_input", "Recent search...")
        semanticFeedbackInputView = makePersistentInput("semantic_feedback_input", "Feedback comment...")
        feedbackDialogInputView = makePersistentInput("feedback_dialog_input", "Article feedback...")

        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            owner.mount(JSONObject())
            owner.dispatch(JSONObject().put("name", "openSearch").put("invokeSource", "search"))
        }
        stepView = compactText("Wikipedia semantic search", 14f)
        contentContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(24, 32, 24, 24)
            addView(stepView)
            addView(ScrollView(this@LauncherActivity).apply { addView(contentContainer) })
        }
        root.padForSystemBars()
        setContentView(root)
        if (!managed) {
            currentStepLabel = "preview"
            refreshUi()
        }
    }
}
