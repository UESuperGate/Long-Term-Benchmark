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
import org.wikipedia.page.HistoryEntry
import org.wikipedia.page.PageActivity
import org.wikipedia.page.PageTitle
import org.wikipedia.search.SearchActivity
import org.wikipedia.settings.SettingsFragment
import org.wikipedia.settings.SwitchPreference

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
            "tapSemanticSearchEntryCard" -> {}
            "tapSemanticSearchInfo" -> {}
            "tapSemanticSearchClose" -> {}
            "tapSnackbarAction" -> {
                consumedSnackbarCount = countSnackbars()
                ui.tapSnackbarAction()
            }
            "tapInfoLearnMore" -> {}
            "closeInfoDialog" -> {}
            "retrySemanticSearch" -> {}
            "closeSemanticResults" -> {}
            "tapSemanticResult" -> {}
            "rateSemanticFeedback" -> {}
            "submitSemanticFeedback" -> {}
            "rateFeedbackDialog" -> {}
            "submitFeedbackDialog" -> {}
            "closeFeedbackDialog" -> {}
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
            JSONObject()
                .put("query", vm.searchTerm ?: JSONObject.NULL)
                .put("languageCode", vm.languageCode)
                .put("languageCodes", JSONArray(WikipediaApp.instance.languageState.appLanguageCodes))
                .put("semanticEnabled", false)
                .put("isFirstUse", false)
                .put("entryCard", JSONObject.NULL)
                .put("lexicalResults", lexicalArr)
                .put("noResultsVisible", frag.shouldShowNoResults)
                .put("lexicalError", vm.isError)
                .put("searchIdSemantic", "")
        }
        val pageActivity = activities.top as? PageActivity
        val pageJson = pageActivity?.pageFragment?.let { pf ->
            val cmds = JSONArray(pf.executedJsCommands)
            JSONObject()
                .put("title", pf.title?.prefixedText ?: JSONObject.NULL)
                .put("fragment", pf.title?.fragment ?: JSONObject.NULL)
                .put("isLoading", pf.isLoading)
                .put("sidePanelVisible", pf.sidePanelHandler.isVisible)
                .put("isCabOpen", pageActivity.isCabOpen)
                .put("lastJsCommand", pf.executedJsCommands.lastOrNull() ?: JSONObject.NULL)
                .put("executedJsCommands", cmds)
        }
        val settingsJson = settings?.let {
            JSONObject().put("semanticSearch", JSONObject.NULL)
        }
        return JSONObject()
            .put("activity", activities.top?.activityName ?: JSONObject.NULL)
            .put("search", searchJson ?: JSONObject.NULL)
            .put("dialog", JSONObject.NULL)
            .put("page", pageJson ?: JSONObject.NULL)
            .put("settings", settingsJson ?: JSONObject.NULL)
            .put("activeSnackbar", activeSnackbarJson())
            .put("prefs", JSONObject()
                .put("semanticSearchEnabled", prefValue("semanticSearchEnabled"))
                .put("semanticSearchFirstUse", prefValue("semanticSearchFirstUse"))
                .put("ab_test_semantic-search-phase-2", prefValue("ab_test_semantic-search-phase-2"))
                .put("ab_test_exposure_sent_semantic-search-phase-2", prefValue("ab_test_exposure_sent_semantic-search-phase-2")))
    }

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)
}
