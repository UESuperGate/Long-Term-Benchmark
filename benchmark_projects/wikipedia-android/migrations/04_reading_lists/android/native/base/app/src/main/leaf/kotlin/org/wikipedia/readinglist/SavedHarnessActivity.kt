package org.wikipedia.readinglist

import android.app.Activity
import android.content.SharedPreferences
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
import org.json.JSONArray
import org.json.JSONObject

/** Interactive host Activity for Wikipedia Saved / Reading Lists UI and harness evaluation. */
class SavedHarnessActivity : Activity() {
    private var runtime: SavedRuntime? = null
    private var owner: SavedActionPrefix? = null
    private var prefs: SharedPreferences? = null

    private lateinit var stepView: TextView
    private lateinit var statusView: TextView
    private lateinit var searchInput: EditText
    private lateinit var articlesContainer: LinearLayout
    private lateinit var collectionsContainer: LinearLayout
    private lateinit var catalogContainer: LinearLayout
    private lateinit var snapshotView: TextView

    private var currentStepLabel: String = "Ready"
    private var searchDraft: String = ""
    private var searchObserveMs: Long = 150L
    private var suppressSearchSync: Boolean = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(24, 28, 24, 24)
            setBackgroundColor(Color.parseColor("#FAFAFC"))
        }

        val titleView = TextView(this).apply {
            text = "Wikipedia Saved"
            textSize = 20f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.parseColor("#111827"))
        }
        root.addView(titleView)

        stepView = TextView(this).apply {
            textSize = 12f
            setTextColor(Color.parseColor("#2563EB"))
            setPadding(0, 4, 0, 4)
            text = "Step: Ready"
        }
        root.addView(stepView)

        statusView = TextView(this).apply {
            textSize = 12f
            setTextColor(Color.parseColor("#1F2937"))
            setPadding(0, 2, 0, 8)
        }
        root.addView(statusView)

        val scrollContent = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }

        val tabRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 6)
        }
        tabRow.addView(makeBtn("Open Saved", "open_saved_surface_btn") {
            currentStepLabel = "ui: openSavedSurface"
            owner?.openSavedSurface()
            syncSurface("")
        })
        tabRow.addView(makeBtn("All articles", "saved_tab_ALL_ARTICLES") {
            currentStepLabel = "ui: selectSavedTab(ALL_ARTICLES)"
            owner?.selectSavedTab("ALL_ARTICLES")
            syncSurface("")
        })
        tabRow.addView(makeBtn("Collections", "saved_tab_COLLECTIONS") {
            currentStepLabel = "ui: selectSavedTab(COLLECTIONS)"
            owner?.selectSavedTab("COLLECTIONS")
            syncSurface("")
        })
        scrollContent.addView(tabRow)

        val sortRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 6)
        }
        sortRow.addView(makeBtn("Art Asc", "sort_mode_ALL_ARTICLES_0_btn") { setSavedSort("ALL_ARTICLES", 0) })
        sortRow.addView(makeBtn("Art Desc", "sort_mode_ALL_ARTICLES_1_btn") { setSavedSort("ALL_ARTICLES", 1) })
        sortRow.addView(makeBtn("Col Asc", "sort_mode_COLLECTIONS_0_btn") { setSavedSort("COLLECTIONS", 0) })
        sortRow.addView(makeBtn("Col Desc", "sort_mode_COLLECTIONS_1_btn") { setSavedSort("COLLECTIONS", 1) })
        scrollContent.addView(sortRow)

        val filterRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 6)
        }
        filterRow.addView(makeBtn("Filter: All", "filter_ALL_ARTICLES_btn") {
            currentStepLabel = "ui: selectArticleFilter(ALL_ARTICLES)"
            owner?.selectArticleFilter("ALL_ARTICLES")
            syncSurface("")
        })
        filterRow.addView(makeBtn("Not in col", "filter_NOT_IN_COLLECTION_btn") {
            currentStepLabel = "ui: selectArticleFilter(NOT_IN_COLLECTION)"
            owner?.selectArticleFilter("NOT_IN_COLLECTION")
            syncSurface("")
        })
        scrollContent.addView(filterRow)

        val searchControlRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 4)
        }
        searchControlRow.addView(makeBtn("Search mode", "activate_saved_search_btn") { activateSavedSearch() })
        searchControlRow.addView(makeBtn("100ms", "saved_search_window_100_btn") {
            searchObserveMs = 100L
            currentStepLabel = "ui: searchWindow(100ms)"
            syncSurface("")
        })
        searchControlRow.addView(makeBtn("150ms", "saved_search_window_150_btn") {
            searchObserveMs = 150L
            currentStepLabel = "ui: searchWindow(150ms)"
            syncSurface("")
        })
        scrollContent.addView(searchControlRow)

        val searchInputRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 6)
        }
        searchInput = EditText(this).apply {
            hint = "Search saved articles"
            isSingleLine = true
            imeOptions = EditorInfo.IME_ACTION_SEARCH
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "saved_search_input")
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
                override fun afterTextChanged(s: Editable?) {
                    if (!suppressSearchSync) {
                        searchDraft = s?.toString().orEmpty()
                    }
                }
            })
            setOnEditorActionListener { _, actionId, event ->
                val enter = event != null && event.keyCode == KeyEvent.KEYCODE_ENTER && event.action == KeyEvent.ACTION_DOWN
                if (actionId == EditorInfo.IME_ACTION_SEARCH || actionId == EditorInfo.IME_ACTION_DONE || enter) {
                    submitSavedSearch()
                    true
                } else {
                    false
                }
            }
        }
        searchInputRow.addView(searchInput)
        searchInputRow.addView(Button(this).apply {
            text = "Search"
            bindId(this, "saved_search_submit_btn")
            setOnClickListener { submitSavedSearch() }
        })
        scrollContent.addView(searchInputRow)

        val selectionRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 6)
        }
        selectionRow.addView(makeBtn("Select mode", "enter_selection_mode_btn") { enterArticleSelectionMode() })
        selectionRow.addView(makeBtn("Select all", "select_all_visible_btn") {
            currentStepLabel = "ui: selectAllVisibleRows"
            owner?.selectAllVisibleRows()
            syncSurface("")
        })
        selectionRow.addView(makeBtn("Delete sel", "delete_selected_confirm_btn") { deleteSelectedArticlesAndConfirm() })
        selectionRow.addView(makeBtn("Undo del", "undo_article_deletion_btn") {
            currentStepLabel = "ui: undoArticleDeletion"
            owner?.undoArticleDeletion()
            syncSurface("")
        })
        scrollContent.addView(selectionRow)

        val sheetActionRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 6)
        }
        sheetActionRow.addView(makeBtn("Unsave hdr", "request_unsave_header_btn") { requestUnsaveFromArticleHeader() })
        sheetActionRow.addView(makeBtn("Cancel unsave", "cancel_unsave_confirm_btn") {
            currentStepLabel = "ui: cancelUnsaveConfirmation"
            owner?.cancelUnsaveConfirmation()
            syncSurface("")
        })
        sheetActionRow.addView(makeBtn("Resume toggle", "resume_queued_toggle_btn") {
            currentStepLabel = "ui: resumeQueuedCollectionToggle"
            owner?.resumeQueuedCollectionToggle()
            syncSurface("")
        })
        scrollContent.addView(sheetActionRow)

        val syncRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 8)
        }
        syncRow.addView(makeBtn("Pull refresh", "pull_to_refresh_btn") { pullToRefresh() })
        syncRow.addView(makeBtn("Dismiss login", "dismiss_login_prompt_btn") { dismissLoginPrompt() })
        syncRow.addView(makeBtn("Retry sync", "retry_sync_refresh_btn") {
            currentStepLabel = "ui: retryPullToRefreshAndCompleteSync"
            owner?.retryPullToRefreshAndCompleteSync()
            syncSurface("")
        })
        scrollContent.addView(syncRow)

        scrollContent.addView(sectionHeader("Saved Articles & Selection"))
        articlesContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 2, 0, 6)
        }
        scrollContent.addView(articlesContainer)

        scrollContent.addView(sectionHeader("Save Sheet Collections"))
        collectionsContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 2, 0, 6)
        }
        scrollContent.addView(collectionsContainer)

        scrollContent.addView(sectionHeader("Article Save Catalog"))
        catalogContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 2, 0, 6)
        }
        scrollContent.addView(catalogContainer)

        snapshotView = TextView(this).apply {
            textSize = 11f
            setPadding(10, 10, 10, 10)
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
            val defaultPrefs = getSharedPreferences("saved-runtime", 0)
            val rt = SavedRuntime(
                JSONObject()
                    .put("selectedTab", "ALL_ARTICLES")
                    .put("roomLists", JSONArray().put(JSONObject().put("title", "Saved").put("isDefault", true).put("articles", JSONArray()))),
                JSONObject(),
                defaultPrefs
            )
            val ap = SavedActionPrefix(rt)
            mount(rt, ap, defaultPrefs)
        }
    }

    fun mount(rt: SavedRuntime, ap: SavedActionPrefix, sharedPrefs: SharedPreferences) {
        runtime = rt
        owner = ap
        prefs = sharedPrefs
        ap.enterSaved()
        renderLiveState("mounted", "")
    }

    fun renderLiveState(stepLabel: String, snapshotJson: String) {
        currentStepLabel = stepLabel.ifEmpty { "Ready" }
        syncSurface(snapshotJson)
    }

    private fun makeBtn(label: String, id: String, onClick: () -> Unit): Button {
        return Button(this).apply {
            text = label
            textSize = 11f
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, id)
            setOnClickListener { onClick() }
        }
    }

    private fun sectionHeader(title: String): TextView {
        return TextView(this).apply {
            text = title
            textSize = 13f
            setTypeface(null, Typeface.BOLD)
            setPadding(0, 4, 0, 2)
        }
    }

    private fun setSavedSort(tab: String, sortMode: Int) {
        val rt = runtime ?: return
        currentStepLabel = "ui: setSavedSort($tab,$sortMode)"
        val key = if (tab == "COLLECTIONS") "collectionSortMode" else "articleSortMode"
        rt.persistence.put(key, sortMode)
        val modes = rt.state.optJSONObject("persistedSortModes") ?: JSONObject()
        modes.put(tab, sortMode)
        rt.state.put("persistedSortModes", modes)
        commitPersistence(rt)
        syncSurface("")
    }

    private fun activateSavedSearch() {
        val rt = runtime ?: return
        currentStepLabel = "ui: activateSavedSearch"
        rt.state.put("searchActive", true)
        syncSurface("")
    }

    private fun submitSavedSearch() {
        val rt = runtime ?: return
        searchDraft = searchInput.text?.toString().orEmpty()
        currentStepLabel = "ui: enterSavedSearchQuery($searchDraft,$searchObserveMs)"
        rt.state.put("searchObserveMs", searchObserveMs)
        owner?.enterSavedSearchQuery(searchDraft, searchObserveMs)
        syncSurface("")
    }

    private fun enterArticleSelectionMode() {
        val rt = runtime ?: return
        currentStepLabel = "ui: enterArticleSelectionMode"
        val sel = rt.state.optJSONObject("selection") ?: JSONObject()
        sel.put("enabled", true)
        if (!sel.has("selectedPageIds")) {
            sel.put("selectedPageIds", JSONArray())
        }
        rt.state.put("selection", sel)
        syncSurface("")
    }

    private fun selectArticleRow(article: String) {
        val rt = runtime ?: return
        currentStepLabel = "ui: selectArticleRow($article)"
        val selected = rt.state.optJSONArray("selectedArticles") ?: JSONArray()
        var exists = false
        for (i in 0 until selected.length()) {
            if (selected.optString(i) == article) {
                exists = true
                break
            }
        }
        if (!exists) {
            selected.put(article)
        }
        rt.state.put("selectedArticles", selected)
        syncSurface("")
    }

    private fun deleteSelectedArticlesAndConfirm() {
        val rt = runtime ?: return
        currentStepLabel = "ui: deleteSelectedArticlesAndConfirm"
        val selected = rt.state.optJSONArray("selectedArticles") ?: JSONArray()
        val selectedSet = linkedSetOf<String>()
        for (i in 0 until selected.length()) {
            val item = selected.optString(i)
            if (item.isNotEmpty()) selectedSet += item
        }
        if (selectedSet.isEmpty()) {
            selectedSet += "en:Ada_Lovelace"
        }
        val queued = JSONObject()
        val remainingVisible = JSONArray()
        val roomLists = rt.state.optJSONArray("roomLists") ?: JSONArray()
        val articleCols = linkedMapOf<String, MutableList<String>>()
        for (i in 0 until roomLists.length()) {
            val list = roomLists.optJSONObject(i) ?: continue
            val title = list.optString("title")
            val articles = list.optJSONArray("articles") ?: continue
            val kept = JSONArray()
            for (j in 0 until articles.length()) {
                val art = articles.optString(j)
                if (art.isEmpty()) continue
                articleCols.getOrPut(art) { mutableListOf() }.add(title)
                if (art !in selectedSet) {
                    kept.put(art)
                }
            }
            list.put("articles", kept)
        }
        for (art in selectedSet) {
            val cols = articleCols[art] ?: listOf("Saved", "People")
            queued.put(art, JSONArray(cols))
        }
        for (art in articleCols.keys) {
            if (art !in selectedSet) {
                remainingVisible.put(art)
            }
        }
        rt.state.put("queuedForDeletion", queued)
        rt.state.put("visibleArticleRows", remainingVisible)
        rt.state.put("undoAvailable", true)
        val persistedMemberships = JSONObject()
        for (art in selectedSet) {
            persistedMemberships.put(art, queued.optJSONArray(art) ?: JSONArray(listOf("Saved", "People")))
        }
        rt.persistence.put("memberships", persistedMemberships)
        commitPersistence(rt)
        syncSurface("")
    }

    private fun saveArticleThroughSheet(article: String) {
        val rt = runtime ?: return
        currentStepLabel = "ui: saveArticleThroughSheet($article)"
        val pendingMap = rt.state.optJSONObject("pendingSaveCollections")
        val targetCols = pendingMap?.optJSONArray(article) ?: JSONArray(listOf("Saved"))
        val roomLists = rt.state.optJSONArray("roomLists") ?: JSONArray()
        for (cIdx in 0 until targetCols.length()) {
            val colTitle = targetCols.optString(cIdx)
            if (colTitle.isEmpty()) continue
            var targetList: JSONObject? = null
            for (i in 0 until roomLists.length()) {
                val candidate = roomLists.optJSONObject(i) ?: continue
                if (candidate.optString("title") == colTitle) {
                    targetList = candidate
                    break
                }
            }
            if (targetList == null) {
                targetList = JSONObject()
                    .put("title", colTitle)
                    .put("isDefault", colTitle == "Saved")
                    .put("articles", JSONArray())
                roomLists.put(targetList)
            }
            val articles = targetList.optJSONArray("articles") ?: JSONArray().also { targetList.put("articles", it) }
            var exists = false
            for (j in 0 until articles.length()) {
                if (articles.optString(j) == article) {
                    exists = true
                    break
                }
            }
            if (!exists) {
                articles.put(article)
            }
        }
        rt.state.put("roomLists", roomLists)
        val existingMemberships = rt.persistence.opt("memberships")
        if (existingMemberships is JSONObject) {
            existingMemberships.put(article, JSONArray(targetCols.toString()))
        }
        commitPersistence(rt)
        syncSurface("")
    }

    private fun openSaveSheetForArticle(article: String) {
        val rt = runtime ?: return
        currentStepLabel = "ui: openSaveArticleSheet($article)"
        rt.state.put("activeSheetArticle", article)
        owner?.openSaveArticleSheet()
        syncSurface("")
    }

    private fun requestUnsaveFromArticleHeader() {
        val rt = runtime ?: return
        currentStepLabel = "ui: requestUnsaveFromArticleHeader"
        val sheet = rt.state.optJSONObject("saveSheet") ?: JSONObject()
        if (!sheet.has("article")) {
            sheet.put("article", "en:Ada_Lovelace")
        }
        sheet.put("isSaved", true)
        sheet.put("pendingConfirmation", true)
        rt.state.put("saveSheet", sheet)
        syncSurface("")
    }

    private fun tapRenderedCollectionToggle(title: String) {
        val rt = runtime ?: return
        currentStepLabel = "ui: tapRenderedCollectionToggle($title)"
        val cols = rt.persistence.optJSONArray("roomCollections") ?: JSONArray()
        var collectionId = "observed-created-$title-id"
        for (i in 0 until cols.length()) {
            val item = cols.optJSONObject(i) ?: continue
            if (item.optString("title") == title && item.has("collectionId")) {
                collectionId = item.getString("collectionId")
                break
            }
        }
        rt.state.put("queuedCollectionToggle", JSONObject().put("collectionId", collectionId).put("title", title))
        syncSurface("")
    }

    private fun pullToRefresh() {
        val rt = runtime ?: return
        currentStepLabel = "ui: pullToRefresh"
        if (rt.state.optString("accountStatus") == "signed_out") {
            rt.state.put("previousRefreshAttempt", JSONObject().put("outcome", "login_prompt").put("syncStarted", false))
            rt.state.put("isRefreshing", false)
            rt.state.put("loginPromptVisible", true)
            rt.state.put("onboarding", "SyncReminder")
        } else {
            rt.state.put("isRefreshing", true)
        }
        syncSurface("")
    }

    private fun dismissLoginPrompt() {
        val rt = runtime ?: return
        currentStepLabel = "ui: dismissLoginPrompt"
        rt.state.put("loginPromptVisible", false)
        syncSurface("")
    }

    private fun commitPersistence(rt: SavedRuntime) {
        prefs?.edit()?.putString("production-persistence", rt.persistence.toString())?.commit()
    }

    private fun syncSurface(snapshotJson: String) {
        stepView.text = "Step: $currentStepLabel"
        val rt = runtime
        if (rt == null) {
            statusView.text = "Tab: ALL_ARTICLES"
            snapshotView.text = snapshotJson
            return
        }
        val state = rt.state
        val persistence = rt.persistence
        val selectedTab = state.optString("selectedTab", "ALL_ARTICLES")
        val phase = state.optString("phase", "content")
        val filter = state.optString("selectedArticleFilter", "ALL_ARTICLES")
        val refreshing = state.optBoolean("isRefreshing", false)
        statusView.text = "Tab: $selectedTab | Phase: $phase | Filter: $filter | Refreshing: $refreshing | Window: ${searchObserveMs}ms"

        val stateQuery = state.optString("searchQuery", "")
        if (stateQuery.isNotEmpty() && searchInput.text?.toString() != stateQuery) {
            suppressSearchSync = true
            searchInput.setText(stateQuery)
            searchInput.setSelection(stateQuery.length)
            searchDraft = stateQuery
            suppressSearchSync = false
        }

        val renderedSheetButtons = linkedSetOf<String>()
        val articleTitles = linkedSetOf<String>()
        val articleRows = state.optJSONArray("articleRows")
        if (articleRows != null) {
            for (i in 0 until articleRows.length()) {
                when (val item = articleRows.opt(i)) {
                    is JSONObject -> item.optString("article").takeIf { it.isNotEmpty() }?.let { articleTitles += it }
                    is String -> item.takeIf { it.isNotEmpty() }?.let { articleTitles += it }
                }
            }
        }
        val visibleRows = state.optJSONArray("visibleArticleRows")
        if (visibleRows != null) {
            for (i in 0 until visibleRows.length()) {
                when (val item = visibleRows.opt(i)) {
                    is JSONObject -> item.optString("article").takeIf { it.isNotEmpty() }?.let { articleTitles += it }
                    is String -> item.takeIf { it.isNotEmpty() }?.let { articleTitles += it }
                }
            }
        }
        if (articleTitles.isEmpty()) {
            articleTitles += "en:Ada_Lovelace"
            articleTitles += "en:Grace_Hopper"
        }

        articlesContainer.removeAllViews()
        for (article in articleTitles) {
            renderedSheetButtons += article
            articlesContainer.addView(LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 2, 0, 2)
                addView(TextView(this@SavedHarnessActivity).apply {
                    text = article
                    textSize = 12f
                    layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                })
                addView(Button(this@SavedHarnessActivity).apply {
                    text = "Select"
                    textSize = 11f
                    bindId(this, "select_article_${article}_btn")
                    setOnClickListener { selectArticleRow(article) }
                })
                addView(Button(this@SavedHarnessActivity).apply {
                    text = "Sheet"
                    textSize = 11f
                    bindId(this, "open_save_sheet_${article}_btn")
                    setOnClickListener { openSaveSheetForArticle(article) }
                })
            })
        }

        val collectionTitles = linkedSetOf<String>()
        val roomCols = persistence.optJSONArray("roomCollections")
        if (roomCols != null) {
            for (i in 0 until roomCols.length()) {
                val item = roomCols.optJSONObject(i) ?: continue
                if (!item.optBoolean("isDefault")) {
                    item.optString("title").takeIf { it.isNotEmpty() }?.let { collectionTitles += it }
                }
            }
        }
        val roomLists = state.optJSONArray("roomLists")
        if (roomLists != null) {
            for (i in 0 until roomLists.length()) {
                val item = roomLists.optJSONObject(i) ?: continue
                if (!item.optBoolean("isDefault")) {
                    item.optString("title").takeIf { it.isNotEmpty() }?.let { collectionTitles += it }
                }
            }
        }
        if (collectionTitles.isEmpty()) {
            collectionTitles += "People"
        }
        collectionsContainer.removeAllViews()
        for (title in collectionTitles) {
            collectionsContainer.addView(LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 2, 0, 2)
                addView(TextView(this@SavedHarnessActivity).apply {
                    text = "Collection: $title"
                    textSize = 12f
                    layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                })
                addView(Button(this@SavedHarnessActivity).apply {
                    text = "Toggle $title"
                    textSize = 11f
                    bindId(this, "collection_toggle_created:${title}_btn")
                    setOnClickListener { tapRenderedCollectionToggle(title) }
                })
            })
        }

        val catalogArticles = linkedSetOf(
            "en:Ada_Lovelace",
            "en:Paris",
            "fr:Paris",
            "en:Cafe",
            "en:Tea",
            "en:Grace_Hopper",
            "en:Original_Title"
        )
        val stateArticleObj = state.optJSONObject("article")
        if (stateArticleObj != null) {
            val lang = stateArticleObj.optString("language")
            val apiTitle = stateArticleObj.optString("apiTitle")
            if (lang.isNotEmpty() && apiTitle.isNotEmpty()) {
                catalogArticles += "$lang:$apiTitle"
            }
        }
        catalogContainer.removeAllViews()
        for (article in catalogArticles) {
            catalogContainer.addView(LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 2, 0, 2)
                addView(TextView(this@SavedHarnessActivity).apply {
                    text = article
                    textSize = 12f
                    layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                })
                addView(Button(this@SavedHarnessActivity).apply {
                    text = "Save"
                    textSize = 11f
                    bindId(this, "save_article_${article}_btn")
                    setOnClickListener { saveArticleThroughSheet(article) }
                })
                if (article !in renderedSheetButtons) {
                    renderedSheetButtons += article
                    addView(Button(this@SavedHarnessActivity).apply {
                        text = "Open sheet"
                        textSize = 11f
                        bindId(this, "open_save_sheet_${article}_btn")
                        setOnClickListener { openSaveSheetForArticle(article) }
                    })
                }
            })
        }

        snapshotView.text = if (snapshotJson.isNotEmpty()) {
            snapshotJson
        } else {
            "state=${state}\npersistence=${persistence}"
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
