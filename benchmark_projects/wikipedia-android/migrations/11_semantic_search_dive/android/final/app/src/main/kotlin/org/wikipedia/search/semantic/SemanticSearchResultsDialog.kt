package org.wikipedia.search.semantic

import org.wikipedia.Constants
import org.wikipedia.page.ExclusiveBottomSheetPresenter
import org.wikipedia.page.HostedDialog
import org.wikipedia.sdk.HostedActivity
import org.wikipedia.search.SearchActivity
import org.wikipedia.search.SearchResult
import org.wikipedia.search.SearchResultCallback
import org.wikipedia.search.semantic.SemanticSearchFeedbackDialog.FeedbackSuppression
import org.wikipedia.util.FeedbackUtil
import org.wikipedia.util.L10nUtil
import org.wikipedia.util.StringUtil
import org.wikipedia.util.UiState

class SemanticSearchResultsDialog(
    override val hostActivity: HostedActivity?,
    private val callback: SearchResultCallback?,
    query: String,
    languageCode: String,
    invokeSource: Constants.InvokeSource,
    showFeedback: Boolean
) : HostedDialog {
    val viewModel = SemanticSearchResultsViewModel(query, languageCode, invokeSource, showFeedback)

    val layoutDirection: String get() = if (L10nUtil.isLangRTL(viewModel.languageCode)) "rtl" else "ltr"
    val quotationMark: String get() = SemanticSearchResultsViewModel.getQuotationMark(viewModel.languageCode)
    val showLastUpdatedTime: Boolean get() = viewModel.languageCode == "ar"

    private var lastReportedStatus: String? = null

    init {
        viewModel.onStateChanged = { state ->
            val status = when (state) {
                is UiState.Loading -> "loading"
                is UiState.Error -> "error"
                is UiState.Success -> if (state.data.isEmpty()) "empty" else "success"
            }
            if (status != lastReportedStatus) {
                lastReportedStatus = status
                if (status == "success" || status == "empty") {
                    SemanticSearchAbTest().runIfEligible {
                        (hostActivity as? SearchActivity)?.instrument?.submitInteraction(
                            action = "impression",
                            actionSubtype = if (status == "empty") "semantic_result_empty" else "semantic_result",
                            elementId = "search_result",
                            actionContext = if (status == "success") {
                                mapOf("search_id_sem" to viewModel.lastXSearchIdSemantic)
                            } else null
                        )
                    }
                }
                if (status == "success") {
                    callback?.onSemanticSearchIdLoaded(viewModel.lastXSearchIdSemantic)
                }
            }
        }
        viewModel.onFeedbackVisible = {
            if (viewModel.isFeedbackPending) {
                val resumed = hostActivity?.isResumed ?: false
                if (resumed) {
                    viewModel.onFeedbackShown()
                    callback?.onSemanticSearchFeedbackShown()
                } else {
                    viewModel.suppressFeedback()
                    SemanticSearchFeedbackDialog.submitSuppressedEvent(
                        (hostActivity as? SearchActivity)?.instrument,
                        "cardview_result",
                        FeedbackSuppression.SCREEN_COVERED
                    )
                }
            }
        }
    }

    fun onCreateView() {
        // Trigger initial loading state observation if already transitioned synchronously during init
        viewModel.onStateChanged?.invoke(viewModel.semanticSearchResultsState)
    }

    fun clickResult(index: Int) {
        val state = viewModel.semanticSearchResultsState as? UiState.Success ?: return
        val searchResult = state.data.getOrNull(index) ?: return
        SemanticSearchAbTest().runIfEligible {
            (hostActivity as? SearchActivity)?.instrument?.submitInteraction(
                action = "click",
                actionSubtype = "semantic_result",
                elementId = "search_result",
                actionContext = mapOf(
                    "position" to searchResult.indexInApiCall,
                    "search_id_sem" to viewModel.lastXSearchIdSemantic,
                    "type" to searchResult.type.name
                )
            )
        }
        callback?.navigateToTitle(
            item = searchResult.pageTitle,
            inNewTab = false,
            position = searchResult.indexInApiCall,
            showSemanticSearchFeedback = viewModel.deferFeedbackToArticle(),
            highlightText = StringUtil.extractStringFromStyle("searchmatch", searchResult.snippet),
            semanticSearchId = viewModel.lastXSearchIdSemantic
        )
    }

    fun clickClose() {
        SemanticSearchAbTest().runIfEligible {
            val isFeedbackVisible = viewModel.feedbackState.isVisible
            (hostActivity as? SearchActivity)?.instrument?.submitInteraction(
                action = "click",
                actionSubtype = if (isFeedbackVisible) "cardview_result" else "semantic_result",
                elementId = if (isFeedbackVisible) "close_feedback_button" else "close_result_button"
            )
        }
        dismiss()
    }

    fun clickRetry() {
        viewModel.loadSemanticSearchResults()
    }

    fun selectFeedbackRating(isPositive: Boolean) {
        viewModel.selectFeedbackRating(isPositive)
    }

    fun submitFeedback(feedbackText: String) {
        val trimmedText = feedbackText.trim().take(230)
        val isPositive = viewModel.feedbackState.isPositive
        viewModel.submitFeedback()
        SemanticSearchAbTest().runIfEligible {
            isPositive?.let {
                (hostActivity as? SearchActivity)?.instrument?.submitInteraction(
                    action = "click",
                    actionSubtype = "cardview_result",
                    elementId = "feedback_submit",
                    actionContext = mapOf(
                        "score" to if (it) "1" else "0",
                        "text" to trimmedText,
                        "search_id_sem" to viewModel.lastXSearchIdSemantic,
                        "type" to SearchResult.SearchResultType.SEMANTIC.name
                    )
                )
            }
        }
        FeedbackUtil.showMessage("semantic_search_results_feedback_submitted_message")
    }

    fun dismiss() {
        onDestroy()
        ExclusiveBottomSheetPresenter.dismiss(this)
    }

    fun onDestroy() {
        viewModel.cancelTimers()
        if (viewModel.isFeedbackPending && !(hostActivity?.isChangingConfigurations ?: false)) {
            viewModel.suppressFeedback()
            SemanticSearchFeedbackDialog.submitSuppressedEvent(
                (hostActivity as? SearchActivity)?.instrument,
                "cardview_result",
                FeedbackSuppression.LEFT_ARTICLE
            )
        }
    }

    companion object {
        fun newInstance(
            hostActivity: HostedActivity?,
            callback: SearchResultCallback?,
            query: String,
            languageCode: String,
            invokeSource: Constants.InvokeSource,
            showFeedback: Boolean
        ): SemanticSearchResultsDialog {
            return SemanticSearchResultsDialog(hostActivity, callback, query, languageCode, invokeSource, showFeedback)
        }
    }
}
