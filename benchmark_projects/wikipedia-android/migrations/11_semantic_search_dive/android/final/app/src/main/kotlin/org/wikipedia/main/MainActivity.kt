package org.wikipedia.main

import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.HostedActivity

class MainActivity : HostedActivity {
    override val activityName: String = "MainActivity"
    override var isResumed: Boolean = false
        private set
    override var isFinishing: Boolean = false
        private set
    override var isChangingConfigurations: Boolean = false
        private set

    override fun onResume() {
        isResumed = true
    }

    override fun onPause() {
        isResumed = false
    }

    override fun onBackPressed() {
        isFinishing = true
        WikipediaApp.instance.activities.finish(this)
    }

    override fun onDestroy() {}
}
