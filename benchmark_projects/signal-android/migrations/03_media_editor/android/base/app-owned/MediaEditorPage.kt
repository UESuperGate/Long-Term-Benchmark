package org.signal.benchmark.editor
import android.widget.Button
import android.widget.TextView
import android.widget.LinearLayout
import evaluator.harness.NativeUi
import org.signal.core.models.media.TransformProperties
import org.signal.mediasend.EditorState
import org.signal.mediasend.screens.edit.video.VideoTrimData

class MediaEditorPage {
  var trim: EditorState.VideoTrim? = null
  var transform: TransformProperties? = null
  init {
    val activity = requireNotNull(NativeUi.activity)
    val ready = java.util.concurrent.CountDownLatch(1)
    activity.runOnUiThread {
      val root = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL; setPadding(24,100,24,24) }
      val status = TextView(activity).apply { text="Media editor" }; root.addView(status)
      root.addView(Button(activity).apply { text="Open media editor"; contentDescription="open-editor"; setOnClickListener {
        trim = EditorState.VideoTrim(VideoTrimData(endTimeUs=1000,totalInputDurationUs=1000)); transform = TransformProperties.empty(); status.text="Video duration: ${trim?.clipDurationUs}"
      } })
      activity.setContentView(root); ready.countDown()
    }
    check(ready.await(5,java.util.concurrent.TimeUnit.SECONDS))
  }
}
