package org.wikipedia.feed

import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.HostedActivity

class HomeActivity : HostedActivity {
    override val activityName: String = "HomeActivity"
    override var isResumed: Boolean = false
        private set
    override var isFinishing: Boolean = false
        private set

    val homeFragment = HomeFragment()

    fun onCreate() {
        homeFragment.onStart()
    }

    override fun onResume() {
        isResumed = true
        homeFragment.onResume()
    }

    override fun onPause() {
        isResumed = false
        homeFragment.onPause()
    }

    override fun onBackPressed() {
        isFinishing = true
        WikipediaApp.instance.activities.finish(this)
    }

    override fun onDestroy() {
        homeFragment.onDestroy()
    }
}
