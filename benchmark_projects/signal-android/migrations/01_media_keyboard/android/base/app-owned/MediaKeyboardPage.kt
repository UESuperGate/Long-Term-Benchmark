package org.signal.benchmark.media

import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import evaluator.harness.NativeUi
import org.thoughtcrime.securesms.components.compose.mediakeyboard.MediaKeyboardController
import org.thoughtcrime.securesms.components.compose.mediakeyboard.MediaKeyboardKey

class MediaKeyboardPage {
  val controller = MediaKeyboardController(320)
  init {
    val activity = requireNotNull(NativeUi.activity)
    val ready = java.util.concurrent.CountDownLatch(1)
    activity.runOnUiThread {
      val root = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL; setPadding(24, 80, 24, 24) }
      val status = TextView(activity).apply { text = "Conversation" }
      root.addView(status)
      root.addView(Button(activity).apply {
        text = "Open media keyboard"; contentDescription = "open-media"
        setOnClickListener { controller.show(MediaKeyboardKey("media")); status.text = "Media keyboard open" }
      })
      activity.setContentView(root); ready.countDown()
    }
    check(ready.await(5, java.util.concurrent.TimeUnit.SECONDS))
  }
}
