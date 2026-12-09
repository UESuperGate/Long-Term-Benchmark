package org.wikipedia.benchmark

import android.app.Activity
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.text.Editable
import android.text.TextWatcher
import android.view.KeyEvent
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

/** Launcher activity for Wikipedia editing (r/50610 final): interactive UI controls bound to EditingOwner. */
class LauncherActivity : Activity() {
    private lateinit var owner: EditingOwner
    private lateinit var stepView: TextView
    private lateinit var contentContainer: LinearLayout
    private lateinit var wikitextInputView: EditText
    private val mainHandler = Handler(Looper.getMainLooper())
    private var currentStepLabel: String = "Ready"
    private var suppressTextEvents: Boolean = false

    fun pageOwner(): EditingOwner = owner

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

    private fun handleSystemBack() {
        owner.dispatch(JSONObject().put("name", "pressBack"))
        currentStepLabel = "ui: pressBack"
        refreshUi()
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.keyCode == KeyEvent.KEYCODE_BACK) {
            if (event.action == KeyEvent.ACTION_UP) {
                handleSystemBack()
            }
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        handleSystemBack()
    }

    private fun mapMenuItem(rawItem: String): Pair<String, String> = when (rawItem) {
        "menu_page_header_edit_description" -> "editDescription" to "Edit description"
        "menu_page_header_edit_lead_section" -> "editLeadSection" to "Edit lead section"
        else -> rawItem to rawItem
    }

    private fun refreshUi() {
        stepView.text = "Wikipedia editing (r/50610) · $currentStepLabel"
        detachParent(wikitextInputView)
        contentContainer.removeAllViews()

        val snap = owner.snapshot()
        val ui = owner.uiState()
        val activityName = if (snap.isNull("activity")) "none" else snap.optString("activity", "none")

        // Header bar
        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 4, 0, 8)
        }
        topRow.addView(TextView(this).apply {
            text = "Activity: $activityName"
            textSize = 13f
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        })
        topRow.addView(compactButton("Settings", "page_open_settings_btn") {
            owner.dispatch(JSONObject().put("name", "openSettings"))
            currentStepLabel = "ui: openSettings"
            refreshUi()
        })
        contentContainer.addView(topRow)

        // Popup menu
        val popup = snap.optJSONObject("popup")
        if (popup != null) {
            val card = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(16, 12, 16, 12)
                setBackgroundColor(Color.parseColor("#FFF8EC"))
            }
            card.addView(TextView(this).apply {
                text = "Edit Section Menu"
                textSize = 14f
                setPadding(0, 0, 0, 6)
            })
            val items = popup.optJSONArray("items") ?: JSONArray()
            for (i in 0 until items.length()) {
                val raw = items.getString(i)
                val (key, label) = mapMenuItem(raw)
                card.addView(compactButton(label, "edit_menu_item_$key") {
                    owner.dispatch(JSONObject().put("name", "chooseEditMenuItem").put("item", key))
                    currentStepLabel = "ui: chooseEditMenuItem $key"
                    refreshUi()
                })
            }
            card.addView(compactButton("Dismiss", "edit_menu_dismiss_btn") {
                owner.dispatch(JSONObject().put("name", "dismissEditMenu"))
                currentStepLabel = "ui: dismissEditMenu"
                refreshUi()
            })
            contentContainer.addView(card)
        }

        // Dialogs (editorChoice or alert)
        val dialog = snap.optJSONObject("dialog")
        if (dialog != null) {
            val dtype = dialog.optString("type")
            if (dtype == "editorChoice") {
                val card = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    setPadding(16, 12, 16, 12)
                    setBackgroundColor(Color.parseColor("#F5F8FF"))
                }
                card.addView(TextView(this).apply {
                    text = dialog.optString("title", "Choose editor")
                    textSize = 14f
                    setPadding(0, 0, 0, 6)
                })
                val selected = dialog.optString("selected", "visual")
                val dontShow = dialog.optBoolean("dontShowAgain", false)
                val showsDontShow = dialog.optBoolean("showsDontShowAgain", true)
                val confirmLabel = dialog.optString("confirmButton", "Continue")

                val optRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                optRow.addView(compactButton(
                    "${if (selected == "visual") "[●]" else "[ ]"} Visual",
                    "editor_choice_option_visual"
                ) {
                    owner.dispatch(JSONObject().put("name", "selectEditor").put("editor", "visual"))
                    currentStepLabel = "ui: selectEditor visual"
                    refreshUi()
                })
                optRow.addView(compactButton(
                    "${if (selected == "source") "[●]" else "[ ]"} Source",
                    "editor_choice_option_source"
                ) {
                    owner.dispatch(JSONObject().put("name", "selectEditor").put("editor", "source"))
                    currentStepLabel = "ui: selectEditor source"
                    refreshUi()
                })
                card.addView(optRow)

                card.addView(compactButton(
                    "${if (dontShow) "[x]" else "[ ]"} Don't show again${if (!showsDontShow) " (disabled)" else ""}",
                    "editor_choice_dont_show_again",
                    enabled = showsDontShow
                ) {
                    owner.dispatch(JSONObject().put("name", "toggleDontShowAgain"))
                    currentStepLabel = "ui: toggleDontShowAgain"
                    refreshUi()
                })

                val btnRow = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(0, 6, 0, 0)
                }
                btnRow.addView(compactButton("Cancel", "editor_choice_cancel_btn") {
                    owner.dispatch(JSONObject().put("name", "cancelEditorChoice"))
                    currentStepLabel = "ui: cancelEditorChoice"
                    refreshUi()
                })
                btnRow.addView(compactButton(confirmLabel, "editor_choice_confirm_btn") {
                    owner.dispatch(JSONObject().put("name", "confirmEditorChoice"))
                    currentStepLabel = "ui: confirmEditorChoice"
                    refreshUi()
                })
                card.addView(btnRow)
                contentContainer.addView(card)
            } else if (dtype == "alert") {
                val card = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    setPadding(16, 12, 16, 12)
                    setBackgroundColor(Color.parseColor("#FFEBEE"))
                }
                if (!dialog.isNull("title")) {
                    card.addView(TextView(this).apply {
                        text = dialog.optString("title")
                        textSize = 14f
                    })
                }
                if (!dialog.isNull("message")) {
                    card.addView(TextView(this).apply {
                        text = dialog.optString("message")
                        textSize = 13f
                        setPadding(0, 4, 0, 8)
                    })
                }
                val btnRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                if (!dialog.isNull("negative")) {
                    btnRow.addView(compactButton(dialog.optString("negative"), "dialog_negative_btn") {
                        owner.dispatch(JSONObject().put("name", "dialogNegative"))
                        currentStepLabel = "ui: dialogNegative"
                        refreshUi()
                    })
                }
                if (!dialog.isNull("positive")) {
                    btnRow.addView(compactButton(dialog.optString("positive"), "dialog_positive_btn") {
                        owner.dispatch(JSONObject().put("name", "dialogPositive"))
                        currentStepLabel = "ui: dialogPositive"
                        refreshUi()
                    })
                }
                card.addView(btnRow)
                contentContainer.addView(card)
            }
        }

        // Source editor or page screen
        val editor = snap.optJSONObject("editor")
        if (activityName == "EditSectionActivity" && editor != null) {
            val step = editor.optString("step", "loading")
            val editorText = ui.optString("editorText", "")
            val card = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(16, 12, 16, 12)
                setBackgroundColor(Color.parseColor("#F0F7F4"))
            }
            card.addView(TextView(this).apply {
                text = "Source Editor · ${editor.optString("title")} · §${editor.optInt("sectionId")} · $step"
                textSize = 14f
                setPadding(0, 0, 0, 6)
            })
            if (step == "editing") {
                if (wikitextInputView.text.toString() != editorText && !wikitextInputView.isFocused) {
                    suppressTextEvents = true
                    wikitextInputView.setText(editorText)
                    wikitextInputView.setSelection(editorText.length)
                    suppressTextEvents = false
                }
                card.addView(wikitextInputView)
                val actionRow = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(0, 8, 0, 0)
                }
                actionRow.addView(compactButton("Clear", "editor_wikitext_clear_btn") {
                    suppressTextEvents = true
                    wikitextInputView.setText("")
                    suppressTextEvents = false
                    owner.dispatch(JSONObject().put("name", "typeWikitext").put("text", ""))
                    currentStepLabel = "ui: clear wikitext"
                    refreshUi()
                })
                actionRow.addView(compactButton("Preview", "editor_next_btn") {
                    owner.dispatch(JSONObject().put("name", "editorNext"))
                    currentStepLabel = "ui: editorNext"
                    refreshUi()
                })
                card.addView(actionRow)
            } else {
                if (wikitextInputView.text.isNotEmpty()) {
                    suppressTextEvents = true
                    wikitextInputView.setText("")
                    suppressTextEvents = false
                }
                if (step == "preview" || step == "summary") {
                    card.addView(TextView(this).apply {
                        text = editorText
                        textSize = 12f
                        setPadding(8, 6, 8, 8)
                    })
                    card.addView(compactButton(if (step == "preview") "Next" else "Publish", "editor_next_btn") {
                        owner.dispatch(JSONObject().put("name", "editorNext"))
                        currentStepLabel = "ui: editorNext"
                        refreshUi()
                    })
                } else {
                    card.addView(TextView(this).apply {
                        text = "State: $step"
                        textSize = 13f
                    })
                }
            }
            contentContainer.addView(card)
        } else {
            if (wikitextInputView.text.isNotEmpty()) {
                suppressTextEvents = true
                wikitextInputView.setText("")
                suppressTextEvents = false
            }
            val page = snap.optJSONObject("page")
            if (page != null) {
                val card = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    setPadding(16, 12, 16, 12)
                    setBackgroundColor(Color.parseColor("#EEF2F7"))
                }
                val title = if (page.isNull("title")) "none" else page.optString("title", "none")
                val tabs = page.optInt("tabCount", 0)
                val loading = page.optBoolean("isLoading", false)
                card.addView(TextView(this).apply {
                    text = "Page: $title · tabs=$tabs${if (loading) " · loading" else ""}"
                    textSize = 14f
                    setPadding(0, 0, 0, 6)
                })
                card.addView(compactButton("Edit article", "page_edit_article_btn") {
                    owner.dispatch(JSONObject().put("name", "tapEditArticle"))
                    currentStepLabel = "ui: tapEditArticle"
                    refreshUi()
                })
                val sections = ui.optJSONArray("sections") ?: JSONArray()
                for (i in 0 until sections.length()) {
                    val sec = sections.getJSONObject(i)
                    val sid = sec.getInt("id")
                    val anchor = sec.optString("anchor", "")
                    val label = if (anchor.isNotEmpty()) "Edit §$sid ($anchor)" else "Edit §$sid"
                    card.addView(compactButton(label, "page_edit_pencil_$sid") {
                        owner.dispatch(JSONObject().put("name", "tapEditPencil").put("sectionId", sid))
                        currentStepLabel = "ui: tapEditPencil $sid"
                        refreshUi()
                    })
                }
                contentContainer.addView(card)
            }
        }

        // Settings panel
        val prefsList = ui.optJSONArray("preferences") ?: JSONArray()
        if (prefsList.length() > 0) {
            val card = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(16, 12, 16, 12)
                setBackgroundColor(Color.parseColor("#F3F6EE"))
            }
            card.addView(TextView(this).apply {
                text = "Settings"
                textSize = 14f
                setPadding(0, 0, 0, 6)
            })
            for (i in 0 until prefsList.length()) {
                val p = prefsList.getJSONObject(i)
                val key = p.getString("key")
                val title = p.optString("title", key)
                val visible = p.optBoolean("visible", true)
                val summary = if (p.isNull("summary")) "" else p.optString("summary", "")
                val label = when {
                    !visible -> "$title [hidden]"
                    summary.isNotEmpty() -> "$title · $summary"
                    else -> title
                }
                card.addView(compactButton(label, "settings_pref_$key", enabled = visible) {
                    owner.dispatch(JSONObject().put("name", "tapPreference").put("key", key))
                    currentStepLabel = "ui: tapPreference $key"
                    refreshUi()
                })
            }
            contentContainer.addView(card)
        }

        // Stored prefs summary
        val prefs = snap.optJSONObject("prefs") ?: JSONObject()
        val choice = if (prefs.isNull("editorModeChoice")) "null" else prefs.opt("editorModeChoice").toString()
        val showDlg = if (prefs.isNull("editorModeChoiceShowDialog")) "null" else prefs.opt("editorModeChoiceShowDialog").toString()
        contentContainer.addView(TextView(this).apply {
            text = "Prefs: editorModeChoice=$choice · showDialog=$showDlg"
            textSize = 11f
            setPadding(4, 8, 4, 4)
        })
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
        owner = EditingOwner(this)
        if (Build.VERSION.SDK_INT >= 33) {
            onBackInvokedDispatcher.registerOnBackInvokedCallback(0) {
                handleSystemBack()
            }
        }
        wikitextInputView = EditText(this).apply {
            hint = "Wikitext..."
            bindSemanticId("editor_wikitext_input")
            showSoftInputOnFocus = false
            textSize = 14f
            setPadding(12, 10, 12, 10)
            setBackgroundColor(Color.WHITE)
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
                override fun afterTextChanged(s: Editable?) {
                    if (suppressTextEvents) return
                    val txt = s?.toString() ?: ""
                    owner.dispatch(JSONObject().put("name", "typeWikitext").put("text", txt))
                    currentStepLabel = "ui: typeWikitext"
                    mainHandler.post { refreshUi() }
                }
            })
        }

        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            val previewPage = JSONObject()
                .put("revision", 500)
                .put("isArticle", true)
                .put("descriptionEditable", true)
                .put(
                    "sections",
                    JSONArray()
                        .put(JSONObject().put("id", 0).put("anchor", ""))
                        .put(JSONObject().put("id", 1).put("anchor", "Early_life"))
                )
                .put("wikitext", "Ada Lovelace was a mathematician.")
                .put("summaryRevisions", JSONArray().put(500).put(512))
            val previewGiven = JSONObject()
                .put("language", "en")
                .put("openPage", "Lovelace")
                .put("remoteConfig", JSONObject().put("androidv1", JSONObject().put("visualEditorEnabled", true)))
                .put("server", JSONObject().put("pages", JSONObject().put("Lovelace", previewPage)))
            owner.mount(previewGiven)
        }

        stepView = TextView(this).apply {
            text = "Wikipedia editing (r/50610)"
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
