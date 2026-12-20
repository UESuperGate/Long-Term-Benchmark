package org.thoughtcrime.securesms.stickers

import android.view.MotionEvent
import android.view.View
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import evaluator.harness.NativeUi
import kotlinx.coroutines.*

class StickerManagementPage private constructor() {
  val viewModel = StickerManagementViewModel()
  private val activity = requireNotNull(NativeUi.activity)
  private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
  private lateinit var root: LinearLayout
  private lateinit var panel: LinearLayout
  private lateinit var installed: PackRows
  private lateinit var available: LinearLayout
  private lateinit var prompt: LinearLayout
  private lateinit var status: TextView
  @Volatile var lastCallback = ""
  companion object {
    lateinit var current: StickerManagementPage
    fun create(): StickerManagementViewModel {
      if (::current.isInitialized) current.scope.cancel()
      current = StickerManagementPage()
      current.mount()
      return current.viewModel
    }
  }
  private fun dp(n: Int) = (n * activity.resources.displayMetrics.density).toInt()
  private fun button(parent: LinearLayout, id: String, label: String, action: () -> Unit) {
    parent.addView(Button(activity).apply {
      contentDescription = id; text = label
      setOnClickListener { action(); lastCallback = id }
    }, LinearLayout.LayoutParams(-1, dp(48)))
  }
  private inner class PackRows : LinearLayout(activity) {
    private var origin = -1
    private var startY = 0f
    private var dragging = false
    init { orientation = VERTICAL; contentDescription = "installed-list" }
    override fun dispatchTouchEvent(event: MotionEvent): Boolean {
      val index = (event.y / dp(48)).toInt().coerceIn(0, (childCount - 1).coerceAtLeast(0))
      when (event.actionMasked) {
        MotionEvent.ACTION_DOWN -> { origin = index; startY = event.y; dragging = false }
        MotionEvent.ACTION_MOVE -> if (origin >= 0 && kotlin.math.abs(event.y - startY) > dp(12)) {
          dragging = true
          if (index != origin && index < viewModel.uiState.value.installedPacks.size) {
            viewModel.updatePosition(origin, index); origin = index
          }
          lastCallback = "drag"
          return true
        }
        MotionEvent.ACTION_UP -> if (dragging) {
          viewModel.saveInstalledPacksSortOrder(); lastCallback = "drop"; dragging = false; origin = -1
          return true
        }
        MotionEvent.ACTION_CANCEL -> { dragging = false; origin = -1 }
      }
      return super.dispatchTouchEvent(event)
    }
  }
  private fun mount() {
    val ready = java.util.concurrent.CountDownLatch(1)
    activity.runOnUiThread {
      root = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL; setPadding(dp(8), dp(36), dp(8), dp(8)) }
      panel = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL; visibility = View.GONE }
      button(root, "open-stickers", "Manage stickers") { panel.visibility = View.VISIBLE }
      status = TextView(activity).apply { text = "Sticker packs" }; panel.addView(status)
      button(panel, "exit-selection", "Done selecting") { viewModel.setMultiSelectEnabled(false) }
      button(panel, "select-all", "Select all") { viewModel.toggleSelectAll() }
      installed = PackRows(); panel.addView(installed)
      available = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL }; panel.addView(available)
      button(panel, "request-delete", "Delete selected") { viewModel.onUninstallStickerPacksRequested(viewModel.uiState.value.selectedPackIds) }
      prompt = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL }; panel.addView(prompt)
      button(prompt, "cancel-delete", "Cancel") { viewModel.onUninstallStickerPacksCanceled() }
      button(prompt, "confirm-delete", "Confirm delete") { viewModel.onUninstallStickerPacksConfirmed(viewModel.uiState.value.selectedPackIds) }
      root.addView(panel); activity.setContentView(root); ready.countDown()
    }
    check(ready.await(5, java.util.concurrent.TimeUnit.SECONDS))
    scope.launch { viewModel.uiState.collect { state -> activity.runOnUiThread { render(state) } } }
  }
  private fun render(state: StickerManagementUiState) {
    status.text = "Selected ${state.selectedPackIds.map { it.value }}; ${state.actionConfirmation ?: ""}"
    // Keep row views mounted while a finger moves through the list.
    while (installed.childCount > state.installedPacks.size) installed.removeViewAt(installed.childCount - 1)
    while (installed.childCount < state.installedPacks.size) installed.addView(Button(activity), LinearLayout.LayoutParams(-1, dp(48)))
    state.installedPacks.forEachIndexed { index, pack ->
      (installed.getChildAt(index) as Button).apply {
        contentDescription = "pack-${pack.id.value}"; text = pack.id.value + if (pack.id in state.selectedPackIds) " selected" else ""
        setOnClickListener { viewModel.toggleSelection(pack); lastCallback = "pack-${pack.id.value}" }
      }
    }
    available.removeAllViews()
    (state.availableBlessedPacks + state.availableNotBlessedPacks).forEach { pack ->
      button(available, "install-${pack.id.value}", "Install ${pack.id.value}: ${pack.downloadStatus}") { viewModel.installStickerPack(pack) }
    }
    prompt.visibility = if (state.userPrompt != null) View.VISIBLE else View.GONE
  }
}
