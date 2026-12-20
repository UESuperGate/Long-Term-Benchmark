package org.wordpress.android.ui.pagesrs

import android.os.Bundle
import android.view.View
import android.widget.*
import android.text.Editable
import android.text.TextWatcher
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.launch
import androidx.activity.ComponentActivity
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStoreOwner
import java.util.concurrent.atomic.AtomicInteger

/** Application-owned runtime entry used by the semantic instrumentation. */
class PagesRuntimeOwnerActivity : ComponentActivity() {
    private lateinit var surfaceView: View
    private lateinit var rowsView: LinearLayout
    private lateinit var menuView: LinearLayout
    private lateinit var searchInput: EditText
    private lateinit var confirmButton: Button
    private lateinit var retryButton: Button
    internal var snackbarRevision = 0
    private var lastSnackbar: org.wordpress.android.ui.postsrs.SnackbarMessage? = null

    internal val viewModel: PagesRsListViewModel by lazy {
        ViewModelProvider(this, requireNotNull(PagesRuntimeOwnerDependencies.factory))[PagesRsListViewModel::class.java]
    }

    internal var selectedTab: PageRsListTab = PageRsListTab.PUBLISHED
        private set
    internal var renderedRows: List<PageRsListItem> = emptyList()
        private set
    internal var renderedMenuActions: List<PageRsMenuAction> = emptyList()
        private set
    internal val callLog = mutableListOf<String>()
    internal val tabs: List<PageRsListTab> get() = PageRsListTab.entries

    override fun onCreate(savedInstanceState: Bundle?) {
        requestWindowFeature(android.view.Window.FEATURE_NO_TITLE)
        super.onCreate(savedInstanceState)
        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; contentDescription = SURFACE }
        root.setOnApplyWindowInsetsListener { view, insets ->
            val bars = insets.getInsets(android.view.WindowInsets.Type.systemBars())
            view.setPadding(16, bars.top + 16, 16, bars.bottom + 16); insets
        }
        surfaceView = root
        fun button(parent: LinearLayout, label: String, id: String, action: () -> Unit): Button = Button(this).also {
            it.text = label; it.tag = id; it.contentDescription = id; it.setOnClickListener { action() }; parent.addView(it)
        }
        root.addView(TextView(this).apply { text = "Pages"; textSize = 24f })
        val toolbar = LinearLayout(this); root.addView(toolbar)
        button(toolbar, "Refresh", "refresh-pages") { refresh() }
        button(toolbar, "Search", "open-search") { openSearch(); searchInput.visibility = View.VISIBLE }
        button(toolbar, "Close", "close-search") { closeSearch(); searchInput.visibility = View.GONE }
        button(root, "Me", "author-me") { selectAuthor(org.wordpress.android.ui.posts.AuthorFilterSelection.ME) }
        val tabBar = LinearLayout(this); root.addView(HorizontalScrollView(this).apply { addView(tabBar) })
        tabs.forEach { tab -> button(tabBar, tab.name.lowercase(), "tab-${tab.name.lowercase()}") { open(tab) } }
        searchInput = EditText(this).apply { hint = "Search pages"; tag = "search-query"; contentDescription = "search-query"; isSingleLine = true; visibility = View.GONE }
        searchInput.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) { changeSearchQuery(s.toString()) }
            override fun afterTextChanged(s: Editable?) = Unit
        })
        root.addView(searchInput)
        retryButton = button(root, "Retry", "retry-action") { lastSnackbar?.let { performSnackbarAction(it) } }.apply { visibility = View.GONE }
        menuView = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }; root.addView(menuView)
        confirmButton = button(root, "Confirm", "confirm-trash") { confirmPendingAction() }.apply { visibility = View.GONE }
        rowsView = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        root.addView(ScrollView(this).apply { addView(rowsView) }, LinearLayout.LayoutParams(-1, 0, 1f))
        setContentView(root)
        lifecycleScope.launch { viewModel.tabStates.collect { renderLiveRows() } }
        lifecycleScope.launch { viewModel.pendingConfirmation.collect { confirmButton.visibility = if (it == null) View.GONE else View.VISIBLE } }
        // The page owns snackbar delivery; observers can inspect the latest message without consuming its action.
        lifecycleScope.launch { viewModel.snackbarMessages.collect { lastSnackbar = it; snackbarRevision++; retryButton.visibility = if (it.onAction == null) View.GONE else View.VISIBLE } }
        viewModel
        generation = generations.incrementAndGet()
        current = this
    }

    override fun onDestroy() {
        if (current === this) current = null
        super.onDestroy()
    }

    internal fun latestSnackbar(): org.wordpress.android.ui.postsrs.SnackbarMessage? = lastSnackbar
    private fun renderLiveRows() {
        val rows = viewModel.tabStates.value[selectedTab]?.pages.orEmpty()
        rowsView.removeAllViews()
        rows.forEach { item ->
            val line = LinearLayout(this)
            line.addView(Button(this).apply {
                text = item.page.title; tag = "page-${item.remotePageId}"; contentDescription = tag.toString()
                setOnClickListener { openPage(item.remotePageId) }
            }, LinearLayout.LayoutParams(0, -2, 1f))
            line.addView(Button(this).apply {
                text = "Menu"; tag = "menu-${item.remotePageId}"; contentDescription = tag.toString()
                setOnClickListener { showActions(item.remotePageId, item.page.actions) }
            })
            rowsView.addView(line)
        }
    }
    private fun showActions(pageId: Long, actions: List<PageRsMenuAction>) {
        menuView.removeAllViews(); renderedMenuActions = actions
        actions.chunked(3).forEach { group ->
            val line = LinearLayout(this)
            group.forEach { action -> line.addView(Button(this).apply {
                text = action.name.lowercase(); tag = "action-${action.name.lowercase()}"; contentDescription = tag.toString()
                setOnClickListener { chooseMenuAction(pageId, action) }
            }, LinearLayout.LayoutParams(0, -2, 1f)) }
            menuView.addView(line)
        }
    }

    internal fun open(tab: PageRsListTab = PageRsListTab.PUBLISHED) {
        callLog += "PagesRuntimeOwnerActivity.open"
        selectedTab = tab
        viewModel.initTab(tab)
        renderLiveRows()
    }

    internal fun refresh() {
        callLog += "PagesRuntimeOwnerActivity.refresh"
        viewModel.refreshTab(selectedTab, isUserRefresh = true)
    }
    internal fun openSearch() {
        callLog += "PagesRuntimeOwnerActivity.openSearch"
        viewModel.onSearchOpen()
    }
    internal fun changeSearchQuery(query: String) {
        callLog += "PagesRuntimeOwnerActivity.changeSearchQuery"
        viewModel.onSearchQueryChanged(query, selectedTab)
    }
    internal fun closeSearch() {
        callLog += "PagesRuntimeOwnerActivity.closeSearch"
        viewModel.onSearchClose(selectedTab)
    }
    internal fun selectAuthor(selection: org.wordpress.android.ui.posts.AuthorFilterSelection) {
        callLog += "PagesRuntimeOwnerActivity.selectAuthor"
        viewModel.onAuthorFilterChanged(selection, selectedTab)
    }
    internal fun openPage(pageId: Long) {
        callLog += "PagesRuntimeOwnerActivity.openPage"
        viewModel.openPage(pageId, selectedTab)
    }
    internal fun chooseMenuAction(pageId: Long, action: PageRsMenuAction) {
        callLog += "PagesRuntimeOwnerActivity.chooseMenuAction"
        viewModel.onPageMenuAction(pageId, action)
    }
    internal fun confirmPendingAction() {
        callLog += "PagesRuntimeOwnerActivity.confirmPendingAction"
        viewModel.onConfirmPendingAction()
    }
    internal fun performSnackbarAction(message: org.wordpress.android.ui.postsrs.SnackbarMessage) {
        callLog += "PagesRuntimeOwnerActivity.performSnackbarAction"
        message.onAction?.invoke()
    }

    internal fun renderHierarchy(pages: List<PageRsUiModel>) {
        callLog += "PagesRuntimeOwnerActivity.renderHierarchy"
        renderedRows = buildRows(pages, applyHierarchy = true, pageOnFront = 0, pageForPosts = 0)
        rowsView.removeAllViews()
        renderedRows.forEach { row -> rowsView.addView(TextView(this).apply { text = row.page.title; setPadding((row as? PageRsListItem.Real)?.indentLevel?.times(16) ?: 0, 8, 0, 8) }) }
    }

    internal fun renderMenu(
        status: uniffi.wp_api.PostStatus?,
        isHomepage: Boolean,
        isPostsPage: Boolean,
        hasPassword: Boolean,
        isBlazeEligibleSite: Boolean,
        canManageHomepage: Boolean,
    ) {
        callLog += "PagesRuntimeOwnerActivity.renderMenu"
        menuView.removeAllViews()
        menuView.addView(Button(this).apply {
            text = "Page menu"; tag = "page-menu"; contentDescription = "page-menu"
            setOnClickListener {
                val actions = computePageMenuActions(status, isHomepage, isPostsPage, hasPassword, isBlazeEligibleSite, canManageHomepage)
                showActions(0, actions)
            }
        })
    }

    internal val surface: String get() = surfaceView.contentDescription.toString()
    internal val owner: ViewModelStoreOwner get() = this

    companion object {
        const val SURFACE = "modern_pages"
        private val generations = AtomicInteger()
        @Volatile internal var current: PagesRuntimeOwnerActivity? = null
        @Volatile internal var generation: Int = 0
    }
}

internal object PagesRuntimeOwnerDependencies {
    @Volatile var factory: ViewModelProvider.Factory? = null
}
