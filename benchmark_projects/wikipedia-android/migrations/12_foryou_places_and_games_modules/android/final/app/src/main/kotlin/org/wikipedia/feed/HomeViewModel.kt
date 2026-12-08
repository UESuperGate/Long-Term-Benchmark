package org.wikipedia.feed

import org.wikipedia.Constants
import org.wikipedia.WikipediaApp
import org.wikipedia.database.AppDatabase
import org.wikipedia.dataclient.ServiceFactory
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.feed.model.BasedOnInterestCard
import org.wikipedia.feed.model.ForYouCard
import org.wikipedia.feed.model.GamesModulePromptCard
import org.wikipedia.feed.model.PlacesOfInterestCard
import org.wikipedia.feed.model.WikiGameCard
import org.wikipedia.feed.personalization.homepreference.HomePreferenceType
import org.wikipedia.feed.wikigames.WikiGame
import org.wikipedia.games.WikiGames
import org.wikipedia.games.onthisday.OnThisDayGameProvider
import org.wikipedia.page.PageTitle
import org.wikipedia.sdk.Cancellable
import org.wikipedia.settings.Prefs
import org.wikipedia.settings.SettingsRepository
import org.wikipedia.settings.homefeed.ForYouModuleType
import org.wikipedia.util.GeoUtil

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

    data class PlacesOfInterest(
        override val age: Int,
        override val index: Int,
        override val cards: List<ForYouCard>,
        val hasLocationPermission: Boolean,
        val isLoading: Boolean = false
    ) : ForYouModule() {
        override fun withCards(cards: List<ForYouCard>): ForYouModule = copy(cards = cards)
        override fun moduleKey(): String = ForYouModuleType.PLACES_OF_INTEREST.name
    }

    data class Games(
        override val age: Int,
        override val index: Int,
        override val cards: List<ForYouCard>,
        val isLoading: Boolean = false
    ) : ForYouModule() {
        override fun withCards(cards: List<ForYouCard>): ForYouModule = copy(cards = cards)
        override fun moduleKey(): String = ForYouModuleType.GAMES.name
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
    private var placesModule: ForYouModule.PlacesOfInterest? = null
    private var gameModule: ForYouModule.Games? = null
    private var isInitialLoading: Boolean = false
    private var forYouError: String? = null
    private var hiddenModules: Set<String> = emptySet()
    private var hiddenCards: Set<String> = emptySet()
    private var forYouBatchIndex: Int = 0
    private var placesGeneration: Int = 0
    private var gamesGeneration: Int = 0
    private var initialized: Boolean = false

    private val listeners = mutableListOf<() -> Unit>()
    private var hiddenModulesSub: Cancellable? = null
    private var hiddenCardsSub: Cancellable? = null
    private var locationSub: Cancellable? = null
    private var permissionSub: Cancellable? = null
    private var gameHistorySub: Cancellable? = null

    var forYouState: ForYouContentState = ForYouContentState(wikiSite = wikiSite)
        private set

    init {
        SettingsRepository.migrateLegacyHiddenCards()
        hiddenModulesSub = SettingsRepository.observeHiddenModules { set ->
            hiddenModules = set
            if (initialized) recomputeForYouState()
        }
        hiddenCardsSub = SettingsRepository.observeHiddenCards { set ->
            hiddenCards = set
            if (initialized) recomputeForYouState()
        }
        if (selectedTab == HomeTab.FOR_YOU) {
            loadForYouContent()
        }
        locationSub = Prefs.observePlacesLastLocation {
            if (initialized) reloadPlacesModule()
        }
        permissionSub = WikipediaApp.instance.permissions.observeLocationPermission {
            if (initialized) reloadPlacesModule()
        }
        initialized = true
        reloadPlacesModule()
        subscribeGameModule()
    }

    fun observe(listener: () -> Unit): Cancellable {
        listeners += listener
        listener()
        return Cancellable { listeners.remove(listener) }
    }

    private fun recomputeForYouState() {
        val reactive = listOfNotNull(placesModule, gameModule)
        val visibleModules = (rawForYouModules + reactive)
            .sortedBy { ForYouModuleType.valueOf(it.moduleKey()).ordinal }
            .filterNot { hiddenModules.contains(it.moduleKey()) }
            .mapNotNull { module ->
                val visibleCards = module.cards.filterNot { hiddenCards.contains(it.hideKey) }
                if (module.cards.isNotEmpty() && visibleCards.isEmpty()) null else module.withCards(visibleCards)
            }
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
        val changed = wikiSite.languageCode != langCode
        wikiSite = WikiSite.forLanguageCode(langCode)
        Prefs.homeLanguageCode = langCode
        if (selectedTab == HomeTab.FOR_YOU) {
            forYouBatchIndex = 0
            rawForYouModules = emptyList()
            forYouError = null
            loadForYouContent()
        } else {
            recomputeForYouState()
        }
        if (changed) {
            reloadPlacesModule()
            subscribeGameModule()
        }
    }

    fun refreshForYouContent() {
        forYouBatchIndex = 0
        rawForYouModules = emptyList()
        forYouError = null
        loadForYouContent()
        reloadPlacesModule()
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

    fun reloadPlacesModule() {
        val generation = ++placesGeneration
        if (!hasLocationPermission()) {
            placesModule = ForYouModule.PlacesOfInterest(
                age = 0,
                index = 0,
                cards = emptyList(),
                hasLocationPermission = false,
                isLoading = false
            )
            recomputeForYouState()
            return
        }
        val location = Prefs.placesLastLocationAndZoomLevel
        if (location == null) {
            placesModule = ForYouModule.PlacesOfInterest(
                age = 0,
                index = 0,
                cards = emptyList(),
                hasLocationPermission = false,
                isLoading = false
            )
            recomputeForYouState()
            return
        }
        placesModule = ForYouModule.PlacesOfInterest(
            age = 0,
            index = 0,
            cards = emptyList(),
            hasLocationPermission = true,
            isLoading = true
        )
        recomputeForYouState()

        val site = wikiSite
        val coordinates = "${location.latitude}|${location.longitude}"
        ServiceFactory.get(site).getGeoSearchWithExtracts(
            coordinates = coordinates,
            radiusMeters = Constants.PLACES_SEARCH_RADIUS_METERS,
            limit = Constants.PLACES_ARTICLES_REQUEST_LIMIT
        ) { result ->
            if (generation != placesGeneration) return@getGeoSearchWithExtracts
            result.onSuccess { pages ->
                val cards = pages
                    .filter { !it.coordinates.isNullOrEmpty() }
                    .sortedBy { page ->
                        val coord = page.coordinates!!.first()
                        GeoUtil.distanceMeters(location.latitude, location.longitude, coord.lat, coord.lon)
                    }
                    .map { page ->
                        val coord = page.coordinates!!.first()
                        val title = PageTitle(
                            text = page.title,
                            wiki = site,
                            thumbUrl = page.thumbUrl,
                            description = page.description,
                            displayText = page.displayTitle ?: page.title,
                            extract = page.extract
                        )
                        val distance = GeoUtil.getDistanceWithUnit(
                            location.latitude,
                            location.longitude,
                            coord.lat,
                            coord.lon,
                            WikipediaApp.instance.localeCountry
                        )
                        PlacesOfInterestCard(title, distance)
                    }
                placesModule = if (cards.isEmpty()) {
                    null
                } else {
                    ForYouModule.PlacesOfInterest(
                        age = 0,
                        index = 0,
                        cards = cards,
                        hasLocationPermission = true,
                        isLoading = false
                    )
                }
                recomputeForYouState()
            }.onFailure {
                // Isolate Places failures so other For You modules stay visible (#6683).
                placesModule = null
                recomputeForYouState()
            }
        }
    }

    private fun subscribeGameModule() {
        gameHistorySub?.cancel()
        gameHistorySub = null
        val generation = ++gamesGeneration
        val site = wikiSite
        val supportedGames = getSupportedGames(site.languageCode)
        if (supportedGames.isEmpty()) {
            gameModule = null
            recomputeForYouState()
            return
        }
        val today = WikipediaApp.instance.dateProvider.today()
        gameHistorySub = AppDatabase.instance.dailyGameHistoryDao().findGameHistoryByDateFlow(
            gameName = WikiGames.WHICH_CAME_FIRST.ordinal,
            language = site.languageCode,
            year = today.year,
            month = today.month,
            day = today.day
        ) {
            if (generation != gamesGeneration || site != wikiSite) return@findGameHistoryByDateFlow
            buildGameModule(site, supportedGames, generation)
        }
    }

    private fun buildGameModule(site: WikiSite, supportedGames: List<WikiGames>, generation: Int) {
        val today = WikipediaApp.instance.dateProvider.today()
        val dateString = String.format(java.util.Locale.US, "%04d-%02d-%02d", today.year, today.month, today.day)
        gameModule = ForYouModule.Games(age = 0, index = 0, cards = emptyList(), isLoading = true)
        recomputeForYouState()

        val cards = mutableListOf<ForYouCard>()
        var remaining = supportedGames.size
        supportedGames.forEach { game ->
            when (game) {
                WikiGames.WHICH_CAME_FIRST -> {
                    OnThisDayGameProvider.getGameState(site, today) { result ->
                        if (generation != gamesGeneration || site != wikiSite) return@getGameState
                        result.onSuccess { state ->
                            cards.add(WikiGameCard(WikiGame.OnThisDayGame(state), dateString))
                        }.onFailure {
                            gameModule = null
                            recomputeForYouState()
                            return@getGameState
                        }
                        remaining--
                        if (remaining == 0) {
                            gameModule = ForYouModule.Games(
                                age = 0,
                                index = 0,
                                cards = cards + GamesModulePromptCard(),
                                isLoading = false
                            )
                            recomputeForYouState()
                        }
                    }
                }
            }
        }
    }

    private fun getSupportedGames(languageCode: String): List<WikiGames> =
        WikiGames.values().filter { it.isLangSupported(languageCode) }

    private fun hasLocationPermission(): Boolean =
        WikipediaApp.instance.permissions.hasLocationPermission()

    fun hideForYouCard(card: ForYouCard) {
        SettingsRepository.addHiddenCard(card.hideKey)
    }

    fun restoreForYouCard(card: ForYouCard) {
        SettingsRepository.removeHiddenCard(card.hideKey)
    }

    fun hideModule(moduleKey: String) {
        SettingsRepository.addHiddenModule(moduleKey)
    }

    fun restoreModule(moduleKey: String) {
        SettingsRepository.removeHiddenModule(moduleKey)
    }

    fun cleanup() {
        hiddenModulesSub?.cancel()
        hiddenCardsSub?.cancel()
        locationSub?.cancel()
        permissionSub?.cancel()
        gameHistorySub?.cancel()
    }
}
