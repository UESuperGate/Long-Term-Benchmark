package org.wikipedia.readaloud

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
    lateinit var pageOwner: ReadAloudPageOwner
        private set

    private lateinit var stepView: TextView
    private lateinit var surfaceView: TextView

    private lateinit var homeSection: LinearLayout
    private lateinit var homeSummaryView: TextView
    private lateinit var topicIdInput: EditText
    private lateinit var openReadAloudBtn: Button

    private lateinit var cardSection: LinearLayout
    private lateinit var cardSummaryView: TextView
    private lateinit var playBtn: Button
    private lateinit var pauseBtn: Button
    private lateinit var loseFocusBtn: Button
    private lateinit var scrubFractionInput: EditText
    private lateinit var scrubApplyBtn: Button
    private lateinit var errorSection: LinearLayout
    private lateinit var errorView: TextView
    private lateinit var retryPlaybackBtn: Button

    private lateinit var status: TextView

    private var currentStepLabel: String = "Ready"
    private var topicIdDraft: String = ""
    private var scrubFractionDraft: String = ""

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        pageOwner = ReadAloudPageOwner(this)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 32, 32, 32)
            setBackgroundColor(Color.parseColor("#FAFAFC"))
        }

        root.addView(TextView(this).apply {
            text = "Wikipedia — Home Read Aloud (final)"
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

        homeSection = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 4, 0, 8)
        }
        homeSection.addView(TextView(this).apply {
            text = "Home Feed — Read Aloud Module"
            textSize = 14f
            setPadding(0, 4, 0, 4)
        })
        homeSummaryView = TextView(this).apply {
            textSize = 12f
            setPadding(0, 2, 0, 6)
        }
        homeSection.addView(homeSummaryView)

        val openRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 4, 0, 8)
        }
        topicIdInput = EditText(this).apply {
            hint = "Topic ID"
            isSingleLine = true
            bindId(this, "topic_id_input")
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                    topicIdDraft = s?.toString() ?: ""
                }
                override fun afterTextChanged(s: Editable?) {}
            })
            setOnEditorActionListener { _, actionId, event ->
                val isEnter = actionId == EditorInfo.IME_ACTION_DONE ||
                    (event != null && event.keyCode == KeyEvent.KEYCODE_ENTER && event.action == KeyEvent.ACTION_UP)
                if (isEnter) {
                    commitOpenReadAloud()
                    true
                } else {
                    false
                }
            }
        }
        openReadAloudBtn = Button(this).apply {
            text = "Open Read Aloud"
            bindId(this, "open_read_aloud_btn")
            setOnClickListener { commitOpenReadAloud() }
        }
        openRow.addView(topicIdInput)
        openRow.addView(openReadAloudBtn)
        homeSection.addView(openRow)
        content.addView(homeSection)

        cardSection = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 4, 0, 8)
        }
        cardSection.addView(TextView(this).apply {
            text = "Read Aloud Card"
            textSize = 14f
            setPadding(0, 4, 0, 4)
        })
        cardSummaryView = TextView(this).apply {
            textSize = 12f
            setPadding(0, 2, 0, 8)
        }
        cardSection.addView(cardSummaryView)

        val controlsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 4, 0, 8)
        }
        playBtn = Button(this).apply {
            text = "Play"
            bindId(this, "play_btn")
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
            setOnClickListener {
                currentStepLabel = "ui: pressPlay"
                dispatch(JSONObject().put("name", "pressPlay"))
            }
        }
        pauseBtn = Button(this).apply {
            text = "Pause"
            bindId(this, "pause_btn")
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
            setOnClickListener {
                currentStepLabel = "ui: pressPause"
                dispatch(JSONObject().put("name", "pressPause"))
            }
        }
        loseFocusBtn = Button(this).apply {
            text = "Lose Focus"
            bindId(this, "lose_focus_btn")
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
            setOnClickListener {
                currentStepLabel = "ui: loseCardFocus"
                dispatch(JSONObject().put("name", "loseCardFocus"))
            }
        }
        controlsRow.addView(playBtn)
        controlsRow.addView(pauseBtn)
        controlsRow.addView(loseFocusBtn)
        cardSection.addView(controlsRow)

        val scrubRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 4, 0, 8)
        }
        scrubFractionInput = EditText(this).apply {
            hint = "Fraction (0.0 - 1.0)"
            isSingleLine = true
            bindId(this, "scrub_fraction_input")
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                    scrubFractionDraft = s?.toString() ?: ""
                }
                override fun afterTextChanged(s: Editable?) {}
            })
            setOnEditorActionListener { _, actionId, event ->
                val isEnter = actionId == EditorInfo.IME_ACTION_DONE ||
                    (event != null && event.keyCode == KeyEvent.KEYCODE_ENTER && event.action == KeyEvent.ACTION_UP)
                if (isEnter) {
                    commitScrubFraction()
                    true
                } else {
                    false
                }
            }
        }
        scrubApplyBtn = Button(this).apply {
            text = "Seek"
            bindId(this, "scrub_apply_btn")
            setOnClickListener { commitScrubFraction() }
        }
        scrubRow.addView(scrubFractionInput)
        scrubRow.addView(scrubApplyBtn)
        cardSection.addView(scrubRow)

        errorSection = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 4, 0, 8)
        }
        errorView = TextView(this).apply {
            textSize = 13f
            setTextColor(Color.parseColor("#B91C1C"))
        }
        retryPlaybackBtn = Button(this).apply {
            text = "Retry Playback"
            bindId(this, "retry_playback_btn")
            setOnClickListener {
                currentStepLabel = "ui: retryPlayback"
                val st = pageOwner.snapshot().optJSONObject("state") ?: JSONObject()
                val ev = JSONObject().put("name", "retryPlayback")
                val audioUrl = st.optString("audioUrl", "")
                if (audioUrl.isNotEmpty()) {
                    ev.put("audioUrl", audioUrl)
                }
                dispatch(ev)
            }
        }
        errorSection.addView(errorView)
        errorSection.addView(retryPlaybackBtn)
        cardSection.addView(errorSection)

        content.addView(cardSection)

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
            val raw = intent?.getStringExtra("runtimeGiven") ?: "{}"
            pageOwner.mount(JSONObject(raw))
            render()
        }
    }

    fun prepare(given: JSONObject) {
        currentStepLabel = "mounted given"
        topicIdDraft = ""
        scrubFractionDraft = ""
        topicIdInput.setText("")
        scrubFractionInput.setText("")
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

    private fun commitOpenReadAloud() {
        currentStepLabel = "ui: openReadAloudModule"
        val topicId = (topicIdInput.text?.toString() ?: topicIdDraft).trim()
        dispatch(JSONObject().put("name", "openReadAloudModule").put("topicId", topicId))
    }

    private fun commitScrubFraction() {
        currentStepLabel = "ui: scrubToFraction"
        val txt = (scrubFractionInput.text?.toString() ?: scrubFractionDraft).trim()
        val fraction = txt.toDoubleOrNull() ?: 0.0
        dispatch(JSONObject().put("name", "scrubToFraction").put("fraction", fraction))
    }

    private fun render() {
        stepView.text = "Step: $currentStepLabel"
        val snap = pageOwner.snapshot()
        val state = snap.optJSONObject("state") ?: JSONObject()
        val persistence = snap.optJSONObject("persistence") ?: JSONObject()

        val surface = state.optString("surface", "home")
        val sessionId = state.optString("sessionId", "")
        surfaceView.text = "Surface: $surface | Session: $sessionId | Available: ${snap.optBoolean("featureAvailable", false)}"

        val isCard = surface == "read_aloud_card"
        homeSection.visibility = if (isCard) View.GONE else View.VISIBLE
        cardSection.visibility = if (isCard) View.VISIBLE else View.GONE

        val language = state.optString("language", "-")
        val group = state.optString("experimentGroup", "-")
        val enabled = state.optBoolean("moduleEnabled", false)
        homeSummaryView.text = "Language: $language | Group: $group | Module enabled: $enabled"

        val topicId = state.optString("topicId", "-")
        val pageId = if (state.has("pageId")) state.optLong("pageId").toString() else "-"
        val audioResolved = state.optBoolean("audioResolved", false)
        val captionsLoaded = state.optBoolean("captionsLoaded", false)
        val cueCount = state.optInt("cueCount", 0)
        val isPlaying = state.optBoolean("isPlaying", false)
        val isBuffering = state.optBoolean("isBuffering", false)
        val playWhenReady = state.optBoolean("playWhenReady", false)
        val isInFocus = state.optBoolean("isInFocus", true)
        val hasFinished = state.optBoolean("hasFinishedPlayback", false)
        val position = state.optLong("positionMillis", 0L)
        val duration = state.optLong("durationMillis", 0L)
        val displayPosition = state.optLong("displayPositionMillis", position)
        val resolveAttempt = state.optInt("resolveAttempt", 0)

        cardSummaryView.text =
            "Topic: $topicId | Page: $pageId | Audio: $audioResolved | Captions: $captionsLoaded ($cueCount)\n" +
            "Playing: $isPlaying | Buffering: $isBuffering | Queued: $playWhenReady | Focus: $isInFocus | Finished: $hasFinished\n" +
            "Position: $position / $duration ms (Display: $displayPosition ms) | Attempt: $resolveAttempt"

        playBtn.isEnabled = !isPlaying
        pauseBtn.isEnabled = isPlaying

        val hasError = state.optBoolean("hasError", false)
        val retryVisible = state.optBoolean("retryVisible", false)
        errorSection.visibility = if (hasError || retryVisible) View.VISIBLE else View.GONE
        errorView.text = if (hasError) "Playback error (attempt $resolveAttempt)" else ""
        retryPlaybackBtn.visibility = if (retryVisible || hasError) View.VISIBLE else View.GONE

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
