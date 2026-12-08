package org.wikipedia.search.semantic

import org.wikipedia.WikipediaApp
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.sdk.Funnel
import org.wikipedia.sdk.Instrument

class SemanticSearchFeedbackViewModel(
    languageCodeArg: String,
    val searchIdSemantic: String,
    funnel: Funnel?
) {
    val languageCode: String = languageCodeArg.ifEmpty { WikipediaApp.instance.languageState.appLanguageCode }
    val instrument: Instrument = SemanticSearchFeedbackDialog.newInstrument(funnel, WikiSite.forLanguageCode(languageCode))
    var selectedRating: Boolean? = null
        private set

    fun selectRating(isPositive: Boolean) {
        selectedRating = isPositive
    }
}
