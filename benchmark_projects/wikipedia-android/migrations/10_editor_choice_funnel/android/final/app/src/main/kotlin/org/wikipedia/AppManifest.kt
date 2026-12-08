/* The view-intent filters of AndroidManifest.xml (r/50610): which activity receives a link. */
package org.wikipedia

import android.net.Uri

object AppManifest {
    const val MAIN_ACTIVITY = "MainActivity"
    const val PAGE_ACTIVITY = "PageActivity"

    /** The activity whose intent filter matches an ACTION_VIEW intent for [uri]. */
    fun activityForViewIntent(uri: Uri): String = when (uri.scheme) {
        "http", "https", "wikipedia" -> PAGE_ACTIVITY
        else -> PAGE_ACTIVITY
    }
}
