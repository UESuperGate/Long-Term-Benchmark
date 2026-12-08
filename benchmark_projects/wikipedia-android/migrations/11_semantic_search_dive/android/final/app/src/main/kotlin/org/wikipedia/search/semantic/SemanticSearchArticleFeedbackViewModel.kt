package org.wikipedia.search.semantic

import org.wikipedia.page.PageTitle
import org.wikipedia.sdk.Funnel

class SemanticSearchArticleFeedbackViewModel {
    var semanticSearchFeedback: SemanticSearchFeedback? = null
        private set

    fun setup(title: PageTitle, searchId: String?, funnel: Funnel?) {
        semanticSearchFeedback = SemanticSearchFeedback(title, searchId, funnel)
    }

    fun startCountdown(): Long {
        val feedback = semanticSearchFeedback ?: return 0L
        if (feedback.dueAtMillis == null) {
            semanticSearchFeedback = feedback.copy(dueAtMillis = SemanticSearchFeedbackDialog.ARTICLE_DISPLAY_DELAY_MILLIS)
        }
        return SemanticSearchFeedbackDialog.ARTICLE_DISPLAY_DELAY_MILLIS
    }

    fun clear() {
        semanticSearchFeedback = null
    }

    data class SemanticSearchFeedback(
        val title: PageTitle,
        val searchId: String?,
        val funnel: Funnel?,
        val dueAtMillis: Long? = null
    )
}
