/*
 * Port of main/MainActivity.kt (r/50610), reduced to intent handling: since r/50610 the launcher activity no longer
 * receives view links (see AppManifest).
 */
package org.wikipedia.main

import android.content.Intent
import org.wikipedia.analytics.testkitchen.TestKitchenAdapter
import org.wikipedia.sdk.HostedActivity

class MainActivity : HostedActivity {
    override val activityName = "MainActivity"

    fun onCreate(intent: Intent) {
        if (intent.action == Intent.ACTION_MAIN && intent.categories?.contains(Intent.CATEGORY_LAUNCHER) == true) {
            TestKitchenAdapter.client.getInstrument("apps-open")
                .submitInteraction(action = "app_open", actionSource = "app_icon")
        }
    }

    fun onNewIntent(@Suppress("UNUSED_PARAMETER") intent: Intent) {
    }

    override fun onBackPressed() {
    }
}
