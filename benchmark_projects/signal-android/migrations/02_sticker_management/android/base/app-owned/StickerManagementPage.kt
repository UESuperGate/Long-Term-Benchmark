package org.thoughtcrime.securesms.stickers

import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import evaluator.harness.NativeUi

class StickerManagementPage {
  private val activity = requireNotNull(NativeUi.activity)
  internal val viewModel = StickerManagementViewModel.Factory(activity.application, StickerManagementRepository(activity.application)).create(StickerManagementViewModel::class.java)
  init {
    val ready = java.util.concurrent.CountDownLatch(1)
    activity.runOnUiThread {
      val root = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL; setPadding(24, 100, 24, 24) }
      val panel = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL; visibility = android.view.View.GONE }
      root.addView(Button(activity).apply { text = "Manage stickers"; contentDescription = "open-stickers"; setOnClickListener { panel.visibility = android.view.View.VISIBLE } })
      val packs = viewModel.stickerPacks.getValue()
      panel.addView(TextView(activity).apply { text = "Installed: ${packs?.installedPacks?.map { it.packId }}" })
      (packs?.blessedPacks.orEmpty() + packs?.availablePacks.orEmpty()).forEach { pack ->
        panel.addView(Button(activity).apply {
          text = "Install ${pack.packId}"; contentDescription = "install-${pack.packId}"
          setOnClickListener { viewModel.onStickerPackInstallClicked(pack.packId, pack.packKey) }
        })
      }
      root.addView(panel); activity.setContentView(root); ready.countDown()
    }
    check(ready.await(5, java.util.concurrent.TimeUnit.SECONDS))
  }
}
