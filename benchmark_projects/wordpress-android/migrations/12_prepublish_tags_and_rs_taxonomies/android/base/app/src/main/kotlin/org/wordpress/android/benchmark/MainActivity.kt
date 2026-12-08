package org.wordpress.android.benchmark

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

/** Launcher activity for WordPress base (27.1): legacy plain-text tags, TermSelectionVM picker, and settings. */
class MainActivity : Activity() {
    private lateinit var owner: PrepublishTagsOwner
    private lateinit var stepView: TextView
    private lateinit var contentContainer: LinearLayout
    private lateinit var tagsInputView: EditText
    private lateinit var pickerSearchView: EditText
    private lateinit var addTermNameView: EditText
    private val mainHandler = Handler(Looper.getMainLooper())
    private var currentStepLabel: String = "Ready"
    private var suppressTextEvents: Boolean = false
    private var selectedParentId: Long? = null

    fun pageOwner(): PrepublishTagsOwner = owner

    fun renderLiveState(stepLabel: String, @Suppress("UNUSED_PARAMETER") snapshotJson: String) {
        currentStepLabel = stepLabel
        refreshUi()
    }

    private fun handleSystemBack() {
        owner.dispatch(JSONObject().put("name", "prepublishDeviceBack"))
        currentStepLabel = "ui: prepublishDeviceBack"
        refreshUi()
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

    private fun detachParent(view: EditText) {
        (view.parent as? LinearLayout)?.removeView(view)
    }

    private fun makePersistentInput(cd: String, hintText: String): EditText = EditText(this).apply {
        hint = hintText
        contentDescription = cd
        showSoftInputOnFocus = false
        textSize = 14f
        setPadding(12, 10, 12, 10)
        setBackgroundColor(Color.WHITE)
    }

    private fun refreshUi() {
        stepView.text = "WordPress Taxonomies (27.1 base) · $currentStepLabel"
        detachParent(tagsInputView)
        detachParent(pickerSearchView)
        detachParent(addTermNameView)
        contentContainer.removeAllViews()

        val snap = owner.snapshot()
        val post = snap.optJSONObject("post") ?: JSONObject()

        // Top controls
        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 6, 0, 10)
        }
        topRow.addView(Button(this).apply {
            text = "Open Prepublish"
            contentDescription = "wp_open_prepublish"
            setOnClickListener {
                owner.dispatch(JSONObject().put("name", "openPrepublish"))
                currentStepLabel = "ui: openPrepublish"
                refreshUi()
            }
        })
        topRow.addView(TextView(this).apply {
            text = "  Post ${post.optString("status", "draft")} | synced=${post.optBoolean("isSynced", false)}"
            textSize = 12f
        })
        contentContainer.addView(topRow)

        // Prepublish panel (27.1 legacy text tags)
        val prepublish = snap.optJSONObject("prepublish") ?: JSONObject()
        val screen = if (prepublish.isNull("currentScreen")) "" else prepublish.optString("currentScreen", "")
        if (screen == "HOME") {
            val card = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(16, 16, 16, 16)
                setBackgroundColor(Color.parseColor("#FFF8EE"))
            }
            card.addView(TextView(this).apply {
                text = "Prepublish Home (base)"
                textSize = 15f
            })
            val tagsSum = if (prepublish.isNull("homeTagsSummary")) "none" else prepublish.optString("homeTagsSummary", "none")
            card.addView(Button(this).apply {
                text = "Tags: $tagsSum"
                contentDescription = "prepublish_tags_row"
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "prepublishOpenTags"))
                    currentStepLabel = "ui: prepublishOpenTags"
                    refreshUi()
                }
            })
            val actions = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            actions.addView(Button(this).apply {
                text = "Dismiss"
                contentDescription = "prepublish_sheet_dismiss"
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "prepublishDragDismiss"))
                    currentStepLabel = "ui: prepublishDragDismiss"
                    refreshUi()
                }
            })
            actions.addView(Button(this).apply {
                text = "Publish"
                contentDescription = "prepublish_publish_btn"
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "prepublishPublish"))
                    currentStepLabel = "ui: prepublishPublish"
                    refreshUi()
                }
            })
            card.addView(actions)
            contentContainer.addView(card)
        } else if (screen == "TAGS") {
            val card = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(16, 16, 16, 16)
                setBackgroundColor(Color.parseColor("#FFF8EE"))
            }
            val bar = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            bar.addView(Button(this).apply {
                text = "← Back"
                contentDescription = "prepublish_tags_toolbar_back"
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "prepublishTagsToolbarBack"))
                    currentStepLabel = "ui: prepublishTagsToolbarBack"
                    refreshUi()
                }
            })
            bar.addView(Button(this).apply {
                text = "Add"
                contentDescription = "prepublish_tags_add_btn"
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "prepublishTagsAddTag").put("tag", tagsInputView.text.toString()))
                    currentStepLabel = "ui: prepublishTagsAddTag"
                    refreshUi()
                }
            })
            bar.addView(Button(this).apply {
                text = "Dismiss"
                contentDescription = "prepublish_sheet_dismiss"
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "prepublishDragDismiss"))
                    currentStepLabel = "ui: prepublishDragDismiss"
                    refreshUi()
                }
            })
            card.addView(bar)
            card.addView(TextView(this).apply {
                text = "Legacy comma-separated tags input (27.1)"
                textSize = 12f
            })
            card.addView(tagsInputView)
            contentContainer.addView(card)
        }

        // Term picker
        val picker = snap.optJSONObject("termPicker")
        if (picker != null) {
            val card = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(16, 16, 16, 16)
                setBackgroundColor(Color.parseColor("#F5F8FF"))
            }
            val bar = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            bar.addView(Button(this).apply {
                text = "+ Add"
                contentDescription = "picker_add_term_btn"
                setOnClickListener {
                    selectedParentId = null
                    owner.dispatch(JSONObject().put("name", "pickerOpenAddDialog"))
                    currentStepLabel = "ui: pickerOpenAddDialog"
                    refreshUi()
                }
            })
            bar.addView(Button(this).apply {
                text = "Clear"
                contentDescription = "picker_search_clear_btn"
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "pickerSearch").put("query", ""))
                    currentStepLabel = "ui: pickerSearch clear"
                    refreshUi()
                }
            })
            bar.addView(Button(this).apply {
                text = "Save"
                contentDescription = "picker_save_btn"
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "pickerSave"))
                    currentStepLabel = "ui: pickerSave"
                    refreshUi()
                }
            })
            card.addView(bar)

            val query = picker.optString("searchQuery", "")
            if (pickerSearchView.text.toString() != query) {
                suppressTextEvents = true
                pickerSearchView.setText(query)
                pickerSearchView.setSelection(query.length)
                suppressTextEvents = false
            }
            card.addView(pickerSearchView)

            if (picker.optBoolean("showAddDialog", false)) {
                val dlg = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    setPadding(12, 12, 12, 12)
                    setBackgroundColor(Color.parseColor("#E6EEFF"))
                }
                dlg.addView(Button(this).apply {
                    text = "Confirm Create Term"
                    contentDescription = "picker_add_confirm_btn"
                    setOnClickListener {
                        val ev = JSONObject()
                            .put("name", "pickerConfirmAddTerm")
                            .put("termName", addTermNameView.text.toString())
                        selectedParentId?.let { ev.put("parentId", it) }
                        owner.dispatch(ev)
                        suppressTextEvents = true
                        addTermNameView.setText("")
                        suppressTextEvents = false
                        selectedParentId = null
                        currentStepLabel = "ui: pickerConfirmAddTerm"
                        refreshUi()
                    }
                })
                dlg.addView(addTermNameView)
                val parents = picker.optJSONArray("parentOptions") ?: JSONArray()
                for (i in 0 until parents.length()) {
                    val opt = parents.getJSONObject(i)
                    val pid = opt.getLong("id")
                    dlg.addView(Button(this).apply {
                        text = "Parent: ${opt.optString("name")} (#$pid)"
                        contentDescription = "picker_add_parent_$pid"
                        setOnClickListener {
                            selectedParentId = pid
                        }
                    })
                }
                card.addView(dlg)
            }

            if (!picker.isNull("error") && picker.optString("error", "").isNotEmpty()) {
                card.addView(Button(this).apply {
                    text = "Retry"
                    contentDescription = "picker_retry_btn"
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "pickerRetry"))
                        currentStepLabel = "ui: pickerRetry"
                        refreshUi()
                    }
                })
            }

            val terms = picker.optJSONArray("terms") ?: JSONArray()
            for (i in 0 until terms.length()) {
                val item = terms.getJSONObject(i)
                val id = item.getLong("id")
                val name = item.optString("name")
                val checked = item.optBoolean("isSelected", false)
                card.addView(Button(this).apply {
                    text = "${if (checked) "[x]" else "[ ]"} $name (#$id)"
                    contentDescription = "picker_term_row_$id"
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "pickerToggleTerm").put("termId", id))
                        currentStepLabel = "ui: pickerToggleTerm $id"
                        refreshUi()
                    }
                })
            }
            contentContainer.addView(card)
        }

        // Category Detail / Tags Settings
        val cats = snap.optJSONObject("categoriesSettings") ?: JSONObject()
        if (cats.optBoolean("detailActive", false)) {
            val card = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(16, 12, 16, 12)
                setBackgroundColor(Color.parseColor("#F9F2F4"))
            }
            card.addView(TextView(this).apply {
                text = "Category Detail (${cats.optString("deleteStatus")})"
                textSize = 13f
            })
            card.addView(Button(this).apply {
                text = "Delete Category"
                contentDescription = "category_delete_btn"
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "deleteCategory"))
                    currentStepLabel = "ui: deleteCategory"
                    refreshUi()
                }
            })
            contentContainer.addView(card)
        }

        val tagsSettings = snap.optJSONObject("tagsSettings") ?: JSONObject()
        val tagIds = tagsSettings.optJSONArray("tagIds") ?: JSONArray()
        val tagNames = tagsSettings.optJSONArray("tagNames") ?: JSONArray()
        if (tagIds.length() > 0) {
            val card = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(16, 12, 16, 12)
                setBackgroundColor(Color.parseColor("#F3F6EE"))
            }
            for (i in 0 until tagIds.length()) {
                val rid = tagIds.getLong(i)
                val tname = if (i < tagNames.length()) tagNames.getString(i) else "#$rid"
                card.addView(Button(this).apply {
                    text = "Delete Tag: $tname (#$rid)"
                    contentDescription = "tag_delete_btn_$rid"
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "deleteTag").put("remoteTermId", rid))
                        currentStepLabel = "ui: deleteTag $rid"
                        refreshUi()
                    }
                })
            }
            contentContainer.addView(card)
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
        owner = PrepublishTagsOwner(this)
        if (Build.VERSION.SDK_INT >= 33) {
            onBackInvokedDispatcher.registerOnBackInvokedCallback(0) {
                handleSystemBack()
            }
        }
        tagsInputView = makePersistentInput("prepublish_tags_input", "Enter tags...").apply {
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
                override fun afterTextChanged(s: Editable?) {
                    if (suppressTextEvents) return
                    owner.dispatch(JSONObject().put("name", "prepublishTagsTypeInput").put("text", s?.toString() ?: ""))
                    currentStepLabel = "ui: prepublishTagsTypeInput"
                    mainHandler.post { refreshUi() }
                }
            })
            setOnKeyListener { _, keyCode, event ->
                if (keyCode == KeyEvent.KEYCODE_DEL && event.action == KeyEvent.ACTION_DOWN && text.isNullOrEmpty()) {
                    owner.dispatch(JSONObject().put("name", "prepublishTagsBackspace"))
                    currentStepLabel = "ui: prepublishTagsBackspace"
                    mainHandler.post { refreshUi() }
                    true
                } else {
                    false
                }
            }
        }
        pickerSearchView = makePersistentInput("picker_search_input", "Search terms...").apply {
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
                override fun afterTextChanged(s: Editable?) {
                    if (suppressTextEvents) return
                    owner.dispatch(JSONObject().put("name", "pickerSearch").put("query", s?.toString() ?: ""))
                    currentStepLabel = "ui: pickerSearch"
                    mainHandler.post { refreshUi() }
                }
            })
        }
        addTermNameView = makePersistentInput("picker_add_name_input", "New term name")

        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            owner.mount(JSONObject())
            owner.dispatch(JSONObject().put("name", "openPrepublish"))
        }
        stepView = TextView(this).apply {
            text = "WordPress Taxonomies (base)"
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
