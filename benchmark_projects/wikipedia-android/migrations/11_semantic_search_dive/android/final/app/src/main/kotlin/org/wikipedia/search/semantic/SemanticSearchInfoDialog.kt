package org.wikipedia.search.semantic

import org.wikipedia.page.ExclusiveBottomSheetPresenter
import org.wikipedia.page.HostedDialog
import org.wikipedia.sdk.HostedActivity
import org.wikipedia.search.SearchActivity
import org.wikipedia.util.L10nUtil
import org.wikipedia.util.UriUtil

class SemanticSearchInfoDialog(
    override val hostActivity: HostedActivity?,
    val languageCode: String
) : HostedDialog {
    val layoutDirection: String get() = if (L10nUtil.isLangRTL(languageCode)) "rtl" else "ltr"
    val quotationMark: String get() = SemanticSearchResultsViewModel.getQuotationMark(languageCode)
    val showLastUpdatedTime: Boolean get() = languageCode == "ar"
    val sampleTitle: String
        get() = when (languageCode) {
            "ja" -> "月"
            "fr" -> "Lune"
            "ar" -> "القمر"
            else -> "Moon"
        }

    fun onCreateView() {
        SemanticSearchAbTest().runIfEligible {
            (hostActivity as? SearchActivity)?.instrument?.submitInteraction(
                action = "impression",
                actionSubtype = "feature_info",
                elementId = "feature_info"
            )
        }
    }

    fun clickClose() {
        SemanticSearchAbTest().runIfEligible {
            (hostActivity as? SearchActivity)?.instrument?.submitInteraction(
                action = "click",
                actionSubtype = "feature_info",
                elementId = "close_info_button"
            )
        }
        ExclusiveBottomSheetPresenter.dismiss(this)
    }

    fun clickLearnMore() {
        SemanticSearchAbTest().runIfEligible {
            (hostActivity as? SearchActivity)?.instrument?.submitInteraction(
                action = "click",
                actionSubtype = "feature_info",
                elementId = "learn_more_button"
            )
        }
        UriUtil.visitInExternalBrowser(LEARN_MORE_URL)
        ExclusiveBottomSheetPresenter.dismiss(this)
    }

    companion object {
        private const val LEARN_MORE_URL = "https://www.mediawiki.org/wiki/Readers/Information_Retrieval/Phase_2"

        fun newInstance(hostActivity: HostedActivity?, languageCode: String): SemanticSearchInfoDialog {
            return SemanticSearchInfoDialog(hostActivity, languageCode)
        }
    }
}
