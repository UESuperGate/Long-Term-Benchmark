package org.wikipedia.yearreview

import android.app.Activity
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.text.Editable
import android.text.TextWatcher
import android.view.KeyEvent
import android.view.View
import android.view.ViewGroup
import android.view.Window
import android.view.WindowInsets
import android.view.inputmethod.EditorInfo
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONObject

class BenchmarkActivity : Activity() {
    lateinit var pageOwner: YearReviewPageOwner
        private set

    private lateinit var stepView: TextView
    private lateinit var surfaceView: TextView

    private lateinit var activitySection: LinearLayout
    private lateinit var availabilityView: TextView

    private lateinit var yirSection: LinearLayout
    private lateinit var errorSection: LinearLayout
    private lateinit var errorView: TextView
    private lateinit var retryBtn: Button
    private lateinit var storySection: LinearLayout
    private lateinit var loadBtn: Button
    private lateinit var storySummaryView: TextView
    private lateinit var advanceBtn: Button
    private lateinit var shareSlideInput: EditText
    private lateinit var shareSlideBtn: Button
    private lateinit var shareStatusView: TextView

    private lateinit var settingsSection: LinearLayout
    private lateinit var cacheSummaryView: TextView
    private lateinit var clearHistoryBtn: Button

    private lateinit var status: TextView

    private var currentStepLabel: String = "Ready"
    private var shareSlideDraft: String = ""

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        pageOwner = YearReviewPageOwner(this)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 32, 32, 32)
            setBackgroundColor(Color.parseColor("#FAFAFC"))
        }

        root.addView(TextView(this).apply {
            text = "Wikipedia — Year in Review 2026 (final)"
            textSize = 20f
            setTextColor(Color.parseColor("#111827"))
        })

        stepView = TextView(this).apply {
            text = "Step: Ready"
            textSize = 12f
            setTextColor(Color.parseColor("#2563EB"))
            setPadding(0, 6, 0, 4)
        }
        root.addView(stepView)

        surfaceView = TextView(this).apply {
            textSize = 13f
            setTextColor(Color.parseColor("#374151"))
            setPadding(0, 0, 0, 10)
        }
        root.addView(surfaceView)

        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }

        activitySection = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 4, 0, 8)
        }
        activitySection.addView(TextView(this).apply {
            text = "Campaign Availability Gate"
            textSize = 14f
            setPadding(0, 4, 0, 4)
        })
        availabilityView = TextView(this).apply {
            textSize = 13f
            setPadding(0, 2, 0, 6)
        }
        activitySection.addView(availabilityView)
        content.addView(activitySection)

        yirSection = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 4, 0, 8)
        }

        errorSection = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 4, 0, 8)
        }
        errorView = TextView(this).apply {
            textSize = 13f
            setTextColor(Color.parseColor("#B91C1C"))
        }
        retryBtn = Button(this).apply {
            text = "Retry Year in Review"
            bindId(this, "retry_yir_btn")
            setOnClickListener {
                currentStepLabel = "ui: retryYearInReview"
                dispatch(JSONObject().put("name", "retryYearInReview"))
            }
        }
        errorSection.addView(errorView)
        errorSection.addView(retryBtn)
        yirSection.addView(errorSection)

        storySection = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        loadBtn = Button(this).apply {
            text = "Load Year in Review"
            bindId(this, "load_yir_btn")
            setOnClickListener {
                currentStepLabel = "ui: loadYearInReview"
                dispatch(JSONObject().put("name", "loadYearInReview"))
            }
        }
        storySection.addView(loadBtn)

        storySummaryView = TextView(this).apply {
            textSize = 13f
            setPadding(0, 8, 0, 8)
        }
        storySection.addView(storySummaryView)

        advanceBtn = Button(this).apply {
            text = "Next slide"
            bindId(this, "advance_page_btn")
            setOnClickListener {
                currentStepLabel = "ui: advancePage"
                dispatch(JSONObject().put("name", "advancePage"))
            }
        }
        storySection.addView(advanceBtn)

        val shareRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 8, 0, 4)
        }
        shareSlideInput = EditText(this).apply {
            hint = "Slide ID"
            isSingleLine = true
            bindId(this, "share_slide_id_input")
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                    shareSlideDraft = s?.toString() ?: ""
                }
                override fun afterTextChanged(s: Editable?) {}
            })
            setOnEditorActionListener { _, actionId, event ->
                val isEnter = actionId == EditorInfo.IME_ACTION_DONE ||
                    (event != null && event.keyCode == KeyEvent.KEYCODE_ENTER && event.action == KeyEvent.ACTION_UP)
                if (isEnter) {
                    commitShareSlide()
                    true
                } else {
                    false
                }
            }
        }
        shareSlideBtn = Button(this).apply {
            text = "Share slide"
            bindId(this, "share_slide_btn")
            setOnClickListener { commitShareSlide() }
        }
        shareRow.addView(shareSlideInput)
        shareRow.addView(shareSlideBtn)
        storySection.addView(shareRow)

        shareStatusView = TextView(this).apply {
            textSize = 12f
            setTextColor(Color.parseColor("#047857"))
            setPadding(0, 4, 0, 6)
        }
        storySection.addView(shareStatusView)
        yirSection.addView(storySection)
        content.addView(yirSection)

        settingsSection = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 4, 0, 8)
        }
        settingsSection.addView(TextView(this).apply {
            text = "Reading History & Cache"
            textSize = 14f
            setPadding(0, 4, 0, 4)
        })
        cacheSummaryView = TextView(this).apply {
            textSize = 12f
            setPadding(0, 2, 0, 6)
        }
        settingsSection.addView(cacheSummaryView)
        clearHistoryBtn = Button(this).apply {
            text = "Clear reading history"
            bindId(this, "clear_reading_history_btn")
            setOnClickListener {
                currentStepLabel = "ui: clearReadingHistory"
                dispatch(JSONObject().put("name", "clearReadingHistory"))
            }
        }
        settingsSection.addView(clearHistoryBtn)
        content.addView(settingsSection)

        status = TextView(this).apply {
            textSize = 11f
            setPadding(12, 12, 12, 12)
            setBackgroundColor(Color.parseColor("#EEF2F7"))
        }
        content.addView(status)

        val scroll = ScrollView(this).apply {
            addView(content)
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }
        root.addView(scroll)

        padForSystemBars(root)
        setContentView(root)

        val managed = intent?.getBooleanExtra("ltbManagedByHarness", false) == true
        if (!managed) {
            val raw = intent?.getStringExtra("runtimeGiven") ?: "{\"state\":{\"surface\":\"year_in_review\"}}"
            pageOwner.mount(JSONObject(raw))
            render()
        }
    }

    fun prepare(given: JSONObject) {
        currentStepLabel = "mounted given"
        shareSlideDraft = ""
        shareSlideInput.setText("")
        pageOwner.mount(given)
        render()
    }

    fun dispatch(event: JSONObject) {
        pageOwner.dispatch(event)
        render()
    }

    fun renderLiveState(stepLabel: String?, snapshotJson: String?) {
        currentStepLabel = stepLabel ?: "Ready"
        render()
    }

    fun pageOwnerId(): String = "BenchmarkActivity:${System.identityHashCode(this)}"

    private fun commitShareSlide() {
        currentStepLabel = "ui: shareCurrentSlide"
        val entered = (shareSlideInput.text?.toString() ?: shareSlideDraft).trim()
        val slideId = entered.ifEmpty {
            val st = pageOwner.snapshot().optJSONObject("state")
            st?.optString("sharedSlideId", "")?.ifEmpty { "slide_${st.optInt("pageIndex", 0)}" } ?: "slide_0"
        }
        dispatch(JSONObject().put("name", "shareCurrentSlide").put("slideId", slideId))
    }

    private fun render() {
        stepView.text = "Step: $currentStepLabel"
        val snap = pageOwner.snapshot()
        val state = snap.optJSONObject("state") ?: JSONObject()
        val persistence = snap.optJSONObject("persistence") ?: JSONObject()

        val surface = state.optString("surface", "year_in_review")
        val sessionId = state.optString("sessionId", "")
        surfaceView.text = "Surface: $surface | Session: $sessionId | Available: ${snap.optBoolean("featureAvailable", false)}"

        val isActivity = surface == "activity"
        val isSettings = surface == "settings"
        val isYir = !isActivity && !isSettings

        activitySection.visibility = if (isActivity) View.VISIBLE else View.GONE
        settingsSection.visibility = if (isSettings) View.VISIBLE else View.GONE
        yirSection.visibility = if (isYir) View.VISIBLE else View.GONE

        val available = if (state.has("available")) state.optBoolean("available").toString() else "-"
        val entryVisible = if (state.has("entryVisible")) state.optBoolean("entryVisible").toString() else "-"
        val suppression = state.optString("suppressionReason", "").ifEmpty { "none" }
        availabilityView.text = "Available: $available | Entry visible: $entryVisible | Suppression: $suppression"

        val error = state.optString("error", "")
        val retryVisible = state.optBoolean("retryVisible", false)
        errorSection.visibility = if (retryVisible || error.isNotEmpty()) View.VISIBLE else View.GONE
        errorView.text = if (error.isNotEmpty()) "Error: $error" else ""
        retryBtn.visibility = if (retryVisible) View.VISIBLE else View.GONE
        storySection.visibility = if (retryVisible) View.GONE else View.VISIBLE

        val flow = state.optString("flow", "").ifEmpty { "-" }
        val year = if (state.has("year")) state.optInt("year").toString() else "-"
        val pageIndex = state.optInt("pageIndex", 0)
        val pageCount = state.optInt("pageCount", 0)
        val progress = if (state.has("progress")) String.format("%.2f", state.optDouble("progress")) else "-"
        val loading = state.optBoolean("loading", false)
        storySummaryView.text = "Flow: $flow | Year: $year | Page: ${pageIndex + 1}/${if (pageCount > 0) pageCount else "-"} | Progress: $progress | Loading: $loading"

        val shareSheetVisible = state.optBoolean("shareSheetVisible", false)
        val sharedSlideId = state.optString("sharedSlideId", "").ifEmpty { "-" }
        shareStatusView.text = "Share sheet: $shareSheetVisible | Shared slide: $sharedSlideId"

        val cache = persistence.optJSONObject("cache")
        val readingStats = cache?.opt("readingStats")?.toString() ?: "none"
        val editingStats = cache?.opt("editingStats")?.toString() ?: "none"
        val cacheInvalidated = state.optBoolean("cacheInvalidated", false)
        cacheSummaryView.text = "Invalidated: $cacheInvalidated | Reading: $readingStats | Editing: $editingStats"

        status.text = JSONObject().put("state", state).put("persistence", persistence).toString(2)
    }

    private fun bindId(view: View, id: String) {
        view.contentDescription = id
        view.tag = id
    }

    @Suppress("DEPRECATION")
    private fun padForSystemBars(root: View) {
        val left = root.paddingLeft
        val top = root.paddingTop
        val right = root.paddingRight
        val bottom = root.paddingBottom
        root.setOnApplyWindowInsetsListener { v, insets ->
            if (Build.VERSION.SDK_INT >= 30) {
                val bars = insets.getInsets(
                    WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout()
                )
                v.setPadding(left + bars.left, top + bars.top, right + bars.right, bottom + bars.bottom)
            } else {
                v.setPadding(
                    left + insets.systemWindowInsetLeft,
                    top + insets.systemWindowInsetTop,
                    right + insets.systemWindowInsetRight,
                    bottom + insets.systemWindowInsetBottom
                )
            }
            insets
        }
    }
}
