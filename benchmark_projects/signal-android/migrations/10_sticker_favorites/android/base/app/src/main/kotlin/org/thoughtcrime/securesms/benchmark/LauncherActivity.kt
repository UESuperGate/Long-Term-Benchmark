package org.thoughtcrime.securesms.benchmark

import android.app.Activity
import android.graphics.Color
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

/** Launcher activity for Signal stickers (v8.30.3 base): renders interactive sticker controls bound to StickerScreenOwner. */
class LauncherActivity : Activity() {
    private lateinit var owner: StickerScreenOwner
    private lateinit var stepView: TextView
    private lateinit var contentContainer: LinearLayout
    private lateinit var searchInputView: EditText
    private val mainHandler = Handler(Looper.getMainLooper())
    private var currentStepLabel: String = "Ready"
    private var suppressTextEvents: Boolean = false

    fun pageOwner(): StickerScreenOwner = owner

    fun renderLiveState(stepLabel: String, @Suppress("UNUSED_PARAMETER") snapshotJson: String) {
        currentStepLabel = stepLabel
        refreshUi()
    }

    private fun compactButton(
        label: String,
        cd: String,
        enabled: Boolean = true,
        onClick: () -> Unit
    ): Button = Button(this).apply {
        text = label
        contentDescription = cd
        isEnabled = enabled
        textSize = 11f
        isAllCaps = false
        minHeight = 0
        minimumHeight = 0
        minWidth = 0
        minimumWidth = 0
        setPadding(14, 8, 14, 8)
        setOnClickListener { onClick() }
    }

    private fun addWrappedButtons(parent: LinearLayout, buttons: List<Button>, perRow: Int = 2) {
        var idx = 0
        while (idx < buttons.size) {
            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 2, 0, 2)
            }
            val end = minOf(idx + perRow, buttons.size)
            for (i in idx until end) {
                row.addView(buttons[i])
            }
            parent.addView(row)
            idx = end
        }
    }

    private fun refreshUi() {
        stepView.text = "Signal stickers (v8.30.3 base) · $currentStepLabel"
        (searchInputView.parent as? LinearLayout)?.removeView(searchInputView)
        contentContainer.removeAllViews()

        val snap = owner.snapshot()

        // Top action bar
        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 2, 0, 6)
        }
        topRow.addView(compactButton("Open Keyboard", "conv_open_keyboard_btn") {
            owner.dispatch(JSONObject().put("name", "openKeyboard"))
            currentStepLabel = "ui: openKeyboard"
            refreshUi()
        })
        topRow.addView(compactButton("Manage Stickers", "conv_open_management_btn") {
            owner.dispatch(JSONObject().put("name", "openManagement"))
            currentStepLabel = "ui: openManagement"
            refreshUi()
        })
        topRow.addView(TextView(this).apply {
            text = "  Favs: ${snap.optInt("favoriteCount", 0)}"
            textSize = 11f
        })
        contentContainer.addView(topRow)

        // Conversation preview stickers
        val previewStickers = snap.optJSONArray("previewStickers") ?: JSONArray()
        if (previewStickers.length() > 0) {
            val previewBtns = mutableListOf<Button>()
            for (i in 0 until previewStickers.length()) {
                val ps = previewStickers.getJSONObject(i)
                val pid = ps.getString("packId")
                val pkey = ps.optString("packKey", "")
                val sid = ps.getInt("stickerId")
                val emoji = ps.optString("emoji", "")
                val shortPack = if (pid.length > 12) pid.take(12) else pid
                val label = "Preview ${if (emoji.isNotEmpty()) "$emoji " else ""}#$sid ($shortPack)"
                previewBtns += compactButton(label, "conv_preview_sticker_${pid}_${sid}") {
                    owner.dispatch(
                        JSONObject()
                            .put("name", "openStickerPreview")
                            .put("packId", pid)
                            .put("packKey", pkey)
                            .put("stickerId", sid)
                            .put("emoji", emoji)
                    )
                    currentStepLabel = "ui: openStickerPreview $pid/$sid"
                    refreshUi()
                }
            }
            addWrappedButtons(contentContainer, previewBtns, perRow = 2)
        }

        // Active Sticker Preview Bottom Sheet
        val preview = snap.optJSONObject("preview")
        if (preview != null && preview.optBoolean("isShowing", false)) {
            val pCard = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(12, 10, 12, 10)
                setBackgroundColor(Color.parseColor("#EEF4FF"))
            }
            val pPackId = preview.optString("packId", "")
            val pStickerId = preview.optInt("stickerId", 0)
            pCard.addView(TextView(this).apply {
                text = "Sticker Preview: $pPackId #$pStickerId"
                textSize = 12f
            })
            val pRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            if (!preview.isNull("shownFavorite")) {
                val isFav = preview.optBoolean("shownFavorite", false)
                pRow.addView(compactButton(if (isFav) "Remove Favorite" else "Add Favorite", "preview_favorite_btn") {
                    owner.dispatch(JSONObject().put("name", "previewFavoriteClick"))
                    currentStepLabel = "ui: previewFavoriteClick"
                    refreshUi()
                })
            }
            pRow.addView(compactButton("Dismiss", "preview_dismiss_btn") {
                owner.dispatch(JSONObject().put("name", "previewDismiss"))
                currentStepLabel = "ui: previewDismiss"
                refreshUi()
            })
            pCard.addView(pRow)

            if (preview.optBoolean("showRemoveFavoriteDialog", false)) {
                val dlg = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    setPadding(8, 6, 8, 6)
                    setBackgroundColor(Color.parseColor("#FFE8E8"))
                }
                dlg.addView(TextView(this).apply {
                    text = "Remove from favorites?"
                    textSize = 11f
                })
                val dRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                dRow.addView(compactButton("Remove", "preview_remove_fav_confirm_btn") {
                    owner.dispatch(JSONObject().put("name", "previewRemoveFavoriteConfirm"))
                    currentStepLabel = "ui: previewRemoveFavoriteConfirm"
                    refreshUi()
                })
                dRow.addView(compactButton("Cancel", "preview_remove_fav_deny_btn") {
                    owner.dispatch(JSONObject().put("name", "previewRemoveFavoriteDeny"))
                    currentStepLabel = "ui: previewRemoveFavoriteDeny"
                    refreshUi()
                })
                dlg.addView(dRow)
                pCard.addView(dlg)
            }
            contentContainer.addView(pCard)
        }

        // Active Sticker Management Screen
        val mgmt = snap.optJSONObject("management")
        if (mgmt != null) {
            val mCard = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(12, 10, 12, 10)
                setBackgroundColor(Color.parseColor("#FFF8EE"))
            }
            val mHeader = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            mHeader.addView(TextView(this).apply {
                text = "Sticker Management"
                textSize = 13f
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
            if (mgmt.optBoolean("multiSelectEnabled", false)) {
                mHeader.addView(compactButton("Remove Selected", "mgmt_remove_selected_btn") {
                    owner.dispatch(JSONObject().put("name", "managementRemoveSelected"))
                    currentStepLabel = "ui: managementRemoveSelected"
                    refreshUi()
                })
            }
            mCard.addView(mHeader)

            val dialog = mgmt.optJSONObject("dialog")
            if (dialog != null) {
                val dBox = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    setPadding(8, 6, 8, 6)
                    setBackgroundColor(Color.parseColor("#FFE8E8"))
                }
                dBox.addView(TextView(this).apply {
                    text = "${dialog.optString("title")}: ${dialog.optString("body")}"
                    textSize = 11f
                })
                val dRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                dRow.addView(compactButton(dialog.optString("confirm", "Confirm"), "mgmt_dialog_confirm_btn") {
                    owner.dispatch(JSONObject().put("name", "managementDialogConfirm"))
                    currentStepLabel = "ui: managementDialogConfirm"
                    refreshUi()
                })
                dRow.addView(compactButton("Cancel", "mgmt_dialog_deny_btn") {
                    owner.dispatch(JSONObject().put("name", "managementDialogDeny"))
                    currentStepLabel = "ui: managementDialogDeny"
                    refreshUi()
                })
                dBox.addView(dRow)
                mCard.addView(dBox)
            }

            val snackbar = mgmt.optJSONObject("snackbar")
            if (snackbar != null) {
                val sbBox = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(8, 6, 8, 6)
                    setBackgroundColor(Color.parseColor("#E3F2FD"))
                }
                sbBox.addView(TextView(this).apply {
                    text = snackbar.optString("message", "")
                    textSize = 11f
                    layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                })
                if (!snackbar.isNull("actionLabel")) {
                    sbBox.addView(compactButton(snackbar.optString("actionLabel", "Undo"), "mgmt_snackbar_action_btn") {
                        owner.dispatch(JSONObject().put("name", "managementSnackbarAction"))
                        currentStepLabel = "ui: managementSnackbarAction"
                        refreshUi()
                    })
                }
                sbBox.addView(compactButton("Dismiss", "mgmt_snackbar_dismiss_btn") {
                    owner.dispatch(JSONObject().put("name", "managementSnackbarDismiss"))
                    currentStepLabel = "ui: managementSnackbarDismiss"
                    refreshUi()
                })
                mCard.addView(sbBox)
            }

            val mPacks = mgmt.optJSONArray("packs") ?: JSONArray()
            for (i in 0 until mPacks.length()) {
                val p = mPacks.getJSONObject(i)
                val pid = p.getString("id")
                val title = p.optString("title", "").ifEmpty { pid }
                val isSelected = p.optBoolean("isSelected", false)
                val row = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(0, 2, 0, 2)
                }
                row.addView(compactButton("${if (isSelected) "[x]" else "[ ]"} $title", "mgmt_pack_select_$pid") {
                    owner.dispatch(JSONObject().put("name", "managementToggleSelect").put("packId", pid))
                    currentStepLabel = "ui: managementToggleSelect $pid"
                    refreshUi()
                })
                val menuItems = p.optJSONArray("menuItems") ?: JSONArray()
                for (j in 0 until menuItems.length()) {
                    val item = menuItems.getString(j)
                    val shortLabel = when (item) {
                        "StickerManagement_menu_hide_pack" -> "Hide"
                        "StickerManagement_menu_remove_pack" -> "Remove"
                        else -> null
                    } ?: continue
                    row.addView(compactButton(shortLabel, "mgmt_menu_${pid}_${item}") {
                        owner.dispatch(JSONObject().put("name", "managementMenuClick").put("packId", pid).put("item", item))
                        currentStepLabel = "ui: managementMenuClick $pid/$shortLabel"
                        refreshUi()
                    })
                }
                mCard.addView(row)
            }
            contentContainer.addView(mCard)
        }

        // Active Sticker Keyboard
        val kb = snap.optJSONObject("keyboard")
        if (kb != null) {
            val kbCard = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(12, 10, 12, 10)
                setBackgroundColor(Color.parseColor("#F5F7FA"))
            }
            val searchRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            val query = kb.optString("searchQuery", "")
            if (searchInputView.text.toString() != query && !searchInputView.isFocused) {
                suppressTextEvents = true
                searchInputView.setText(query)
                searchInputView.setSelection(query.length)
                suppressTextEvents = false
            }
            searchInputView.layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            searchRow.addView(searchInputView)
            searchRow.addView(compactButton("Clear", "kb_search_clear_btn") {
                suppressTextEvents = true
                searchInputView.setText("")
                searchInputView.clearFocus()
                suppressTextEvents = false
                owner.dispatch(JSONObject().put("name", "keyboardSearch").put("query", ""))
                currentStepLabel = "ui: keyboardSearch clear"
                refreshUi()
            })
            kbCard.addView(searchRow)

            if (!kb.isNull("confirmRemovePack")) {
                val dlg = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(8, 6, 8, 6)
                    setBackgroundColor(Color.parseColor("#FFE8E8"))
                }
                dlg.addView(TextView(this).apply {
                    text = "Remove ${kb.optString("confirmRemovePack")}?"
                    textSize = 11f
                    layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                })
                dlg.addView(compactButton("Confirm", "kb_confirm_remove_pack_btn") {
                    owner.dispatch(JSONObject().put("name", "keyboardConfirmRemovePack"))
                    currentStepLabel = "ui: keyboardConfirmRemovePack"
                    refreshUi()
                })
                dlg.addView(compactButton("Cancel", "kb_cancel_remove_pack_btn") {
                    owner.dispatch(JSONObject().put("name", "keyboardCancelRemovePack"))
                    currentStepLabel = "ui: keyboardCancelRemovePack"
                    refreshUi()
                })
                kbCard.addView(dlg)
            }

            val crf = kb.optJSONObject("confirmRemoveFavorite")
            if (crf != null) {
                val dlg = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(8, 6, 8, 6)
                    setBackgroundColor(Color.parseColor("#FFE8E8"))
                }
                dlg.addView(TextView(this).apply {
                    text = "Unfav #${crf.optInt("stickerId")}?"
                    textSize = 11f
                    layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                })
                dlg.addView(compactButton("Confirm", "kb_confirm_remove_fav_btn") {
                    owner.dispatch(JSONObject().put("name", "keyboardConfirmRemoveFavorite"))
                    currentStepLabel = "ui: keyboardConfirmRemoveFavorite"
                    refreshUi()
                })
                dlg.addView(compactButton("Cancel", "kb_cancel_remove_fav_btn") {
                    owner.dispatch(JSONObject().put("name", "keyboardCancelRemoveFavorite"))
                    currentStepLabel = "ui: keyboardCancelRemoveFavorite"
                    refreshUi()
                })
                kbCard.addView(dlg)
            }

            if (kb.optBoolean("hasNoSearchResults", false)) {
                kbCard.addView(TextView(this).apply {
                    text = "No search results"
                    textSize = 11f
                })
            }

            val favEnabled = kb.optBoolean("favoritesEnabled", false)
            val selectedPackId = if (kb.isNull("selectedPackId")) "" else kb.optString("selectedPackId", "")
            val packs = kb.optJSONArray("packs") ?: JSONArray()

            val tabButtons = mutableListOf<Button>()
            for (i in 0 until packs.length()) {
                val p = packs.getJSONObject(i)
                val pid = p.getString("id")
                val title = if (p.isNull("title")) pid else p.optString("title", pid)
                val prefix = if (pid == selectedPackId) "*" else ""
                val shortTab = if (title.length > 16) title.take(16) else title
                tabButtons += compactButton("$prefix$shortTab", "kb_pack_tab_$pid") {
                    owner.dispatch(JSONObject().put("name", "keyboardTapPack").put("packId", pid))
                    currentStepLabel = "ui: keyboardTapPack $pid"
                    refreshUi()
                }
            }
            addWrappedButtons(kbCard, tabButtons, perRow = 3)

            for (i in 0 until packs.length()) {
                val p = packs.getJSONObject(i)
                val pid = p.getString("id")
                val pkey = if (p.isNull("packKey")) null else p.optString("packKey", "")
                val title = if (p.isNull("title")) pid else p.optString("title", pid)
                val hdr = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(0, 4, 0, 2)
                }
                hdr.addView(TextView(this).apply {
                    text = "$title (${p.optInt("stickerCount", 0)})"
                    textSize = 11f
                    layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                })
                if (pid == "media-keyboard-recents") {
                    hdr.addView(compactButton("Clear Recents", "kb_clear_recents_btn") {
                        owner.dispatch(JSONObject().put("name", "keyboardClearRecents"))
                        currentStepLabel = "ui: keyboardClearRecents"
                        refreshUi()
                    })
                }
                if (pkey != null && pkey.isNotEmpty()) {
                    hdr.addView(compactButton("Remove Pack", "kb_pack_remove_$pid") {
                        owner.dispatch(JSONObject().put("name", "keyboardRemovePack").put("packId", pid).put("packKey", pkey))
                        currentStepLabel = "ui: keyboardRemovePack $pid"
                        refreshUi()
                    })
                }
                kbCard.addView(hdr)

                val stickers = p.optJSONArray("stickers") ?: JSONArray()
                for (j in 0 until stickers.length()) {
                    val s = stickers.getJSONObject(j)
                    val sPackId = s.getString("packId")
                    val sid = s.getLong("stickerId")
                    val emoji = if (s.isNull("emoji")) "" else s.optString("emoji", "")
                    val isFav = s.optBoolean("isFavorite", false)
                    val sRow = LinearLayout(this).apply {
                        orientation = LinearLayout.HORIZONTAL
                        setPadding(0, 1, 0, 1)
                    }
                    sRow.addView(compactButton("${if (emoji.isNotEmpty()) "$emoji " else ""}#$sid", "kb_sticker_${sPackId}_${sid}") {
                        owner.dispatch(
                            JSONObject()
                                .put("name", "keyboardTapSticker")
                                .put("sectionId", pid)
                                .put("packId", sPackId)
                                .put("stickerId", sid)
                        )
                        currentStepLabel = "ui: keyboardTapSticker $sPackId/$sid"
                        refreshUi()
                    }.apply {
                        setOnLongClickListener {
                            owner.dispatch(
                                JSONObject()
                                    .put("name", "keyboardLongPressSticker")
                                    .put("sectionId", pid)
                                    .put("packId", sPackId)
                                    .put("stickerId", sid)
                            )
                            currentStepLabel = "ui: keyboardLongPressSticker $sPackId/$sid"
                            refreshUi()
                            true
                        }
                    })
                    if (favEnabled) {
                        if (!isFav) {
                            sRow.addView(compactButton("+Fav", "kb_sticker_add_fav_${pid}_${sPackId}_${sid}") {
                                owner.dispatch(
                                    JSONObject()
                                        .put("name", "keyboardAddToFavorites")
                                        .put("sectionId", pid)
                                        .put("packId", sPackId)
                                        .put("stickerId", sid)
                                )
                                currentStepLabel = "ui: keyboardAddToFavorites $sPackId/$sid"
                                refreshUi()
                            })
                        } else {
                            if (pid == "media-keyboard-favorites") {
                                sRow.addView(compactButton("Top", "kb_sticker_move_top_${pid}_${sPackId}_${sid}") {
                                    owner.dispatch(
                                        JSONObject()
                                            .put("name", "keyboardMoveFavoriteToTop")
                                            .put("sectionId", pid)
                                            .put("packId", sPackId)
                                            .put("stickerId", sid)
                                    )
                                    currentStepLabel = "ui: keyboardMoveFavoriteToTop $sPackId/$sid"
                                    refreshUi()
                                })
                            }
                            sRow.addView(compactButton("-Fav", "kb_sticker_rem_fav_${pid}_${sPackId}_${sid}") {
                                owner.dispatch(
                                    JSONObject()
                                        .put("name", "keyboardRemoveFavorite")
                                        .put("sectionId", pid)
                                        .put("packId", sPackId)
                                        .put("stickerId", sid)
                                )
                                currentStepLabel = "ui: keyboardRemoveFavorite $sPackId/$sid"
                                refreshUi()
                            })
                        }
                    }
                    kbCard.addView(sRow)
                }
            }
            contentContainer.addView(kbCard)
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
        owner = StickerScreenOwner(this)
        searchInputView = EditText(this).apply {
            hint = "Search stickers..."
            contentDescription = "kb_search_input"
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
                    owner.dispatch(JSONObject().put("name", "keyboardSearch").put("query", s?.toString() ?: ""))
                    currentStepLabel = "ui: keyboardSearch"
                    mainHandler.post { refreshUi() }
                }
            })
        }
        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            owner.mount(JSONObject())
            owner.dispatch(JSONObject().put("name", "openKeyboard"))
        }
        stepView = TextView(this).apply {
            text = "Signal stickers"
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
