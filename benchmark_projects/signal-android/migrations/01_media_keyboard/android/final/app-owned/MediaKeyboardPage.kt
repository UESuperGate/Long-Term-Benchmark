package org.signal.benchmark.media

import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView
import android.view.View
import android.text.Editable
import android.text.TextWatcher
import evaluator.harness.NativeUi
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.StateFlow
import org.signal.mediakeyboard.*
import org.signal.mediakeyboard.data.*
import org.signal.mediakeyboard.screens.gif.*
import org.thoughtcrime.securesms.conversation.v2.ChatStickerConfirmationController

/** Application-owned binding of native widgets to the unchanged upstream controllers. */
class MediaKeyboardPage private constructor() {
  private val activity = requireNotNull(NativeUi.activity)
  private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
  private lateinit var panel: LinearLayout
  private lateinit var status: TextView
  private var keyboard: MediaKeyboardViewModel? = null
  private var gifs: GifPageViewModel? = null
  private var confirmation: ChatStickerConfirmationController? = null
  @Volatile var lastCallback: String = ""

  companion object {
    lateinit var current: MediaKeyboardPage
    private fun page(): MediaKeyboardPage {
      if (::current.isInitialized) current.scope.cancel()
      return MediaKeyboardPage().also { current = it }
    }
    fun keyboard(repository: MediaKeyboardRepository, search: StateFlow<Boolean>, initial: MediaKeyboardTab? = null): MediaKeyboardViewModel {
      val page = page()
      val selected = MediaKeyboardViewModel(repository, search, initial)
      page.keyboard = selected
      page.mount()
      page.scope.launch { selected.state.collect { page.renderKeyboard(it) } }
      return selected
    }
    fun gifs(repository: GifKeyboardRepository): GifPageViewModel {
      val page = page(); val vm = GifPageViewModel(repository); page.gifs = vm
      page.mount()
      page.scope.launch { vm.state.collect { value -> page.activity.runOnUiThread { page.status.text = "GIFs: ${value.gifs.map { it.id }}; failed ${value.loadFailed}" } } }
      return vm
    }
    fun confirmation(stickers: List<KeyboardSticker>, send: (KeyboardSticker) -> Unit, visibility: (Boolean) -> Unit): ChatStickerConfirmationController {
      val page = page()
      val controller = ChatStickerConfirmationController(send, visibility)
      page.confirmation = controller
      page.mount(stickers)
      return controller
    }
  }
  private fun button(parent: LinearLayout, id: String, label: String, action: () -> Unit) {
    parent.addView(Button(activity).apply {
      contentDescription = id; text = label
      setOnClickListener { action(); lastCallback = id; renderConfirmation() }
    })
  }
  private fun mount(stickers: List<KeyboardSticker> = emptyList()) {
    val ready = java.util.concurrent.CountDownLatch(1)
    activity.runOnUiThread {
      val root = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL; setPadding(16, 64, 16, 24) }
      panel = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL; visibility = View.GONE }
      status = TextView(activity).apply { text = "Media keyboard" }
      button(root, "open-media", "Open media keyboard") { panel.visibility = View.VISIBLE }
      panel.addView(status)
      keyboard?.let { vm ->
        val tabs = LinearLayout(activity)
        MediaKeyboardTab.entries.forEach { tab -> button(tabs, "media-tab-${tab.name}", tab.name) { vm.onEvent(MediaKeyboardScreenEvents.TabSelected(tab)) } }
        panel.addView(tabs)
        panel.addView(EditText(activity).apply {
          contentDescription = "media-search"; hint = "Search media"; isSingleLine = true
          addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) { vm.onEvent(MediaKeyboardScreenEvents.SearchQueryChanged(s.toString())); lastCallback = "media-search" }
            override fun afterTextChanged(s: Editable?) {}
          })
        })
      }
      gifs?.let { vm ->
        button(panel, "gif-retry", "Retry GIFs") { vm.onEvent(GifPageScreenEvents.RetryClicked) }
        button(panel, "gif-more", "More GIFs") { vm.onEvent(GifPageScreenEvents.LoadMoreRequested) }
      }
      confirmation?.let { controller ->
        stickers.forEach { sticker -> button(panel, "sticker-${sticker.stickerId}", "Sticker ${sticker.stickerId}") { controller.show(sticker, null) } }
        button(panel, "sticker-cancel", "Cancel") { controller.dismiss() }
        button(panel, "sticker-send", "Send") { controller.send() }
      }
      root.addView(panel); activity.setContentView(root); ready.countDown()
    }
    check(ready.await(5, java.util.concurrent.TimeUnit.SECONDS))
  }
  private fun renderKeyboard(state: MediaKeyboardState) = activity.runOnUiThread {
    status.text = "Selected: ${state.selectedTab}; search: ${state.searchQuery}"
    MediaKeyboardTab.entries.forEach { tab ->
      fun find(view: View): View? {
        if (view.contentDescription == "media-tab-${tab.name}") return view
        if (view is android.view.ViewGroup) for (i in 0 until view.childCount) find(view.getChildAt(i))?.let { return it }
        return null
      }
      find(panel)?.visibility = if (tab in state.availableTabs) View.VISIBLE else View.GONE
    }
  }
  private fun renderConfirmation() { confirmation?.let { status.text = "Pending: ${it.confirmation?.sticker?.stickerId ?: "none"}" } }
}
