package org.wordpress.android.ui.posts.prepublishing

import org.wordpress.android.fluxc.store.TaxonomyStore
import org.wordpress.android.sdk.SiteModel

enum class PrepublishingScreen {
    HOME,
    PUBLISH,
    TAGS,
    CATEGORIES,
    ADD_CATEGORY,
    CLOSED,
}

class PrepublishingViewModel(
    private val taxonomyStore: TaxonomyStore,
) {
    private lateinit var site: SiteModel
    private var tagsFetched = false
    var currentScreen: PrepublishingScreen? = null
        private set

    var onTriggerDeviceBack: ((PrepublishingScreen) -> Unit)? = null
    var onScreenChanged: ((PrepublishingScreen) -> Unit)? = null

    fun start(site: SiteModel, initialScreen: PrepublishingScreen? = null) {
        this.site = site
        val target = initialScreen ?: PrepublishingScreen.HOME
        currentScreen = target
        onScreenChanged?.invoke(target)
        if (!tagsFetched) {
            tagsFetched = true
            taxonomyStore.fetchTags(site)
        }
    }

    fun navigateTo(screen: PrepublishingScreen) {
        currentScreen = screen
        onScreenChanged?.invoke(screen)
    }

    fun onDeviceBackPressed() {
        // 27.1: TAGS is NOT handled here, so pending text is not committed on device back
        if (currentScreen == PrepublishingScreen.CATEGORIES || currentScreen == PrepublishingScreen.ADD_CATEGORY) {
            onTriggerDeviceBack?.invoke(currentScreen!!)
        } else {
            onBackClicked()
        }
    }

    fun onBackClicked() {
        currentScreen = when {
            currentScreen == PrepublishingScreen.ADD_CATEGORY -> PrepublishingScreen.CATEGORIES
            currentScreen != PrepublishingScreen.HOME -> PrepublishingScreen.HOME
            else -> PrepublishingScreen.CLOSED
        }
        currentScreen?.let { onScreenChanged?.invoke(it) }
    }

    fun onCloseClicked() {
        currentScreen = PrepublishingScreen.CLOSED
        onScreenChanged?.invoke(PrepublishingScreen.CLOSED)
    }
}
