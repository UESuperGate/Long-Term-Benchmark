package org.wikipedia.search

import android.app.Activity
import android.graphics.Color
import android.graphics.Typeface
import android.os.Build
import android.os.Bundle
import android.text.Editable
import android.text.TextWatcher
import android.view.KeyEvent
import android.view.View
import android.view.Window
import android.view.WindowInsets
import android.view.inputmethod.EditorInfo
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.wikipedia.settings.Prefs

/** Interactive host Activity for Wikipedia hybrid search UI and harness evaluation. */
class HybridHarnessActivity : Activity() {
    private var viewModel: SearchResultsViewModel? = null
    private var page: HybridSearchPageActionPrefix? = null

    private lateinit var stepView: TextView
    private lateinit var queryInput: EditText
    private lateinit var searchBtn: Button
    private lateinit var openHybridBtn: Button
    private lateinit var optOutBtn: Button
    private lateinit var retryBtn: Button
    private lateinit var statusView: TextView
    private lateinit var noticeView: TextView
    private lateinit var resultsContainer: LinearLayout
    private lateinit var snapshotView: TextView

    private var currentStepLabel: String = "Ready"
    private var suppressTextSync: Boolean = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(28, 32, 28, 28)
            setBackgroundColor(Color.parseColor("#FAFAFC"))
        }

        val titleView = TextView(this).apply {
            text = "Wikipedia Hybrid Search"
            textSize = 20f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.parseColor("#111827"))
        }
        root.addView(titleView)

        stepView = TextView(this).apply {
            textSize = 12f
            setTextColor(Color.parseColor("#2563EB"))
            setPadding(0, 6, 0, 10)
            text = "Step: Ready"
        }
        root.addView(stepView)

        val queryRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 8)
        }
        queryInput = EditText(this).apply {
            hint = "Search Wikipedia"
            isSingleLine = true
            imeOptions = EditorInfo.IME_ACTION_SEARCH
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "search_query_input")
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
                override fun afterTextChanged(s: Editable?) {
                    if (!suppressTextSync) {
                        viewModel?.updateSearchTerm(s?.toString().orEmpty())
                    }
                }
            })
            setOnEditorActionListener { _, actionId, event ->
                val enter = event != null && event.keyCode == KeyEvent.KEYCODE_ENTER && event.action == KeyEvent.ACTION_DOWN
                if (actionId == EditorInfo.IME_ACTION_SEARCH || actionId == EditorInfo.IME_ACTION_DONE || enter) {
                    submitFromUi()
                    true
                } else {
                    false
                }
            }
        }
        queryRow.addView(queryInput)

        searchBtn = Button(this).apply {
            text = "Search"
            bindId(this, "search_submit_btn")
            setOnClickListener { submitFromUi() }
        }
        queryRow.addView(searchBtn)
        root.addView(queryRow)

        val actionRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 10)
        }
        openHybridBtn = Button(this).apply {
            text = "Open hybrid"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "hybrid_open_btn")
            setOnClickListener { openHybridFromUi() }
        }
        actionRow.addView(openHybridBtn)

        optOutBtn = Button(this).apply {
            text = "Opt out"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "hybrid_opt_out_btn")
            setOnClickListener { optOutFromUi() }
        }
        actionRow.addView(optOutBtn)

        retryBtn = Button(this).apply {
            text = "Retry"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "hybrid_retry_btn")
            setOnClickListener { retryFromUi() }
        }
        actionRow.addView(retryBtn)
        root.addView(actionRow)

        val scrollContent = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }

        statusView = TextView(this).apply {
            textSize = 13f
            setTextColor(Color.parseColor("#1F2937"))
            setPadding(0, 4, 0, 4)
        }
        scrollContent.addView(statusView)

        noticeView = TextView(this).apply {
            textSize = 13f
            setTextColor(Color.parseColor("#B32424"))
            setPadding(0, 2, 0, 8)
        }
        scrollContent.addView(noticeView)

        resultsContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 4, 0, 8)
        }
        scrollContent.addView(resultsContainer)

        snapshotView = TextView(this).apply {
            textSize = 11f
            setPadding(12, 12, 12, 12)
            setBackgroundColor(Color.parseColor("#EEF2F7"))
            setTextColor(Color.parseColor("#374151"))
        }
        scrollContent.addView(snapshotView)

        val scroll = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
            addView(scrollContent)
        }
        root.addView(scroll)

        padForSystemBars(root)
        setContentView(root)

        val managed = intent?.getBooleanExtra("ltbManagedByHarness", false) == true
        if (!managed) {
            Prefs.attach(this)
            initPage(DefaultPageEffects())
            renderLiveState("Ready", "")
        }
    }

    fun initPage(effects: HybridSearchPageEffects): HybridSearchPageActionPrefix {
        val model = SearchResultsViewModel()
        val owner = HybridSearchPageActionPrefix(effects, model)
        viewModel = model
        page = owner
        syncSurface("")
        return owner
    }

    fun currentPage(): HybridSearchPageActionPrefix? = page

    fun renderLiveState(stepLabel: String, snapshotJson: String) {
        currentStepLabel = stepLabel.ifEmpty { "Ready" }
        syncSurface(snapshotJson)
    }

    private fun openHybridFromUi() {
        currentStepLabel = "ui: openHybridSearch"
        page?.openHybridSearch()
        syncSurface("")
    }

    private fun submitFromUi() {
        currentStepLabel = "ui: submitSearch"
        page?.submitSearch()
        syncSurface("")
    }

    private fun retryFromUi() {
        currentStepLabel = "ui: retryAndComplete"
        page?.retry()
        syncSurface("")
    }

    private fun optOutFromUi() {
        currentStepLabel = "ui: turnOffHybridSearch"
        page?.turnOffHybridSearch()
        syncSurface("")
    }

    private fun rateFromUi(position: Int, positive: Boolean) {
        currentStepLabel = "ui: rateSemanticResult($position,$positive)"
        page?.rateSemanticResult(position, positive)
        syncSurface("")
    }

    private fun syncSurface(snapshotJson: String) {
        stepView.text = "Step: $currentStepLabel"
        val snap = page?.snapshot()
        if (snap == null) {
            statusView.text = "Mode: standard | Phase: idle"
            noticeView.text = ""
            snapshotView.text = snapshotJson
            return
        }

        if (queryInput.text?.toString() != snap.query) {
            suppressTextSync = true
            queryInput.setText(snap.query)
            queryInput.setSelection(snap.query.length)
            suppressTextSync = false
        }

        retryBtn.visibility = if (!snap.featureAvailable || snap.phase == "error" || snap.retryAvailable) {
            View.VISIBLE
        } else {
            View.GONE
        }

        statusView.text = "Mode: ${snap.mode} | Phase: ${snap.phase} | HybridEnabled: ${Prefs.isHybridSearchEnabled}"
        noticeView.text = snap.notice.orEmpty()
        noticeView.visibility = if (snap.notice.isNullOrEmpty()) View.GONE else View.VISIBLE

        resultsContainer.removeAllViews()
        if (!snap.featureAvailable) {
            val header = TextView(this).apply {
                text = "Standard search (pre-feature)"
                textSize = 13f
                setTypeface(null, Typeface.BOLD)
                setPadding(0, 4, 0, 6)
            }
            resultsContainer.addView(header)
            for (index in 0..1) {
                resultsContainer.addView(createFeedbackRow("Pre-feature item $index", index))
            }
        } else {
            for (section in snap.sections) {
                if (section == "lexical") {
                    val header = TextView(this).apply {
                        text = "Lexical results"
                        textSize = 14f
                        setTypeface(null, Typeface.BOLD)
                        setPadding(0, 6, 0, 4)
                    }
                    resultsContainer.addView(header)
                    for (title in snap.lexicalTitles) {
                        val row = TextView(this).apply {
                            text = title
                            textSize = 13f
                            setPadding(8, 4, 8, 4)
                        }
                        resultsContainer.addView(row)
                    }
                } else {
                    val header = TextView(this).apply {
                        text = "Semantic results"
                        textSize = 14f
                        setTypeface(null, Typeface.BOLD)
                        setPadding(0, 8, 0, 4)
                    }
                    resultsContainer.addView(header)
                    snap.semanticTitles.forEachIndexed { index, title ->
                        resultsContainer.addView(createFeedbackRow(title, index))
                    }
                }
            }
        }

        snapshotView.text = if (snapshotJson.isNotEmpty()) {
            snapshotJson
        } else {
            "mode=${snap.mode} phase=${snap.phase} query=${snap.query} sections=${snap.sections} lexical=${snap.lexicalTitles} semantic=${snap.semanticTitles}"
        }
    }

    private fun createFeedbackRow(title: String, index: Int): LinearLayout {
        return LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 4, 0, 4)
            val label = TextView(this@HybridHarnessActivity).apply {
                text = title
                textSize = 13f
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            }
            addView(label)

            val useful = Button(this@HybridHarnessActivity).apply {
                text = "Useful"
                bindId(this, "semantic_rate_${index}_true")
                setOnClickListener { rateFromUi(index, true) }
            }
            addView(useful)

            val notUseful = Button(this@HybridHarnessActivity).apply {
                text = "Not useful"
                bindId(this, "semantic_rate_${index}_false")
                setOnClickListener { rateFromUi(index, false) }
            }
            addView(notUseful)
        }
    }

    private class DefaultPageEffects : HybridSearchPageEffects {
        override fun submitFeedback(payload: Map<String, Any>) = Unit
        override fun requestStandardSearch(query: String) = Unit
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
