package org.wikipedia.benchmark

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import org.wikipedia.WikipediaApp
import org.wikipedia.benchmark.sdk.EffectLog
import org.wikipedia.benchmark.sdk.FixtureActivities
import org.wikipedia.benchmark.sdk.FixtureClock
import org.wikipedia.benchmark.sdk.FixtureDailyGameHistoryStore
import org.wikipedia.benchmark.sdk.FixtureDateProvider
import org.wikipedia.benchmark.sdk.FixtureDialogs
import org.wikipedia.benchmark.sdk.FixturePermissions
import org.wikipedia.benchmark.sdk.FixturePrefs
import org.wikipedia.benchmark.sdk.FixtureServer
import org.wikipedia.benchmark.sdk.FixtureTestKitchen
import org.wikipedia.benchmark.sdk.FixtureUi
import org.wikipedia.database.AppDatabase
import org.wikipedia.feed.ForYouModule
import org.wikipedia.feed.HomeActivity
import org.wikipedia.feed.HomeTab
import org.wikipedia.feed.model.GamesModulePromptCard
import org.wikipedia.feed.model.PlacesOfInterestCard
import org.wikipedia.feed.model.WikiGameCard
import org.wikipedia.feed.places.PlacesOfInterestArticlesModule
import org.wikipedia.feed.places.PlacesOfInterestLocationPromptModule
import org.wikipedia.feed.wikigames.GamesModule
import org.wikipedia.feed.wikigames.OnThisDayCardGameState
import org.wikipedia.feed.wikigames.WikiGame
import org.wikipedia.games.PlayTypes
import org.wikipedia.games.WikiGames
import org.wikipedia.games.db.DailyGameHistory
import org.wikipedia.settings.Prefs
import org.wikipedia.settings.SavedLocationAndZoom
import org.wikipedia.settings.SettingsRepository
import org.wikipedia.settings.homefeed.FeedConfigurationType
import org.wikipedia.settings.homefeed.ForYouModuleType
import org.wikipedia.settings.homefeed.HomeFeedSettingsActivity

class PlacesGamesFeedOwner(@Suppress("unused") private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()
    private val clock = FixtureClock()
    private lateinit var prefs: FixturePrefs
    private lateinit var server: FixtureServer
    private lateinit var permissions: FixturePermissions
    private lateinit var gameHistoryStore: FixtureDailyGameHistoryStore
    private lateinit var dateProvider: FixtureDateProvider
    private lateinit var dialogs: FixtureDialogs
    private lateinit var activities: FixtureActivities
    private lateinit var ui: FixtureUi
    private var homeActivity: HomeActivity? = null
    private var settingsActivity: HomeFeedSettingsActivity? = null
    private var mounted: Boolean = false
    private var consumedSnackbarCount: Int = 0

    fun mount(given: JSONObject) {
        trace += "PlacesGamesFeedOwner.mount"
        prefs = FixturePrefs(given)
        server = FixtureServer(given, log, clock)
        permissions = FixturePermissions(given)
        gameHistoryStore = FixtureDailyGameHistoryStore(given)
        dateProvider = FixtureDateProvider(given)
        dialogs = FixtureDialogs()
        activities = FixtureActivities(log)
        ui = FixtureUi(log)
        homeActivity = null
        settingsActivity = null

        val lang = given.optString("language", "en")
        val langsJson = given.optJSONArray("languages")
        val langs = if (langsJson != null) (0 until langsJson.length()).map { langsJson.getString(it) } else listOf(lang)
        val country = given.optString("localeCountry", "FR")

        val dbObj = given.optJSONObject("db") ?: JSONObject()
        val topicsArr = dbObj.optJSONArray("topicInterests")
        val topics = if (topicsArr != null) {
            (0 until topicsArr.length()).map {
                val obj = topicsArr.getJSONObject(it)
                obj.getString("topicId") to obj.optString("title", obj.getString("topicId"))
            }
        } else {
            emptyList()
        }

        val prefsObj = given.optJSONObject("prefs") ?: JSONObject()
        if (prefsObj.has("placesLastLocation") && !prefsObj.isNull("placesLastLocation")) {
            val loc = prefsObj.getJSONObject("placesLastLocation")
            val encoded = JSONObject()
                .put("latitude", loc.getDouble("latitude"))
                .put("longitude", loc.getDouble("longitude"))
                .put("zoom", loc.optDouble("zoom", 13.0))
                .toString()
            prefs.setString("placesLastLocation", encoded)
        }
        if (prefsObj.has("hiddenModules") && !prefsObj.isNull("hiddenModules")) {
            val arr = prefsObj.getJSONArray("hiddenModules")
            prefs.setStringSet("hiddenModules", (0 until arr.length()).map { arr.getString(it) }.toSet())
        }
        if (prefsObj.has("hiddenCards") && !prefsObj.isNull("hiddenCards")) {
            val arr = prefsObj.getJSONArray("hiddenCards")
            prefs.setStringSet("hiddenCards", (0 until arr.length()).map { arr.getString(it) }.toSet())
        }
        if (prefsObj.has("otdGameQuestionsPerDay")) {
            prefs.setInt("otdGameQuestionsPerDay", prefsObj.getInt("otdGameQuestionsPerDay"))
        }

        WikipediaApp.instance = WikipediaApp(
            languageCode = lang,
            languageCodes = langs,
            localeCountry = country,
            mainScheduler = clock,
            service = server,
            prefsIo = prefs,
            permissions = permissions,
            dailyGameHistoryStore = gameHistoryStore,
            dateProvider = dateProvider,
            testKitchenClient = FixtureTestKitchen(log),
            activities = activities,
            dialogs = dialogs,
            ui = ui,
            topicInterests = topics
        )

        if (given.optBoolean("openFeed", true)) {
            openHomeActivity()
            clock.runUntilIdle()
        }
        log.clear()
        consumedSnackbarCount = 0
        mounted = true
    }

    private fun openHomeActivity() {
        val activity = HomeActivity()
        homeActivity = activity
        activities.launch(activity)
        activity.onCreate()
    }

    private fun placesModule(): ForYouModule.PlacesOfInterest? =
        homeActivity?.homeFragment?.viewModel?.forYouState?.modules
            ?.filterIsInstance<ForYouModule.PlacesOfInterest>()
            ?.firstOrNull()

    private fun gamesModule(): ForYouModule.Games? =
        homeActivity?.homeFragment?.viewModel?.forYouState?.modules
            ?.filterIsInstance<ForYouModule.Games>()
            ?.firstOrNull()

    fun dispatch(event: JSONObject) {
        val name = event.getString("name")
        trace += "PlacesGamesFeedOwner.$name"
        when (name) {
            "feedSequence" -> {
                val steps = event.getJSONArray("steps")
                for (i in 0 until steps.length()) {
                    dispatch(steps.getJSONObject(i))
                }
                return
            }
            "openFeed" -> {
                if (homeActivity == null) {
                    openHomeActivity()
                } else {
                    activities.popToRoot()
                }
            }
            "selectTab" -> homeActivity?.homeFragment?.viewModel?.selectTab(HomeTab.valueOf(event.getString("tab")))
            "selectFeedLanguage" -> homeActivity?.homeFragment?.selectLanguage(event.getString("language"))
            "refreshForYou" -> homeActivity?.homeFragment?.viewModel?.refreshForYouContent()
            "grantLocationPermission" -> permissions.setLocationPermission(event.getBoolean("granted"))
            "updateLocation" -> {
                Prefs.placesLastLocationAndZoomLevel = SavedLocationAndZoom(
                    latitude = event.getDouble("latitude"),
                    longitude = event.getDouble("longitude"),
                    zoom = event.optDouble("zoom", 13.0).toFloat()
                )
            }
            "clearLocation" -> Prefs.placesLastLocationAndZoomLevel = null
            "tapPlacesPromptCta" -> homeActivity?.homeFragment?.onPlacesTeaserClick()
            "tapPlacesCard" -> {
                val idx = event.getInt("index")
                val card = placesModule()?.cards?.getOrNull(idx) as? PlacesOfInterestCard
                if (card != null) {
                    homeActivity?.homeFragment?.onPageClick(card, PlacesOfInterestArticlesModule.historyEntry(card))
                }
            }
            "hidePlacesCard" -> {
                val idx = event.getInt("index")
                val card = placesModule()?.cards?.getOrNull(idx) as? PlacesOfInterestCard
                if (card != null) {
                    homeActivity?.homeFragment?.onHideForYouCard(card)
                }
            }
            "tapGameEventCard" -> {
                val cardIdx = event.optInt("cardIndex", 0)
                val eventIdx = event.optInt("eventIndex", 0)
                val card = gamesModule()?.cards?.getOrNull(cardIdx) as? WikiGameCard
                if (card != null) {
                    GamesModule.clickGameEventCard(card, eventIdx) { game ->
                        homeActivity?.homeFragment?.onGameActionClick(game)
                    }
                }
            }
            "tapGameActionButton" -> {
                val cardIdx = event.optInt("cardIndex", 0)
                val card = gamesModule()?.cards?.getOrNull(cardIdx) as? WikiGameCard
                if (card != null) {
                    GamesModule.clickActionButton(card) { game ->
                        homeActivity?.homeFragment?.onGameActionClick(game)
                    }
                }
            }
            "tapGamesHubPrompt" -> {
                val promptCard = gamesModule()?.cards?.filterIsInstance<GamesModulePromptCard>()?.firstOrNull()
                if (promptCard != null) {
                    GamesModule.clickPromptButton(promptCard) {
                        homeActivity?.homeFragment?.onGoToGamesHubClick()
                    }
                }
            }
            "hideGameCard" -> {
                val idx = event.optInt("index", 0)
                val card = gamesModule()?.cards?.getOrNull(idx) as? WikiGameCard
                if (card != null) {
                    homeActivity?.homeFragment?.onHideForYouCard(card)
                }
            }
            "recordGameProgress" -> {
                val today = dateProvider.today()
                val lang = event.optString("language", homeActivity?.homeFragment?.viewModel?.wikiSite?.languageCode ?: "en")
                AppDatabase.instance.dailyGameHistoryDao().upsert(
                    DailyGameHistory(
                        gameName = WikiGames.WHICH_CAME_FIRST.ordinal,
                        language = lang,
                        year = today.year,
                        month = today.month,
                        day = today.day,
                        score = event.optInt("score", 0),
                        playType = event.optInt("playType", PlayTypes.PLAYED_ON_SAME_DAY.ordinal),
                        gameData = if (event.has("gameData") && !event.isNull("gameData")) event.getString("gameData") else null,
                        status = event.optInt("status", DailyGameHistory.GAME_IN_PROGRESS),
                        currentQuestionIndex = event.optInt("currentQuestionIndex", 0)
                    )
                )
            }
            "hideModule" -> homeActivity?.homeFragment?.onHideModule(event.getString("moduleKey"))
            "tapSnackbarAction" -> {
                consumedSnackbarCount = countSnackbars()
                ui.tapSnackbarAction()
            }
            "openForYouModulesSettings" -> {
                val settings = HomeFeedSettingsActivity()
                settings.openForYouModules()
                settingsActivity = settings
                activities.startHostedActivity(settings)
            }
            "openFeedConfiguration" -> settingsActivity?.openFeedConfiguration()
            "toggleForYouModule" -> settingsActivity?.toggleModule(event.getString("moduleKey"), event.getBoolean("visible"))
            "confirmAllModulesOff" -> settingsActivity?.confirmAllOff()
            "cancelAllModulesOff" -> settingsActivity?.cancelAllOff()
            "tapFeedConfigLocation" -> {
                settingsActivity?.feedConfigurationScreen?.items
                    ?.firstOrNull { it.type == FeedConfigurationType.LOCATION }
                    ?.let { settingsActivity?.feedConfigurationScreen?.clickItem(it.type) }
            }
            "returnToFeed" -> {
                settingsActivity = null
                activities.popToRoot()
            }
            "recreateFeed" -> {
                settingsActivity = null
                activities.popToRoot()
                homeActivity?.onDestroy()
                homeActivity = null
                openHomeActivity()
            }
            "serverRespond" -> server.respond(event.getString("api"))
            "clockAdvance" -> clock.advance(event.getLong("ms"))
            else -> throw IllegalArgumentException("Unsupported feed event: $name")
        }
        clock.runUntilIdle()
    }

    fun snapshot(): JSONObject {
        val extras = activities.lastLaunchedExtras?.let { map ->
            JSONObject().apply { map.forEach { (k, v) -> put(k, v ?: JSONObject.NULL) } }
        }
        val vm = homeActivity?.homeFragment?.viewModel
        val state = vm?.forYouState
        val moduleKeysArr = JSONArray()
        state?.modules?.forEach { moduleKeysArr.put(it.moduleKey()) }

        val placesMod = placesModule()
        val placesJson: Any = placesMod?.let { mod ->
            val mode = when {
                mod.isLoading -> "loading"
                !mod.hasLocationPermission -> "location_prompt"
                else -> "cards"
            }
            val promptObj: Any = if (mode == "location_prompt") {
                JSONObject()
                    .put("title", PlacesOfInterestLocationPromptModule.TITLE)
                    .put("buttonText", PlacesOfInterestLocationPromptModule.BUTTON_TEXT)
            } else {
                JSONObject.NULL
            }
            val cardsArr = JSONArray()
            mod.cards.filterIsInstance<PlacesOfInterestCard>().forEach { card ->
                cardsArr.put(
                    JSONObject()
                        .put("title", card.title.text)
                        .put("displayText", card.title.displayText)
                        .put("distance", card.distance)
                        .put("footerText", PlacesOfInterestArticlesModule.footerText(card))
                        .put("languageCode", card.title.wikiSite.languageCode)
                )
            }
            JSONObject()
                .put("isLoading", mod.isLoading)
                .put("hasLocationPermission", mod.hasLocationPermission)
                .put("mode", mode)
                .put("promptCard", promptObj)
                .put("cards", cardsArr)
        } ?: JSONObject.NULL

        val gamesMod = gamesModule()
        val gamesJson: Any = gamesMod?.let { mod ->
            val cardsArr = JSONArray()
            mod.cards.forEach { card ->
                when (card) {
                    is WikiGameCard -> {
                        when (val g = card.wikiGame) {
                            is WikiGame.OnThisDayGame -> {
                                val st = g.state
                                val obj = JSONObject()
                                    .put("type", "wikiGame")
                                    .put("game", g.game.name)
                                    .put("date", card.date)
                                    .put("langCode", st.langCode)
                                    .put("gameState", GamesModule.stateKey(st))
                                    .put("buttonText", GamesModule.buttonText(st))
                                    .put("event1", JSONObject().put("text", st.event1.text).put("year", st.event1.year))
                                    .put("event2", JSONObject().put("text", st.event2.text).put("year", st.event2.year))
                                when (st) {
                                    is OnThisDayCardGameState.InProgress -> {
                                        obj.put("currentQuestion", st.currentQuestion)
                                    }
                                    is OnThisDayCardGameState.Completed -> {
                                        obj.put("score", st.score)
                                        obj.put("totalQuestions", st.totalQuestions)
                                        obj.put("currentStreak", st.currentStreak)
                                    }
                                    is OnThisDayCardGameState.Preview -> Unit
                                }
                                cardsArr.put(obj)
                            }
                        }
                    }
                    is GamesModulePromptCard -> {
                        cardsArr.put(
                            JSONObject()
                                .put("type", "gamesPrompt")
                                .put("title", GamesModule.PROMPT_TITLE)
                                .put("buttonText", GamesModule.PROMPT_BUTTON_TEXT)
                        )
                    }
                }
            }
            JSONObject()
                .put("isLoading", mod.isLoading)
                .put("cards", cardsArr)
        } ?: JSONObject.NULL

        val forYouJson = JSONObject()
            .put("isInitialLoading", state?.isInitialLoading ?: false)
            .put("error", state?.error ?: JSONObject.NULL)
            .put("emptyState", state?.emptyState?.name ?: JSONObject.NULL)
            .put("moduleKeys", moduleKeysArr)
            .put("placesModule", placesJson)
            .put("gamesModule", gamesJson)

        val settingsJson: Any = settingsActivity?.let { s ->
            val avail = JSONArray()
            ForYouModuleType.values().forEach { avail.put(it.key) }
            val hidden = s.viewModel.hiddenModules
            val visible = JSONArray()
            val hiddenArr = JSONArray()
            ForYouModuleType.values().forEach {
                if (hidden.contains(it.key)) hiddenArr.put(it.key) else visible.put(it.key)
            }
            val cfgArr = JSONArray()
            s.feedConfigurationScreen.items.forEach { cfgArr.put(it.type.name) }
            JSONObject()
                .put("screen", s.currentScreen)
                .put("availableModuleKeys", avail)
                .put("visibleModuleKeys", visible)
                .put("hiddenModuleKeys", hiddenArr)
                .put("allOffDialogVisible", s.showAllOffDialog)
                .put("feedConfigTypes", cfgArr)
        } ?: JSONObject.NULL

        val loc = Prefs.placesLastLocationAndZoomLevel?.let {
            JSONObject()
                .put("latitude", it.latitude)
                .put("longitude", it.longitude)
                .put("zoom", it.zoom.toDouble())
        } ?: JSONObject.NULL

        val hiddenModulesArr = JSONArray()
        SettingsRepository.currentHiddenModules.forEach { hiddenModulesArr.put(it) }
        val hiddenCardsArr = JSONArray()
        SettingsRepository.currentHiddenCards.sorted().forEach { hiddenCardsArr.put(it) }

        val prefsJson = JSONObject()
            .put("homeLanguageCode", Prefs.homeLanguageCode)
            .put("placesLastLocation", loc)
            .put("hiddenModules", hiddenModulesArr)
            .put("hiddenCards", hiddenCardsArr)

        return JSONObject()
            .put("activity", activities.currentActivityName ?: JSONObject.NULL)
            .put("lastLaunchedExtras", extras ?: JSONObject.NULL)
            .put("selectedTab", vm?.selectedTab?.name ?: "FOR_YOU")
            .put("wikiSiteLanguage", vm?.wikiSite?.languageCode ?: Prefs.homeLanguageCode)
            .put("forYou", forYouJson)
            .put("settings", settingsJson)
            .put("prefs", prefsJson)
    }

    fun effects(): JSONArray = log.rows
    fun invokedMethods(): JSONArray = JSONArray(trace)

    private fun countSnackbars(): Int {
        var count = 0
        for (i in 0 until log.rows.length()) {
            val row = log.rows.optJSONObject(i)
            if (row?.optString("name") == "snackbar") count++
        }
        return count
    }

    fun uiFeedLanguages(): List<String> =
        if (!mounted) emptyList() else WikipediaApp.instance.languageState.appLanguageCodes

    fun uiActiveSnackbar(): JSONObject? {
        if (!mounted) return null
        var count = 0
        var latest: JSONObject? = null
        for (i in 0 until log.rows.length()) {
            val row = log.rows.optJSONObject(i) ?: continue
            if (row.optString("name") == "snackbar") {
                count++
                latest = row
            }
        }
        if (count <= consumedSnackbarCount || latest == null) return null
        return JSONObject()
            .put("message", latest.optString("message", ""))
            .put("actionLabel", if (latest.isNull("actionLabel")) "" else latest.optString("actionLabel", ""))
    }
}
