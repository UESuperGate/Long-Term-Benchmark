package org.wikipedia.search.semantic

import org.wikipedia.analytics.testkitchen.TestKitchenAdapter
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.page.ExclusiveBottomSheetPresenter
import org.wikipedia.page.HostedDialog
import org.wikipedia.sdk.Funnel
import org.wikipedia.sdk.HostedActivity
import org.wikipedia.sdk.Instrument
import org.wikipedia.search.SearchResult
import org.wikipedia.util.FeedbackUtil

class SemanticSearchFeedbackDialog(
    override val hostActivity: HostedActivity?,
    languageCode: String,
    searchIdSemantic: String?,
    funnel: Funnel?
) : HostedDialog {
    val viewModel = SemanticSearchFeedbackViewModel(
        languageCodeArg = languageCode,
        searchIdSemantic = searchIdSemantic.orEmpty(),
        funnel = funnel
    )

    fun selectRating(isPositive: Boolean) {
        viewModel.selectRating(isPositive)
    }

    fun clickClose() {
        SemanticSearchAbTest().runIfEligible {
            viewModel.instrument.submitInteraction(
                action = "click",
                actionSubtype = "article_result",
                elementId = "close_feedback_button"
            )
        }
        dismiss()
    }

    fun clickSubmit(feedbackText: String) {
        val trimmedText = feedbackText.trim().take(230)
        val isPositive = viewModel.selectedRating
        SemanticSearchAbTest().runIfEligible {
            isPositive?.let {
                viewModel.instrument.submitInteraction(
                    action = "click",
                    actionSubtype = "article_result",
                    elementId = "feedback_submit",
                    actionContext = mapOf(
                        "score" to if (it) "1" else "0",
                        "text" to trimmedText,
                        "search_id_sem" to viewModel.searchIdSemantic,
                        "type" to SearchResult.SearchResultType.SEMANTIC.name
                    )
                )
            }
        }
        FeedbackUtil.showMessage("semantic_search_results_feedback_submitted_message")
        dismiss()
    }

    fun dismiss() {
        ExclusiveBottomSheetPresenter.dismiss(this)
    }

    enum class FeedbackSuppression(val value: String) {
        LEFT_ARTICLE("left_article"),
        STARTED_ACTIVITY("started_activity"),
        SCREEN_COVERED("screen_covered")
    }

    companion object {
        const val ARTICLE_DISPLAY_DELAY_MILLIS = 5000L

        fun newInstrument(funnel: Funnel?, wikiSite: WikiSite): Instrument {
            return TestKitchenAdapter.client.getInstrument("apps-search")
                .setDefaultActionSource("search")
                .setDefaultMediaWikiData(wikiSite.dbName())
                .continueFunnel(funnel)
                .also { SemanticSearchAbTest().setExperimentIfEligible(it) }
        }

        fun submitSuppressedEvent(instrument: Instrument?, actionSubtype: String, suppression: FeedbackSuppression) {
            SemanticSearchAbTest().runIfEligible {
                instrument?.submitInteraction(
                    action = "error",
                    actionSubtype = actionSubtype,
                    elementId = "feedback_prompt",
                    actionContext = mapOf("error_type" to suppression.value)
                )
            }
        }

        fun newInstance(
            hostActivity: HostedActivity?,
            languageCode: String,
            searchIdSemantic: String?,
            funnel: Funnel?
        ): SemanticSearchFeedbackDialog {
            return SemanticSearchFeedbackDialog(hostActivity, languageCode, searchIdSemantic, funnel)
        }
    }
}
