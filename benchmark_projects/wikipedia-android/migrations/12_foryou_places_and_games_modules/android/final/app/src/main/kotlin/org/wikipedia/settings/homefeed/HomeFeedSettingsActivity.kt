package org.wikipedia.settings.homefeed

import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.HostedActivity

class HomeFeedSettingsActivity : HostedActivity {
    override val activityName: String = "HomeFeedSettingsActivity"
    override var isResumed: Boolean = false
        private set
    override var isFinishing: Boolean = false
        private set

    val viewModel = ModulesViewModel()
    var currentScreen: String = "forYouModules"
        private set
    var showAllOffDialog: Boolean = false
        private set
    var lastToggledOffKey: String = ""
        private set

    private val instrument = WikipediaApp.instance.testKitchenClient.getInstrument("apps-feed")
    val feedConfigurationScreen = FeedConfigurationScreen(
        viewModel = viewModel,
        onLocationClick = {
            WikipediaApp.instance.activities.startActivity("PlacesActivity")
        }
    )

    fun openForYouModules() {
        currentScreen = "forYouModules"
    }

    fun openFeedConfiguration() {
        currentScreen = "feedConfiguration"
    }

    fun toggleModule(key: String, isVisible: Boolean) {
        if (ForYouModuleType.values().none { it.key == key }) {
            return
        }
        instrument.submitInteraction(
            action = if (isVisible) "enable" else "disable",
            actionSubtype = "feed_for_you",
            elementId = key
        )
        viewModel.toggleModuleVisibility(key, isVisible)
        if (!isVisible) {
            val hidden = viewModel.hiddenModules
            if (ForYouModuleType.values().all { hidden.contains(it.key) }) {
                lastToggledOffKey = key
                showAllOffDialog = true
            }
        }
    }

    fun confirmAllOff() {
        if (!showAllOffDialog) return
        showAllOffDialog = false
        instrument.submitInteraction("click", actionSubtype = "feed_for_you", elementId = "modules_off_confirm")
    }

    fun cancelAllOff() {
        if (!showAllOffDialog) return
        showAllOffDialog = false
        instrument.submitInteraction("click", actionSubtype = "feed_for_you", elementId = "modules_off_cancel")
        viewModel.toggleModuleVisibility(lastToggledOffKey, true)
    }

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
