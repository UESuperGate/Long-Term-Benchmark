package org.wikipedia.donation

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
import org.json.JSONArray
import org.json.JSONObject

class BenchmarkActivity : Activity() {
    lateinit var pageOwner: DonationPageOwner
        private set

    private lateinit var stepView: TextView
    private lateinit var surfaceView: TextView
    private lateinit var configSection: LinearLayout
    private lateinit var configErrorView: TextView
    private lateinit var retryBtn: Button

    private lateinit var settingsSection: LinearLayout
    private lateinit var amountPresetsRow: LinearLayout
    private lateinit var customAmountInput: EditText
    private lateinit var customClearBtn: Button
    private lateinit var customApplyBtn: Button
    private lateinit var validationView: TextView
    private lateinit var frequencyPresetsRow: LinearLayout
    private lateinit var saveTimestampInput: EditText
    private lateinit var saveReminderBtn: Button

    private lateinit var articleSection: LinearLayout
    private lateinit var articleSummaryView: TextView
    private lateinit var epochDayInput: EditText
    private lateinit var consumePromptBtn: Button
    private lateinit var reminderBannerView: TextView

    private lateinit var status: TextView

    private var currentStepLabel: String = "Ready"
    private var customAmountDraft: String = ""
    private var renderedAmountPresets: List<Double> = emptyList()
    private var renderedFrequencyPresets: List<Int> = emptyList()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        pageOwner = DonationPageOwner(this)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 32, 32, 32)
            setBackgroundColor(Color.parseColor("#FAFAFC"))
        }

        root.addView(TextView(this).apply {
            text = "Wikipedia — Donation Reminder V3 (final)"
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

        configSection = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 4, 0, 8)
        }
        configErrorView = TextView(this).apply {
            textSize = 13f
            setTextColor(Color.parseColor("#B91C1C"))
        }
        retryBtn = Button(this).apply {
            text = "Retry configuration"
            bindId(this, "retry_config_btn")
            setOnClickListener {
                currentStepLabel = "ui: retryConfiguration"
                dispatch(JSONObject().put("name", "retryConfiguration"))
            }
        }
        configSection.addView(configErrorView)
        configSection.addView(retryBtn)
        content.addView(configSection)

        settingsSection = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        settingsSection.addView(TextView(this).apply {
            text = "Donation Amount Presets"
            textSize = 14f
            setPadding(0, 6, 0, 4)
        })
        amountPresetsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
        }
        settingsSection.addView(amountPresetsRow)

        val customRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 8, 0, 4)
        }
        customAmountInput = EditText(this).apply {
            hint = "Custom amount"
            isSingleLine = true
            bindId(this, "custom_amount_input")
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                    customAmountDraft = s?.toString() ?: ""
                }
                override fun afterTextChanged(s: Editable?) {}
            })
            setOnEditorActionListener { _, actionId, event ->
                val isEnter = actionId == EditorInfo.IME_ACTION_DONE ||
                    (event != null && event.keyCode == KeyEvent.KEYCODE_ENTER && event.action == KeyEvent.ACTION_UP)
                if (isEnter) {
                    commitCustomAmount()
                    true
                } else {
                    false
                }
            }
        }
        customClearBtn = Button(this).apply {
            text = "Clear"
            bindId(this, "custom_amount_clear_btn")
            setOnClickListener {
                customAmountDraft = ""
                customAmountInput.setText("")
            }
        }
        customApplyBtn = Button(this).apply {
            text = "Apply"
            bindId(this, "custom_amount_apply_btn")
            setOnClickListener { commitCustomAmount() }
        }
        customRow.addView(customAmountInput)
        customRow.addView(customClearBtn)
        customRow.addView(customApplyBtn)
        settingsSection.addView(customRow)

        validationView = TextView(this).apply {
            textSize = 12f
            setPadding(0, 4, 0, 8)
        }
        settingsSection.addView(validationView)

        settingsSection.addView(TextView(this).apply {
            text = "Reading Frequency (articles)"
            textSize = 14f
            setPadding(0, 6, 0, 4)
        })
        frequencyPresetsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
        }
        settingsSection.addView(frequencyPresetsRow)

        val saveRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 10, 0, 8)
        }
        saveTimestampInput = EditText(this).apply {
            hint = "Setup timestamp (ms)"
            isSingleLine = true
            bindId(this, "save_timestamp_input")
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        saveReminderBtn = Button(this).apply {
            text = "Save reminder"
            bindId(this, "save_reminder_btn")
            setOnClickListener {
                currentStepLabel = "ui: saveReminder"
                val ts = saveTimestampInput.text?.toString()?.trim()?.toLongOrNull()
                    ?: System.currentTimeMillis()
                dispatch(JSONObject().put("name", "saveReminder").put("timestamp", ts))
            }
        }
        saveRow.addView(saveTimestampInput)
        saveRow.addView(saveReminderBtn)
        settingsSection.addView(saveRow)

        content.addView(settingsSection)

        articleSection = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 6, 0, 8)
        }
        articleSection.addView(TextView(this).apply {
            text = "Article Reading & Prompt"
            textSize = 14f
            setPadding(0, 4, 0, 4)
        })
        articleSummaryView = TextView(this).apply {
            textSize = 12f
            setPadding(0, 2, 0, 6)
        }
        articleSection.addView(articleSummaryView)

        val promptRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
        }
        epochDayInput = EditText(this).apply {
            hint = "Current epoch day"
            isSingleLine = true
            bindId(this, "epoch_day_input")
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        consumePromptBtn = Button(this).apply {
            text = "Check reminder"
            bindId(this, "consume_prompt_btn")
            setOnClickListener {
                currentStepLabel = "ui: consumeReminderPrompt"
                val day = epochDayInput.text?.toString()?.trim()?.toLongOrNull()
                    ?: (System.currentTimeMillis() / 86400000L)
                dispatch(JSONObject().put("name", "consumeReminderPrompt").put("currentEpochDay", day))
            }
        }
        promptRow.addView(epochDayInput)
        promptRow.addView(consumePromptBtn)
        articleSection.addView(promptRow)

        reminderBannerView = TextView(this).apply {
            textSize = 13f
            setTextColor(Color.parseColor("#047857"))
            setPadding(0, 6, 0, 4)
        }
        articleSection.addView(reminderBannerView)
        content.addView(articleSection)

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
        customAmountDraft = ""
        customAmountInput.setText("")
        saveTimestampInput.setText("")
        epochDayInput.setText("")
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

    private fun commitCustomAmount() {
        currentStepLabel = "ui: enterCustomAmount"
        val txt = customAmountInput.text?.toString() ?: customAmountDraft
        dispatch(JSONObject().put("name", "enterCustomAmount").put("text", txt))
    }

    private fun render() {
        stepView.text = "Step: $currentStepLabel"
        val snap = pageOwner.snapshot()
        val state = snap.optJSONObject("state") ?: JSONObject()
        val persistence = snap.optJSONObject("persistence") ?: JSONObject()

        val surface = state.optString("surface", "settings")
        val sessionId = state.optString("sessionId", "")
        surfaceView.text = "Surface: $surface | Session: $sessionId | Available: ${snap.optBoolean("featureAvailable", false)}"

        val error = state.optString("error", "")
        val retryVisible = state.optBoolean("retryVisible", false)
        configSection.visibility = if (retryVisible || error.isNotEmpty()) View.VISIBLE else View.GONE
        configErrorView.text = if (error.isNotEmpty()) "Error: $error" else ""
        retryBtn.visibility = if (retryVisible) View.VISIBLE else View.GONE

        val isArticle = surface == "article" || surface == "donation_reminder"
        settingsSection.visibility = if (isArticle) View.GONE else View.VISIBLE
        articleSection.visibility = if (isArticle) View.VISIBLE else View.GONE

        val amounts = readDoublePresets(state.optJSONArray("amountPresets"), listOf(1.0, 3.0, 5.0))
        val selectedAmount = if (state.has("selectedAmount")) state.optDouble("selectedAmount") else null
        rebuildAmountButtons(amounts, selectedAmount)

        val amountError = state.optString("amountError", "")
        val amountSource = state.optString("amountSource", "")
        val confirmEnabled = state.optBoolean("confirmEnabled", true)
        validationView.text = "Amount: ${selectedAmount ?: "-"} | Source: ${amountSource.ifEmpty { "-" }} | Error: ${amountError.ifEmpty { "none" }} | Confirm: $confirmEnabled"
        saveReminderBtn.isEnabled = confirmEnabled

        val freqs = readIntPresets(state.optJSONArray("frequencyPresets"), listOf(5, 10, 20))
        val selectedFreq = if (state.has("selectedFrequency")) state.optInt("selectedFrequency") else null
        rebuildFrequencyButtons(freqs, selectedFreq)

        articleSummaryView.text = "Visits: ${persistence.optInt("articleVisit", 0)}/${persistence.optInt("articleFrequency", 0)} | Ready: ${persistence.optBoolean("isReminderReady", false)} | Shown: ${persistence.optInt("timesReminderShown", 0)} | Goals: ${persistence.optInt("goalReachedCount", 0)}"
        val reminderVisible = state.optBoolean("reminderVisible", false)
        reminderBannerView.text = if (reminderVisible) "Donation reminder visible!" else "Reminder visible: false"

        status.text = JSONObject().put("state", state).put("persistence", persistence).toString(2)
    }

    private fun readDoublePresets(arr: JSONArray?, fallback: List<Double>): List<Double> {
        if (arr == null || arr.length() == 0) return fallback
        return (0 until arr.length()).map { arr.optDouble(it) }
    }

    private fun readIntPresets(arr: JSONArray?, fallback: List<Int>): List<Int> {
        if (arr == null || arr.length() == 0) return fallback
        return (0 until arr.length()).map { arr.optInt(it) }
    }

    private fun rebuildAmountButtons(amounts: List<Double>, selected: Double?) {
        if (amounts != renderedAmountPresets) {
            amountPresetsRow.removeAllViews()
            renderedAmountPresets = amounts
            amounts.forEachIndexed { idx, amt ->
                val btn = Button(this).apply {
                    bindId(this, "amount_preset_$idx")
                    layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
                    setOnClickListener {
                        currentStepLabel = "ui: selectDonationPreset"
                        dispatch(JSONObject().put("name", "selectDonationPreset").put("amount", amt).put("index", idx))
                    }
                }
                amountPresetsRow.addView(btn)
            }
        }
        amounts.forEachIndexed { idx, amt ->
            val child = amountPresetsRow.getChildAt(idx) as? Button ?: return@forEachIndexed
            val mark = if (selected != null && kotlin.math.abs(selected - amt) < 1e-6) " *" else ""
            val label = if (amt % 1.0 == 0.0) amt.toInt().toString() else amt.toString()
            child.text = "$$label$mark"
        }
    }

    private fun rebuildFrequencyButtons(freqs: List<Int>, selected: Int?) {
        if (freqs != renderedFrequencyPresets) {
            frequencyPresetsRow.removeAllViews()
            renderedFrequencyPresets = freqs
            freqs.forEachIndexed { idx, freq ->
                val btn = Button(this).apply {
                    bindId(this, "frequency_preset_$idx")
                    layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
                    setOnClickListener {
                        currentStepLabel = "ui: selectReadFrequency"
                        dispatch(JSONObject().put("name", "selectReadFrequency").put("frequency", freq).put("index", idx))
                    }
                }
                frequencyPresetsRow.addView(btn)
            }
        }
        freqs.forEachIndexed { idx, freq ->
            val child = frequencyPresetsRow.getChildAt(idx) as? Button ?: return@forEachIndexed
            val mark = if (selected != null && selected == freq) " *" else ""
            child.text = "${freq}x$mark"
        }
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
