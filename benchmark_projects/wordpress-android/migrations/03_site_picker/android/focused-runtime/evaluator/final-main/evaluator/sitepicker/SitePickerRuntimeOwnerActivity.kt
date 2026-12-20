package evaluator.sitepicker

import android.os.Bundle
import android.view.View
import android.widget.*
import android.text.Editable
import android.text.TextWatcher
import androidx.activity.ComponentActivity
import androidx.lifecycle.ViewModelProvider
import org.wordpress.android.ui.main.*
import org.wordpress.android.databinding.ItemChooseSiteBinding
import org.wordpress.android.ui.prefs.AppPrefsWrapper

/** Mounted product surface. Every gesture is handled here and delegates to the upstream model/holder. */
class SitePickerRuntimeOwnerActivity : ComponentActivity() {
    internal val viewModel: SiteViewModel by lazy {
        ViewModelProvider(this, requireNotNull(SitePickerRuntimeDependencies.factory))[SiteViewModel::class.java]
    }
    internal val calls = mutableListOf<String>()
    internal val rowBindings = linkedMapOf<Int, Pair<ChooseSiteViewHolder, ItemChooseSiteBinding>>()
    internal var pickerMode: SitePickerMode = SitePickerMode.DEFAULT
    internal var actionMode: ActionMode = ActionMode.None
    internal var query: String = ""
    internal var pickerOpen = true
    internal var selectedResult: Int? = null
    internal var refreshFailed = false
    internal var revision = 0
    internal var pendingLoad: kotlinx.coroutines.Job? = null
    internal var fetchSites: () -> Boolean = { true }
    private val prefs = AppPrefsWrapper()
    private lateinit var rows: LinearLayout
    private lateinit var queryField: EditText
    private lateinit var body: LinearLayout
    private var currentRows: List<SiteRecord> = emptyList()

    override fun onCreate(savedInstanceState: Bundle?) {
        requestWindowFeature(android.view.Window.FEATURE_NO_TITLE)
        super.onCreate(savedInstanceState)
        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(20, 36, 20, 24) }
        root.setOnApplyWindowInsetsListener { view, insets ->
            val bars = insets.getInsets(android.view.WindowInsets.Type.systemBars())
            view.setPadding(20 + bars.left, 20 + bars.top, 20 + bars.right, 20 + bars.bottom); insets
        }
        root.addView(TextView(this).apply { text = "Choose a site"; textSize = 24f })
        fun button(parent: LinearLayout, label: String, id: String, action: () -> Unit) = Button(this).also {
            it.text = label; it.tag = id; it.contentDescription = id; it.setOnClickListener { action() }; parent.addView(it)
        }
        button(root, "Open sites", "open-picker") { pickerOpen = true; body.visibility = View.VISIBLE; reload(); calls += "openSitePicker" }
        body = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }; root.addView(body, LinearLayout.LayoutParams(-1, 0, 1f))
        val toolbar = LinearLayout(this); body.addView(toolbar)
        button(toolbar, "Edit pins", "edit-pins") { if (pickerMode != SitePickerMode.SIMPLE) { actionMode = ActionMode.Pin; render(); calls += "enterPinMode" } }
        button(toolbar, "Refresh", "refresh-sites") { refreshFailed = !fetchSites(); if (!refreshFailed) reload(); calls += "manualRefresh"; revision++ }
        button(toolbar, "Close", "close-picker") { pickerOpen = false; body.visibility = View.GONE; calls += "closePicker"; revision++ }
        val search = LinearLayout(this); body.addView(search)
        queryField = EditText(this).apply { hint = "Search sites"; tag = "search-sites"; contentDescription = "search-sites"; isSingleLine = true }
        search.addView(queryField, LinearLayout.LayoutParams(0, -2, 1f))
        button(search, "Clear", "clear-search") { queryField.setText(""); calls += "clearSearch" }
        queryField.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) { query = s.toString(); reload(); calls += "enterSearchQuery" }
            override fun afterTextChanged(s: Editable?) = Unit
        })
        rows = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        body.addView(ScrollView(this).apply { addView(rows) }, LinearLayout.LayoutParams(-1, 0, 1f))
        setContentView(root)
        viewModel.sites.observe(this) { currentRows = it; render(); revision++ }
        current = this
        if (savedInstanceState != null) {
            pickerMode = SitePickerMode.valueOf(savedInstanceState.getString("mode", "DEFAULT"))
            actionMode = ActionMode.from(savedInstanceState.getString("action", "none"))
            queryField.setText(savedInstanceState.getString("query", ""))
            reload()
        }
    }
    internal fun reload() { pendingLoad = viewModel.loadSites(pickerMode, query) }
    internal fun render() {
        rows.removeAllViews(); rowBindings.clear()
        var previous: SiteRecord? = null
        currentRows.forEach { record ->
            val binding = ItemChooseSiteBinding.create(this)
            val holder = ChooseSiteViewHolder(binding)
            holder.bind(actionMode, previous, record, prefs.getSelectedSite())
            binding.layoutContainer.tag = "site-${record.localId}"
            binding.layoutContainer.contentDescription = "site-${record.localId}"
            binding.pin.tag = "pin-${record.localId}"
            binding.pin.contentDescription = "pin-${record.localId}"
            holder.onPinUpdated = { calls += "togglePin"; reload() }
            holder.onClicked = { site ->
                prefs.addRecentSiteLocalId(site.localId); selectedResult = site.localId
                pickerOpen = false; body.visibility = View.GONE; calls += "selectSite"; revision++
            }
            holder.onLongClicked = { calls += "longPressSite"; revision++ }
            rows.addView(binding.root, LinearLayout.LayoutParams(-1, -2))
            rowBindings[record.localId] = holder to binding
            previous = record
        }
    }
    override fun onSaveInstanceState(outState: Bundle) {
        outState.putString("mode", pickerMode.name); outState.putString("action", actionMode.value)
        outState.putString("query", query); super.onSaveInstanceState(outState)
    }
    override fun onDestroy() { if (current === this) current = null; super.onDestroy() }
    companion object { @Volatile internal var current: SitePickerRuntimeOwnerActivity? = null }
}
internal object SitePickerRuntimeDependencies { @Volatile var factory: ViewModelProvider.Factory? = null }
