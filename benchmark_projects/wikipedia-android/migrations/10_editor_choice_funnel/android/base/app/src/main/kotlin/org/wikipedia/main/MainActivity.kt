/*
 * Port of main/MainActivity.kt (r/50600), reduced to intent handling: the launcher activity receives wikipedia:// links
 * (see AppManifest) and passes them on to PageActivity.
 */
package org.wikipedia.main

import android.content.Intent
import android.net.Uri
import org.wikipedia.analytics.testkitchen.TestKitchenAdapter
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.sdk.HostedActivity

class MainActivity(private val startPageActivity: (Intent) -> Unit) : HostedActivity {
    override val activityName = "MainActivity"

    fun onCreate(intent: Intent) {
        handleIntent(intent)
    }

    private fun handleIntent(intent: Intent) {
        if (intent.action == Intent.ACTION_MAIN && intent.categories?.contains(Intent.CATEGORY_LAUNCHER) == true) {
            TestKitchenAdapter.client.getInstrument("apps-open")
                .submitInteraction(action = "app_open", actionSource = "app_icon")
        }
        if (Intent.ACTION_VIEW == intent.action && intent.data != null) {
            // TODO: handle special cases of non-article content, e.g. shared reading lists.
            intent.data?.let {
                if (it.authority.orEmpty().endsWith(WikiSite.BASE_DOMAIN)) {
                    // Pass it right along to PageActivity
                    val uri = Uri.parse(it.toString().replace("wikipedia://", WikiSite.DEFAULT_SCHEME + "://"))
                    startPageActivity(Intent(Intent.ACTION_VIEW, uri))
                }
            }
        }
    }

    override fun onBackPressed() {
    }
}
