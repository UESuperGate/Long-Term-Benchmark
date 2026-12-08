package org.wikipedia.page

import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.Cancellable
import org.wikipedia.sdk.Funnel
import org.wikipedia.sdk.HostedActivity
import org.wikipedia.search.semantic.SemanticSearchArticleFeedbackViewModel
import org.wikipedia.search.semantic.SemanticSearchArticleFeedbackViewModel.SemanticSearchFeedback
import org.wikipedia.search.semantic.SemanticSearchFeedbackDialog
import org.wikipedia.search.semantic.SemanticSearchFeedbackDialog.FeedbackSuppression

class PageActivity : HostedActivity, PageFragment.Callback {
    override val activityName: String = "PageActivity"
    override var isResumed: Boolean = false
        private set
    override var isFinishing: Boolean = false
        private set
    override var isChangingConfigurations: Boolean = false
        private set
    var isCabOpen: Boolean = false

    val pageFragment = PageFragment(this)
    private val semanticSearchFeedbackViewModel = SemanticSearchArticleFeedbackViewModel()
    private var semanticSearchFeedbackTask: Cancellable? = null

    fun startWithIntent(extras: Map<String, Any?>) {
        val title = extras[ARG_TITLE] as? PageTitle ?: return
        val entry = extras[EXTRA_HISTORYENTRY] as? HistoryEntry ?: HistoryEntry(title, HistoryEntry.SOURCE_SEARCH)
        cancelSemanticSearchFeedback(FeedbackSuppression.LEFT_ARTICLE)
        if (extras[EXTRA_SHOW_SEMANTIC_SEARCH_FEEDBACK] as? Boolean == true) {
            semanticSearchFeedbackViewModel.setup(
                title = title,
                searchId = extras[EXTRA_SEMANTIC_SEARCH_ID] as? String,
                funnel = extras[EXTRA_SEMANTIC_SEARCH_FUNNEL] as? Funnel
            )
        }
        val highlightText = extras[EXTRA_HIGHLIGHT_TEXT] as? String
        loadPage(title, entry, highlightText)
    }

    fun loadPage(title: PageTitle, entry: HistoryEntry, highlightText: String? = null) {
        pageFragment.loadPage(title, entry, highlightText)
        if (pageFragment.page != null && !pageFragment.isLoading) {
            scheduleSemanticSearchFeedback()
        }
    }

    override fun onPageLoadComplete() {
        scheduleSemanticSearchFeedback()
    }

    override fun onPageLoadError(title: PageTitle) {
        cancelSemanticSearchFeedback()
    }

    private fun scheduleSemanticSearchFeedback() {
        val pendingFeedback = semanticSearchFeedbackViewModel.semanticSearchFeedback ?: return
        if (pageFragment.title != pendingFeedback.title) {
            cancelSemanticSearchFeedback(FeedbackSuppression.LEFT_ARTICLE)
            return
        }
        if (semanticSearchFeedbackTask != null) {
            return
        }
        val delayMillis = semanticSearchFeedbackViewModel.startCountdown()
        semanticSearchFeedbackTask = WikipediaApp.instance.mainScheduler.postDelayed(delayMillis) {
            val suppression = when {
                pageFragment.title != pendingFeedback.title -> FeedbackSuppression.LEFT_ARTICLE
                !isResumed || ExclusiveBottomSheetPresenter.getCurrentBottomSheet(this) != null -> FeedbackSuppression.SCREEN_COVERED
                isCabOpen || pageFragment.sidePanelHandler.isVisible -> FeedbackSuppression.STARTED_ACTIVITY
                else -> null
            }
            if (suppression == null) {
                ExclusiveBottomSheetPresenter.show(
                    SemanticSearchFeedbackDialog.newInstance(
                        hostActivity = this,
                        languageCode = pendingFeedback.title.wikiSite.languageCode,
                        searchIdSemantic = pendingFeedback.searchId,
                        funnel = pendingFeedback.funnel
                    )
                )
            } else {
                submitSemanticSearchFeedbackSuppressed(pendingFeedback, suppression)
            }
            semanticSearchFeedbackViewModel.clear()
            semanticSearchFeedbackTask = null
        }
    }

    private fun cancelSemanticSearchFeedback(suppression: FeedbackSuppression? = null) {
        val pendingFeedback = semanticSearchFeedbackViewModel.semanticSearchFeedback
        if (pendingFeedback != null && suppression != null) {
            submitSemanticSearchFeedbackSuppressed(pendingFeedback, suppression)
        }
        semanticSearchFeedbackTask?.cancel()
        semanticSearchFeedbackTask = null
        semanticSearchFeedbackViewModel.clear()
    }

    private fun submitSemanticSearchFeedbackSuppressed(pendingFeedback: SemanticSearchFeedback, suppression: FeedbackSuppression) {
        SemanticSearchFeedbackDialog.submitSuppressedEvent(
            instrument = SemanticSearchFeedbackDialog.newInstrument(pendingFeedback.funnel, pendingFeedback.title.wikiSite),
            actionSubtype = "article_result",
            suppression = suppression
        )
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

    override fun onDestroy() {
        if (isFinishing) {
            cancelSemanticSearchFeedback(FeedbackSuppression.LEFT_ARTICLE)
        } else if (!isChangingConfigurations) {
            cancelSemanticSearchFeedback(FeedbackSuppression.SCREEN_COVERED)
        }
    }

    companion object {
        const val ARG_TITLE = "title"
        const val EXTRA_HISTORYENTRY = "org.wikipedia.history.historyentry"
        const val EXTRA_SHOW_SEMANTIC_SEARCH_FEEDBACK = "org.wikipedia.search.semantic.show_feedback"
        const val EXTRA_SEMANTIC_SEARCH_ID = "org.wikipedia.search.semantic.search_id"
        const val EXTRA_SEMANTIC_SEARCH_FUNNEL = "org.wikipedia.search.semantic.funnel"
        const val EXTRA_HIGHLIGHT_TEXT = "org.wikipedia.page.highlight_text"
    }
}
