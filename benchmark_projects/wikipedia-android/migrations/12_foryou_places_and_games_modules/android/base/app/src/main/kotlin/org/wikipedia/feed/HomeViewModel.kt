package org.wikipedia.feed

import org.wikipedia.Constants
import org.wikipedia.WikipediaApp
import org.wikipedia.database.AppDatabase
import org.wikipedia.dataclient.ServiceFactory
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.feed.model.BasedOnInterestCard
import org.wikipedia.feed.model.ForYouCard
import org.wikipedia.feed.personalization.homepreference.HomePreferenceType
import org.wikipedia.page.PageTitle
import org.wikipedia.sdk.Cancellable
import org.wikipedia.settings.Prefs
import org.wikipedia.settings.SettingsRepository
import org.wikipedia.settings.homefeed.ForYouModuleType

enum class HomeTab {
    COMMUNITY,
    FOR_YOU
}

enum class FeedEmptyState {
    ALL_MODULES_HIDDEN,
    NO_DATA
}

sealed class ForYouModule {
    abstract val age: Int
    abstract val index: Int
    abstract val cards: List<ForYouCard>

    abstract fun withCards(cards: List<ForYouCard>): ForYouModule
    abstract fun moduleKey(): String

    data class BasedOnInterest(
        override val age: Int,
        override val index: Int,
        override val cards: List<ForYouCard>
    ) : ForYouModule() {
        override fun withCards(cards: List<ForYouCard>): ForYouModule = copy(cards = cards)
        override fun moduleKey(): String = ForYouModuleType.BASED_ON_INTEREST.name
    }

    data class ContinueReading(
        override val age: Int,
        override val index: Int,
        override val cards: List<ForYouCard>
    ) : ForYouModule() {
        override fun withCards(cards: List<ForYouCard>): ForYouModule = copy(cards = cards)
        override fun moduleKey(): String = ForYouModuleType.CONTINUE_READING.name
    }

    data class BecauseYouRead(
        override val age: Int,
        override val index: Int,
        override val cards: List<ForYouCard>
    ) : ForYouModule() {
        override fun withCards(cards: List<ForYouCard>): ForYouModule = copy(cards = cards)
        override fun moduleKey(): String = ForYouModuleType.BECAUSE_YOU_READ.name
    }
}

data class ForYouContentState(
    val modules: List<ForYouModule> = emptyList(),
    val wikiSite: WikiSite = WikiSite.forLanguageCode(Prefs.homeLanguageCode),
    val isInitialLoading: Boolean = false,
    val isLoadingMore: Boolean = false,
    val error: String? = null,
    val isInterestModuleHidden: Boolean = false,
    val emptyState: FeedEmptyState? = null
)

class HomeViewModel {
    var wikiSite: WikiSite = WikiSite.forLanguageCode(Prefs.homeLanguageCode)
        private set
    var selectedTab: HomeTab =
        if (Prefs.homePreferenceSelection == HomePreferenceType.PERSONALIZED) HomeTab.FOR_YOU else HomeTab.COMMUNITY
        private set

    private var rawForYouModules: List<ForYouModule> = emptyList()
    private var isInitialLoading: Boolean = false
    private var forYouError: String? = null
    private var hiddenModules: Set<String> = emptySet()
    private var forYouBatchIndex: Int = 0
    private val listeners = mutableListOf<() -> Unit>()
    private var hiddenModulesSub: Cancellable? = null

    var forYouState: ForYouContentState = ForYouContentState(wikiSite = wikiSite)
        private set

    init {
        hiddenModulesSub = SettingsRepository.observeHiddenModules { set ->
            hiddenModules = set
            recomputeForYouState()
        }
        if (selectedTab == HomeTab.FOR_YOU) {
            loadForYouContent()
        }
    }

    fun observe(listener: () -> Unit): Cancellable {
        listeners += listener
        listener()
        return Cancellable { listeners.remove(listener) }
    }

    private fun recomputeForYouState() {
        val visibleModules = rawForYouModules.filterNot { hiddenModules.contains(it.moduleKey()) }
        val areAllModulesHidden = ForYouModuleType.values().all { hiddenModules.contains(it.name) }
        val isInterestModuleHidden = hiddenModules.contains(ForYouModuleType.BASED_ON_INTEREST.name)
        val emptyState = when {
            areAllModulesHidden -> FeedEmptyState.ALL_MODULES_HIDDEN
            !isInitialLoading && forYouError == null && visibleModules.isEmpty() -> FeedEmptyState.NO_DATA
            else -> null
        }
        forYouState = ForYouContentState(
            modules = visibleModules,
            wikiSite = wikiSite,
            isInitialLoading = isInitialLoading,
            error = forYouError,
            isInterestModuleHidden = isInterestModuleHidden,
            emptyState = emptyState
        )
        listeners.toList().forEach { it() }
    }

    fun selectTab(tab: HomeTab) {
        selectedTab = tab
        if (tab == HomeTab.FOR_YOU && rawForYouModules.isEmpty() && !isInitialLoading) {
            loadForYouContent()
        } else {
            recomputeForYouState()
        }
    }

    fun updateLanguage(langCode: String) {
        wikiSite = WikiSite.forLanguageCode(langCode)
        Prefs.homeLanguageCode = langCode
        if (selectedTab == HomeTab.FOR_YOU) {
            refreshForYouContent()
        } else {
            recomputeForYouState()
        }
    }

    fun refreshForYouContent() {
        forYouBatchIndex = 0
        rawForYouModules = emptyList()
        forYouError = null
        loadForYouContent()
    }

    fun loadForYouContent() {
        if (isInitialLoading) return
        val topics = AppDatabase.instance.topicInterestDao().getAllRandom().distinctBy { it.topicId }.take(5)
        if (topics.isEmpty()) {
            rawForYouModules = emptyList()
            isInitialLoading = false
            forYouError = null
            recomputeForYouState()
            return
        }
        isInitialLoading = true
        forYouError = null
        recomputeForYouState()

        val loaded = mutableListOf<ForYouModule>()
        var remaining = topics.size
        val site = wikiSite
        val age = forYouBatchIndex
        topics.forEachIndexed { idx, topic ->
            ServiceFactory.get(site).getArticlesByTopic(topic.topicId, 20) { result ->
                if (site != wikiSite) return@getArticlesByTopic
                result.onSuccess { pages ->
                    val cards = pages.map { page ->
                        val title = PageTitle(
                            text = page.title,
                            wiki = site,
                            thumbUrl = page.thumbUrl,
                            description = page.description,
                            displayText = page.displayTitle ?: page.title,
                            extract = page.extract
                        )
                        BasedOnInterestCard(title, topic.topicId)
                    }.take(Constants.SUGGESTION_REQUEST_ITEMS)
                    if (cards.isNotEmpty()) {
                        loaded.add(ForYouModule.BasedOnInterest(age, idx, cards))
                    }
                }.onFailure { err ->
                    forYouError = err.message ?: "error"
                }
                remaining--
                if (remaining == 0) {
                    isInitialLoading = false
                    forYouBatchIndex++
                    rawForYouModules = loaded.sortedBy { it.index }
                    recomputeForYouState()
                }
            }
        }
    }

    fun hideForYouCard(card: ForYouCard) {
        val updated = rawForYouModules.mapNotNull { module ->
            val filtered = module.cards.filterNot { it.hideKey == card.hideKey }
            if (filtered.isEmpty()) null else module.withCards(filtered)
        }
        rawForYouModules = updated
        recomputeForYouState()
    }

    fun hideModule(moduleKey: String) {
        SettingsRepository.addHiddenModule(moduleKey)
    }

    fun restoreModule(moduleKey: String) {
        SettingsRepository.removeHiddenModule(moduleKey)
    }

    fun cleanup() {
        hiddenModulesSub?.cancel()
    }
}
