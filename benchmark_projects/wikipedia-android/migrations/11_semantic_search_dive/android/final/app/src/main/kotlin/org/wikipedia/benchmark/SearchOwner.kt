/*
 * Owner of the search and semantic deep-dive entry points: the production entry point that sets up WikipediaApp
 * over the platform leaves, delivers user and system events to SearchActivity, PageActivity and SettingsFragment,
 * and exposes the observation surface described in the integration contract.
 */
package org.wikipedia.benchmark

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import org.wikipedia.Constants
import org.wikipedia.WikipediaApp
import org.wikipedia.benchmark.sdk.EffectLog
import org.wikipedia.benchmark.sdk.FixtureActivities
import org.wikipedia.benchmark.sdk.FixtureClock
import org.wikipedia.benchmark.sdk.FixtureDialogs
import org.wikipedia.benchmark.sdk.FixturePrefs
import org.wikipedia.benchmark.sdk.FixtureRemoteConfig
import org.wikipedia.benchmark.sdk.FixtureServer
import org.wikipedia.benchmark.sdk.FixtureTestKitchen
import org.wikipedia.benchmark.sdk.FixtureUi
import org.wikipedia.main.MainActivity
import org.wikipedia.page.ExclusiveBottomSheetPresenter
import org.wikipedia.page.HistoryEntry
import org.wikipedia.page.PageActivity
import org.wikipedia.page.PageTitle
import org.wikipedia.search.SearchActivity
import org.wikipedia.search.semantic.SemanticSearchFeedbackDialog
import org.wikipedia.search.semantic.SemanticSearchInfoDialog
import org.wikipedia.search.semantic.SemanticSearchResultsDialog
import org.wikipedia.settings.PreferenceKeys
import org.wikipedia.settings.SettingsFragment
import org.wikipedia.settings.SwitchPreference
import org.wikipedia.util.UiState

class SearchOwner(@Suppress("unused") private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()
    private val clock = FixtureClock()
    private lateinit var prefs: FixturePrefs
    private lateinit var server: FixtureServer
    private lateinit var dialogs: FixtureDialogs
    private lateinit var activities: FixtureActivities
    private lateinit var ui: FixtureUi
    private lateinit var mainActivity: MainActivity
    private var searchActivity: SearchActivity? = null
    private var settings: SettingsFragment? = null
    private var consumedSnackbarCount = 0

    fun mount(given: JSONObject) {
        trace += "SearchOwner.mount"
        consumedSnackbarCount = 0
        prefs = FixturePrefs(given)
        server = FixtureServer(given, log, clock)
        dialogs = FixtureDialogs()
        activities = FixtureActivities(log)
        ui = FixtureUi(log)
        val lang = given.optString("language", "en")
        val langsJson = given.optJSONArray("languages")
        val langs = if (langsJson != null) (0 until langsJson.length()).map { langsJson.getString(it) } else listOf(lang)
        WikipediaApp.instance = WikipediaApp(
            appInstallID = given.optString("appInstallId", "00000000-0000-0000-0000-000000000000"),
            languageCode = lang,
            languageCodes = langs,
            mainScheduler = clock,
            service = server,
            prefsIo = prefs,
            remoteConfigStore = FixtureRemoteConfig(given),
            testKitchenClient = FixtureTestKitchen(log),
            activities = activities,
            dialogs = dialogs,
            ui = ui
        )
        mainActivity = MainActivity()
        activities.launch(mainActivity)
        if (given.optBoolean("openSearch", false)) {
            val source = Constants.InvokeSource.fromValue(if (given.has("invokeSource")) given.getString("invokeSource") else null)
            val query = if (given.has("query") && !given.isNull("query")) given.getString("query") else null
            openSearchActivity(source, query, emitStart = false)
            clock.runUntilIdle()
        }
        log.clear()
    }

    private fun openSearchActivity(source: Constants.InvokeSource, query: String?, emitStart: Boolean) {
        val activity = SearchActivity(source, query)
        searchActivity = activity
        if (emitStart) {
            activities.startHostedActivity(activity, mapOf(Constants.INTENT_EXTRA_INVOKE_SOURCE to source.value))
        } else {
            activities.launch(activity)
        }
        activity.onCreate()
    }

    private fun resultsDialog() = ExclusiveBottomSheetPresenter.getCurrentBottomSheet(activities.top) as? SemanticSearchResultsDialog
    private fun infoDialog() = ExclusiveBottomSheetPresenter.getCurrentBottomSheet(activities.top) as? SemanticSearchInfoDialog
    private fun feedbackDialog() = ExclusiveBottomSheetPresenter.getCurrentBottomSheet(activities.top) as? SemanticSearchFeedbackDialog

    fun dispatch(event: JSONObject) {
        val name = event.getString("name")
        trace += "SearchOwner.$name"
        when (name) {
            "searchSequence" -> {
                val steps = event.getJSONArray("steps")
                for (i in 0 until steps.length()) {
                    dispatch(steps.getJSONObject(i))
                }
                return
            }
            "openSearch" -> {
                val source = Constants.InvokeSource.fromValue(if (event.has("invokeSource")) event.getString("invokeSource") else null)
                val query = if (event.has("query") && !event.isNull("query")) event.getString("query") else null
                openSearchActivity(source, query, emitStart = true)
            }
            "openSettings" -> settings = SettingsFragment().also {
                it.onCreate()
                it.onResume()
            }
            "togglePreference" -> {
                val pref = settings?.findPreference(event.getString("key"))
                if (pref is SwitchPreference && pref.isVisible) {
                    pref.setCheckedValue(event.getBoolean("value"))
                }
            }
            "typeQuery" -> searchActivity?.searchFragment?.onQueryTextChange(event.getString("query"))
            "tapRecentSearch" -> searchActivity?.searchFragment?.recentSearchesFragment?.onItemClick(event.getString("query"))
            "selectSearchLanguage" -> searchActivity?.searchFragment?.onLanguageTabSelected(event.getString("language"))
            "tapLexicalResult" -> searchActivity?.searchFragment?.searchResultsFragment?.clickResult(event.getInt("index"))
            "tapSemanticSearchEntryCard" -> searchActivity?.searchFragment?.searchResultsFragment?.clickSemanticSearchEntryCard()
            "tapSemanticSearchInfo" -> searchActivity?.searchFragment?.searchResultsFragment?.clickSemanticSearchInfo()
            "tapSemanticSearchClose" -> searchActivity?.searchFragment?.searchResultsFragment?.clickSemanticSearchClose()
            "tapSnackbarAction" -> {
                consumedSnackbarCount = countSnackbars()
                ui.tapSnackbarAction()
            }
            "tapInfoLearnMore" -> infoDialog()?.clickLearnMore()
            "closeInfoDialog" -> infoDialog()?.clickClose()
            "retrySemanticSearch" -> resultsDialog()?.clickRetry()
            "closeSemanticResults" -> resultsDialog()?.clickClose()
            "tapSemanticResult" -> resultsDialog()?.clickResult(event.getInt("index"))
            "rateSemanticFeedback" -> resultsDialog()?.selectFeedbackRating(event.getBoolean("isPositive"))
            "submitSemanticFeedback" -> resultsDialog()?.submitFeedback(event.getString("text"))
            "rateFeedbackDialog" -> feedbackDialog()?.selectRating(event.getBoolean("isPositive"))
            "submitFeedbackDialog" -> feedbackDialog()?.clickSubmit(event.getString("text"))
            "closeFeedbackDialog" -> feedbackDialog()?.clickClose()
            "openPage" -> {
                val pageActivity = activities.top as? PageActivity
                if (pageActivity != null) {
                    val title = PageTitle(event.getString("title"), WikipediaApp.instance.wikiSite).apply {
                        fragment = if (event.has("fragment") && !event.isNull("fragment")) event.getString("fragment") else null
                    }
                    pageActivity.loadPage(title, HistoryEntry(title, HistoryEntry.SOURCE_INTERNAL_LINK))
                }
            }
            "openSidePanel" -> (activities.top as? PageActivity)?.pageFragment?.sidePanelHandler?.isVisible = true
            "closeSidePanel" -> (activities.top as? PageActivity)?.pageFragment?.sidePanelHandler?.isVisible = false
            "openTextSelection" -> (activities.top as? PageActivity)?.isCabOpen = true
            "closeTextSelection" -> (activities.top as? PageActivity)?.isCabOpen = false
            "backgroundApp" -> activities.pauseTop()
            "resumeApp" -> activities.resumeTop()
            "pressBack" -> activities.top?.onBackPressed()
            "serverRespond" -> server.respond(event.getString("api"))
            "clockAdvance" -> clock.advance(event.getLong("ms"))
            else -> throw IllegalArgumentException("Unsupported search event: $name")
        }
        clock.runUntilIdle()
    }

    private fun countSnackbars(): Int {
        var count = 0
        for (i in 0 until log.rows.length()) {
            if (log.rows.getJSONObject(i).optString("name") == "snackbar") count++
        }
        return count
    }

    private fun activeSnackbarJson(): Any {
        var count = 0
        var latest: JSONObject? = null
        for (i in 0 until log.rows.length()) {
            val row = log.rows.getJSONObject(i)
            if (row.optString("name") == "snackbar") {
                count++
                latest = row
            }
        }
        if (count <= consumedSnackbarCount || latest == null) return JSONObject.NULL
        return JSONObject()
            .put("message", latest.opt("message") ?: JSONObject.NULL)
            .put("actionLabel", latest.opt("actionLabel") ?: JSONObject.NULL)
    }

    private fun prefValue(key: String): Any = if (prefs.values.has(key)) prefs.values.get(key) else JSONObject.NULL

    fun snapshot(): JSONObject {
        val searchFrag = searchActivity?.searchFragment?.searchResultsFragment
        val searchJson = searchFrag?.let { frag ->
            val vm = frag.viewModel
            val lexicalArr = JSONArray()
            vm.lexicalResults.forEach { res ->
                lexicalArr.put(JSONObject().put("title", res.pageTitle.prefixedText).put("type", res.type.name))
            }
            val entryCard = if (frag.shouldShowSemanticSearchEntryPoint) {
                JSONObject()
                    .put("searchTerm", vm.searchTerm ?: JSONObject.NULL)
                    .put("isFirstUse", vm.isSemanticSearchFirstUse)
                    .put("betaLabel", "semantic_search_beta_label")
            } else JSONObject.NULL
            JSONObject()
                .put("query", vm.searchTerm ?: JSONObject.NULL)
                .put("languageCode", vm.languageCode)
                .put("languageCodes", JSONArray(WikipediaApp.instance.languageState.appLanguageCodes))
                .put("semanticEnabled", frag.isSemanticSearchEffective)
                .put("isFirstUse", vm.isSemanticSearchFirstUse)
                .put("entryCard", entryCard)
                .put("lexicalResults", lexicalArr)
                .put("noResultsVisible", frag.shouldShowNoResults)
                .put("lexicalError", vm.isError)
                .put("searchIdSemantic", vm.lastXSearchIdSemantic)
        }
        val dialogJson: Any = when (val shown = ExclusiveBottomSheetPresenter.getCurrentBottomSheet(activities.top)) {
            is SemanticSearchResultsDialog -> {
                val vm = shown.viewModel
                val state = vm.semanticSearchResultsState
                val status = when (state) {
                    is UiState.Loading -> "loading"
                    is UiState.Error -> "error"
                    is UiState.Success -> if (state.data.isEmpty()) "empty" else "success"
                }
                val resultsArr = JSONArray()
                if (state is UiState.Success) {
                    state.data.forEach { r ->
                        resultsArr.put(
                            JSONObject()
                                .put("title", r.pageTitle.prefixedText)
                                .put("sectionTitle", r.sectionTitle ?: JSONObject.NULL)
                                .put("snippet", r.snippet ?: JSONObject.NULL)
                                .put("editCounts", r.editCounts ?: JSONObject.NULL)
                                .put("referenceCounts", r.referenceCounts ?: JSONObject.NULL)
                                .put("lastUpdated", r.lastUpdated ?: JSONObject.NULL)
                        )
                    }
                }
                JSONObject()
                    .put("type", "semanticResults")
                    .put("languageCode", vm.languageCode)
                    .put("layoutDirection", shown.layoutDirection)
                    .put("quotationMark", shown.quotationMark)
                    .put("showLastUpdatedTime", shown.showLastUpdatedTime)
                    .put("status", status)
                    .put("searchIdSemantic", vm.lastXSearchIdSemantic)
                    .put("results", resultsArr)
                    .put(
                        "feedback",
                        JSONObject()
                            .put("isVisible", vm.feedbackState.isVisible)
                            .put("isPositive", vm.feedbackState.isPositive ?: JSONObject.NULL)
                    )
            }
            is SemanticSearchInfoDialog -> JSONObject()
                .put("type", "semanticInfo")
                .put("languageCode", shown.languageCode)
                .put("layoutDirection", shown.layoutDirection)
                .put("sampleTitle", shown.sampleTitle)
                .put("quotationMark", shown.quotationMark)
                .put("showLastUpdatedTime", shown.showLastUpdatedTime)
            is SemanticSearchFeedbackDialog -> JSONObject()
                .put("type", "semanticFeedback")
                .put("languageCode", shown.viewModel.languageCode)
                .put("searchIdSemantic", shown.viewModel.searchIdSemantic)
                .put("selectedRating", shown.viewModel.selectedRating ?: JSONObject.NULL)
            else -> JSONObject.NULL
        }
        val pageActivity = activities.top as? PageActivity
        val pageJson = pageActivity?.pageFragment?.let { pf ->
            JSONObject()
                .put("title", pf.title?.prefixedText ?: JSONObject.NULL)
                .put("fragment", pf.title?.fragment ?: JSONObject.NULL)
                .put("isLoading", pf.isLoading)
                .put("sidePanelVisible", pf.sidePanelHandler.isVisible)
                .put("isCabOpen", pageActivity.isCabOpen)
                .put("lastJsCommand", pf.executedJsCommands.lastOrNull() ?: JSONObject.NULL)
                .put("executedJsCommands", JSONArray(pf.executedJsCommands))
        }
        val settingsJson = settings?.let { s ->
            val cat = s.findPreference(PreferenceKeys.SEMANTIC_SEARCH_SETTINGS_CATEGORY)
            val enabled = s.findPreference(PreferenceKeys.SEMANTIC_SEARCH_ENABLED)
            val semJson = if (cat != null && cat.isVisible && enabled != null) {
                JSONObject().put("visible", true).put("enabled", enabled.isChecked)
            } else JSONObject.NULL
            JSONObject().put("semanticSearch", semJson)
        }
        return JSONObject()
            .put("activity", activities.top?.activityName ?: JSONObject.NULL)
            .put("search", searchJson ?: JSONObject.NULL)
            .put("dialog", dialogJson)
            .put("page", pageJson ?: JSONObject.NULL)
            .put("settings", settingsJson ?: JSONObject.NULL)
            .put("activeSnackbar", activeSnackbarJson())
            .put(
                "prefs",
                JSONObject()
                    .put("semanticSearchEnabled", prefValue("semanticSearchEnabled"))
                    .put("semanticSearchFirstUse", prefValue("semanticSearchFirstUse"))
                    .put("ab_test_semantic-search-phase-2", prefValue("ab_test_semantic-search-phase-2"))
                    .put("ab_test_exposure_sent_semantic-search-phase-2", prefValue("ab_test_exposure_sent_semantic-search-phase-2"))
            )
    }

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)
}
