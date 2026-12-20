package org.signal.benchmark.editor

import android.app.AlertDialog
import android.view.View
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import androidx.lifecycle.SavedStateHandle
import evaluator.harness.NativeUi
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.flowOf
import org.json.JSONObject
import org.signal.mediasend.*
import org.signal.mediasend.preupload.PreUploadController
import org.signal.mediasend.screens.edit.video.VideoTrimData
import org.signal.core.models.media.Media
import org.signal.core.models.media.TransformProperties
import org.signal.core.ui.compose.DialogResult
import org.thoughtcrime.securesms.mediasend.VideoTrimTransform

class MediaEditorPage private constructor(
  private val handle: SavedStateHandle?, private val repository: MediaSendRepository?, private val uploads: PreUploadController?
) {
  private val activity = requireNotNull(NativeUi.activity)
  val viewModel = if (handle != null && repository != null && uploads != null) MediaSendFlowViewModel(handle, repository, uploads, flowOf(false)) else null
  private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
  private lateinit var summary: TextView
  private lateinit var mute: Button
  @Volatile var feedbackCount = 0
  @Volatile var screen = "media_editor"
  @Volatile var lastCallback = ""
  var preparedMedia: Media? = null
  var prepareInput: Pair<Media, VideoTrimData>? = null
  companion object {
    lateinit var current: MediaEditorPage
    var generation = 0
    fun create(handle: SavedStateHandle, repository: MediaSendRepository, uploads: PreUploadController): MediaSendFlowViewModel {
      if (::current.isInitialized) current.scope.cancel()
      current = MediaEditorPage(handle, repository, uploads); current.mount(); generation++
      return requireNotNull(current.viewModel)
    }
    fun processing() {
      if (::current.isInitialized) current.scope.cancel()
      current = MediaEditorPage(null,null,null); current.mount(); generation++
    }
    fun recreate() {
      val old = current
      val restored = SavedStateHandle(requireNotNull(old.handle).snapshot())
      NativeUi.recreationCallback = Runnable { create(restored, requireNotNull(old.repository), requireNotNull(old.uploads)) }
      old.activity.runOnUiThread { old.activity.recreate() }
    }
  }
  private fun button(parent: LinearLayout, id: String, title: String, action: () -> Unit): Button = Button(activity).also { button ->
    button.contentDescription = id; button.text = title
    button.setOnClickListener { action(); lastCallback = id }
    parent.addView(button)
  }
  private fun mount() {
    val ready = java.util.concurrent.CountDownLatch(1)
    val create = Runnable {
      val root = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL; setPadding(24,100,24,24) }
      val panel = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL; visibility = View.GONE }
      button(root,"open-editor","Open media editor") { panel.visibility = View.VISIBLE }
      summary = TextView(activity).apply { text = "Media editor" }; panel.addView(summary)
      mute = button(panel,"toggle-audio","Mute / unmute") { viewModel?.onEvent(MediaSendFlowEvent.ToggleVideoMuted) }
      viewModel?.state?.value?.selectedMedia?.forEach { item ->
        button(panel,"focus-${item.uri}","Show ${item.uri}") { viewModel.onEvent(MediaSendFlowEvent.SetFocusedMedia(item)) }
        button(panel,"move-${item.uri}","Move ${item.uri} to end") {
          val selected = viewModel.state.value.selectedMedia
          val from = selected.indexOfFirst { it.uri == item.uri }
          if (from >= 0) viewModel.onEvent(MediaSendFlowEvent.ReorderSelectedMedia(from,selected.lastIndex))
        }
      }
      button(panel,"close-editor","Close") { viewModel?.onCloseRequested() }
      button(panel,"prepare-video","Prepare video") {
        prepareInput?.let { preparedMedia = VideoTrimTransform(it.second).transform(activity,it.first); summary.text = "Video prepared" }
      }
      root.addView(panel); activity.setContentView(root)
      viewModel?.discardMediaDialog?.onShow = {
        activity.runOnUiThread {
          val dialog = AlertDialog.Builder(activity).setTitle("Discard media?").setNegativeButton("Cancel",null).setPositiveButton("Discard",null).create()
          dialog.setOnShowListener {
            dialog.getButton(AlertDialog.BUTTON_NEGATIVE).apply { contentDescription="cancel-discard"; setOnClickListener { viewModel.discardMediaDialog.respond(DialogResult.NEGATIVE); lastCallback="cancel-discard"; dialog.dismiss() } }
            dialog.getButton(AlertDialog.BUTTON_POSITIVE).apply { contentDescription="confirm-discard"; setOnClickListener { viewModel.discardMediaDialog.respond(DialogResult.POSITIVE); lastCallback="confirm-discard"; dialog.dismiss() } }
          }
          dialog.setOnCancelListener { viewModel.discardMediaDialog.respond(DialogResult.DISMISSED) }
          dialog.show()
        }
      }
      ready.countDown()
    }
    if (android.os.Looper.myLooper() == android.os.Looper.getMainLooper()) create.run() else activity.runOnUiThread(create)
    check(ready.await(5,java.util.concurrent.TimeUnit.SECONDS))
    viewModel?.let { vm ->
      scope.launch { vm.state.collect { state -> activity.runOnUiThread { render(state) } } }
      scope.launch { vm.toastEvents.collect { feedbackCount++; activity.runOnUiThread { summary.text = "Video audio muted" } } }
      scope.launch { vm.hudCommands.collect { if (it == MediaSendFlowHudCommand.CloseScreen) screen = "closed" } }
    }
  }
  private fun render(state: MediaSendFlowState) {
    val focused = state.focusedMedia
    val editor = state.editorStateMap[focused?.uri]
    mute.visibility = if (state.isMuteVideoAudioEnabled && editor is EditorState.VideoTrim && focused?.isVideoGif == false) View.VISIBLE else View.GONE
    summary.text = "Focused ${focused?.uri}; ${state.selectedMedia.map { it.uri }}"
  }
  fun muteVisible(): Boolean {
    val check = java.util.concurrent.FutureTask { mute.isShown }
    activity.runOnUiThread(check); return check.get()
  }
  fun snapshot(): JSONObject {
    val state = viewModel?.state?.value ?: return JSONObject()
    fun editor(value: EditorState?): Map<String,Any?> = when(value) {
      is EditorState.VideoTrim -> mapOf("kind" to "video_trim","isMuted" to value.videoTrimData.isMuted,"startTimeUs" to value.videoTrimData.startTimeUs,"endTimeUs" to value.videoTrimData.endTimeUs)
      null -> emptyMap()
      else -> mapOf("kind" to value.javaClass.simpleName)
    }
    return JSONObject(mapOf("selectedItemIds" to state.selectedMedia.map { it.uri.toString() },"focusedItemId" to state.focusedMedia?.uri?.toString(),"focusedEditorState" to editor(state.editorStateMap[state.focusedMedia?.uri]),"editorStateByItem" to state.editorStateMap.entries.associate { it.key.toString() to editor(it.value) },"screen" to screen))
  }
}
