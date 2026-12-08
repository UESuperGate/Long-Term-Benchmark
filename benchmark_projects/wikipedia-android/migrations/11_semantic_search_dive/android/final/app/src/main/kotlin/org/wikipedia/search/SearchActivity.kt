package org.wikipedia.search

import org.wikipedia.Constants
import org.wikipedia.WikipediaApp
import org.wikipedia.analytics.testkitchen.TestKitchenAdapter
import org.wikipedia.page.ExclusiveBottomSheetPresenter
import org.wikipedia.sdk.HostedActivity
import org.wikipedia.sdk.Instrument
import org.wikipedia.search.semantic.SemanticSearchAbTest
import org.wikipedia.search.semantic.SemanticSearchResultsDialog

class SearchActivity(
    invokeSource: Constants.InvokeSource = Constants.InvokeSource.SEARCH,
    initialQuery: String? = null
) : HostedActivity {
    override val activityName: String = "SearchActivity"
    override var isResumed: Boolean = false
        private set
    override var isFinishing: Boolean = false
        private set
    override var isChangingConfigurations: Boolean = false
        private set

    var instrument: Instrument? = null
        private set

    val searchFragment = SearchFragment(this, invokeSource, initialQuery)

    fun onCreate() {
        instrument = TestKitchenAdapter.client.getInstrument("apps-search")
            .setDefaultActionSource("search")
            .startFunnel("search")
            .also { SemanticSearchAbTest().setExperimentIfEligible(it) }
        searchFragment.onCreateView()
    }

    override fun onResume() {
        isResumed = true
    }

    override fun onPause() {
        isResumed = false
    }

    override fun onBackPressed() {
        isFinishing = true
        instrument?.submitInteraction("click", elementId = "search_back")
        WikipediaApp.instance.activities.finish(this)
    }

    override fun onDestroy() {
        (ExclusiveBottomSheetPresenter.getCurrentBottomSheet(this) as? SemanticSearchResultsDialog)?.onDestroy()
        searchFragment.searchResultsFragment.viewModel.cleanup()
    }
}
