/*
 * Owner of the article-editing entry points: the production entry point that sets up WikipediaApp over the platform
 * leaves, delivers the user's and the system's events to the page, edit and settings screens, and is the public
 * observation surface described in the integration contract.
 */
package org.wikipedia.benchmark

import android.content.Context
import android.content.Intent
import android.net.Uri
import org.json.JSONArray
import org.json.JSONObject
import org.wikipedia.AppManifest
import org.wikipedia.WikipediaApp
import org.wikipedia.benchmark.sdk.EffectLog
import org.wikipedia.benchmark.sdk.FixtureAccount
import org.wikipedia.benchmark.sdk.FixtureActivities
import org.wikipedia.benchmark.sdk.FixtureClock
import org.wikipedia.benchmark.sdk.FixtureDialogs
import org.wikipedia.benchmark.sdk.FixtureEventPlatform
import org.wikipedia.benchmark.sdk.FixturePrefs
import org.wikipedia.benchmark.sdk.FixtureRemoteConfig
import org.wikipedia.benchmark.sdk.FixtureServer
import org.wikipedia.benchmark.sdk.FixtureTestKitchen
import org.wikipedia.benchmark.sdk.FixtureUi
import org.wikipedia.edit.EDITOR_CHOICE_SOURCE
import org.wikipedia.edit.EDITOR_CHOICE_VE
import org.wikipedia.edit.EditHandler
import org.wikipedia.edit.EditSectionActivity
import org.wikipedia.edit.EditorChoiceContent
import org.wikipedia.main.MainActivity
import org.wikipedia.page.HistoryEntry
import org.wikipedia.page.PageActivity
import org.wikipedia.page.PageTitle
import org.wikipedia.page.TabPosition
import org.wikipedia.settings.SettingsFragment
import org.wikipedia.views.AlertDialog
import org.wikipedia.views.PopupMenu

class EditingOwner(@Suppress("unused") private val context: Context) {
    private val log = EffectLog()
    private val trace = mutableListOf<String>()
    private val clock = FixtureClock()
    private lateinit var prefs: FixturePrefs
    private lateinit var server: FixtureServer
    private lateinit var dialogs: FixtureDialogs
    private lateinit var activities: FixtureActivities
    private lateinit var mainActivity: MainActivity
    private lateinit var pageActivity: PageActivity
    private var settings: SettingsFragment? = null

    fun mount(given: JSONObject) {
        trace += "EditingOwner.mount"
        val account = FixtureAccount(given)
        prefs = FixturePrefs(given)
        server = FixtureServer(given, log, clock, account)
        dialogs = FixtureDialogs()
        activities = FixtureActivities(log)
        WikipediaApp.instance = WikipediaApp(
            appInstallID = given.optString("appInstallId", "00000000-0000-0000-0000-000000000000"),
            languageCode = given.optString("language", "en"),
            mainScheduler = clock,
            service = server,
            prefsIo = prefs,
            remoteConfigStore = FixtureRemoteConfig(given),
            testKitchenClient = FixtureTestKitchen(log),
            eventPlatformClient = FixtureEventPlatform(log),
            account = account,
            activities = activities,
            dialogs = dialogs,
            ui = FixtureUi(log)
        )
        mainActivity = MainActivity()
        pageActivity = PageActivity()
        activities.launch(mainActivity)
        activities.launch(pageActivity)
        if (given.has("openPage")) {
            val title = PageTitle(given.getString("openPage"), WikipediaApp.instance.wikiSite)
            pageActivity.loadPage(title, HistoryEntry(title, HistoryEntry.SOURCE_INTERNAL_LINK), TabPosition.CURRENT_TAB)
            clock.runUntilIdle()
        }
        log.clear()
    }

    private fun popup() = dialogs.shown as? PopupMenu ?: error("no popup menu is shown")
    private fun alert() = dialogs.shown as? AlertDialog ?: error("no alert dialog is shown")
    private fun editorChoice() = dialogs.shown as? EditorChoiceContent ?: error("no editor choice dialog is shown")
    private fun editor() = activities.top as? EditSectionActivity ?: error("the source editor is not open")

    fun dispatch(event: JSONObject) {
        val name = event.getString("name")
        trace += "EditingOwner.$name"
        when (name) {
            "openPage" -> {
                val title = PageTitle(event.getString("title"), WikipediaApp.instance.wikiSite)
                pageActivity.loadPage(title, HistoryEntry(title, HistoryEntry.SOURCE_INTERNAL_LINK), TabPosition.CURRENT_TAB)
            }
            "tapEditPencil" -> pageActivity.pageFragment.onBridgeMessage(EditHandler.TYPE_EDIT_SECTION,
                JSONObject().put("sectionId", event.getInt("sectionId")))
            "tapEditArticle" -> pageActivity.pageFragment.editArticle()
            "chooseEditMenuItem" -> popup().clickItem(when (event.getString("item")) {
                "editDescription" -> EditHandler.MENU_EDIT_DESCRIPTION
                "editLeadSection" -> EditHandler.MENU_EDIT_LEAD_SECTION
                else -> error("unknown menu item")
            })
            "dismissEditMenu" -> popup().dismiss()
            "selectEditor" -> editorChoice().selectEditor(if (event.getString("editor") == "visual") EDITOR_CHOICE_VE else EDITOR_CHOICE_SOURCE)
            "toggleDontShowAgain" -> editorChoice().toggleDontShowAgain()
            "confirmEditorChoice" -> editorChoice().clickConfirm()
            "cancelEditorChoice" -> editorChoice().clickCancel()
            "openLink" -> {
                val uri = Uri.parse(event.getString("uri"))
                val intent = Intent(Intent.ACTION_VIEW, uri)
                when (AppManifest.activityForViewIntent(uri)) {
                    AppManifest.MAIN_ACTIVITY -> mainActivity.onNewIntent(intent)
                    else -> pageActivity.onNewIntent(intent)
                }
            }
            "openSettings" -> settings = SettingsFragment().also {
                it.onCreate()
                it.onResume()
            }
            "tapPreference" -> settings?.findPreference(event.getString("key"))?.takeIf { it.isVisible }?.performClick()
            "typeWikitext" -> editor().onTextChanged(event.getString("text"))
            "editorNext" -> editor().clickNextButton()
            "pressBack" -> activities.top?.onBackPressed()
            "dialogPositive" -> alert().clickPositive()
            "dialogNegative" -> alert().clickNegative()
            "serverRespond" -> server.respond(event.getString("api"))
            "clockAdvance" -> clock.advance(event.getLong("ms"))
            else -> throw IllegalArgumentException("Unsupported editing event: $name")
        }
        clock.runUntilIdle()
    }

    private fun prefValue(key: String): Any = if (prefs.values.has(key)) prefs.values.get(key) else JSONObject.NULL

    fun snapshot(): JSONObject {
        val fragment = pageActivity.tabs.getOrNull(pageActivity.tabs.size - 1)?.let { pageActivity.pageFragment }
        val dialog: Any = when (val shown = dialogs.shown) {
            is AlertDialog -> JSONObject().put("type", "alert").put("title", shown.title ?: JSONObject.NULL)
                .put("message", shown.message ?: JSONObject.NULL).put("positive", shown.positiveButton ?: JSONObject.NULL)
                .put("negative", shown.negativeButton ?: JSONObject.NULL)
            is EditorChoiceContent -> JSONObject().put("type", "editorChoice").put("title", shown.dialogConfigData.dialogTitle)
                .put("confirmButton", shown.dialogConfigData.confirmButtonText)
                .put("selected", if (shown.selectedEditor == EDITOR_CHOICE_VE) "visual" else "source")
                .put("dontShowAgain", shown.dontShowAgain).put("showsDontShowAgain", shown.showsDontShowAgain)
            else -> JSONObject.NULL
        }
        val editor = (activities.top as? EditSectionActivity)?.let {
            JSONObject().put("title", it.viewModel.pageTitle.prefixedText).put("sectionId", it.viewModel.sectionID)
                .put("step", it.step.name.lowercase())
        }
        val settingsJson = settings?.let { s ->
            JSONObject().put("editorModeChoice", s.findPreference("editorModeChoice")?.let {
                JSONObject().put("visible", it.isVisible).put("summary", it.summary ?: JSONObject.NULL)
            } ?: JSONObject.NULL)
        }
        return JSONObject()
            .put("activity", activities.top?.activityName ?: JSONObject.NULL)
            .put("page", fragment?.let {
                JSONObject().put("title", it.title?.prefixedText ?: JSONObject.NULL).put("tabCount", pageActivity.tabs.size)
                    .put("isLoading", it.isLoading)
            } ?: JSONObject.NULL)
            .put("popup", (dialogs.shown as? PopupMenu)?.let { JSONObject().put("items", JSONArray(it.items)) } ?: JSONObject.NULL)
            .put("dialog", if (dialogs.shown is PopupMenu) JSONObject.NULL else dialog)
            .put("editor", editor ?: JSONObject.NULL)
            .put("prefs", JSONObject().put("editorModeChoice", prefValue("editorModeChoice"))
                .put("editorModeChoiceShowDialog", prefValue("editorModeChoiceShowDialog")))
            .put("settings", settingsJson ?: JSONObject.NULL)
    }

    fun uiState(): JSONObject {
        val currentPage = pageActivity.tabs.getOrNull(pageActivity.tabs.size - 1)?.let { pageActivity.pageFragment.page }
        val sectionsArr = JSONArray()
        currentPage?.sections?.forEach { sec ->
            sectionsArr.put(JSONObject().put("id", sec.id).put("anchor", sec.anchor))
        }
        val editorText = (activities.top as? EditSectionActivity)?.text ?: ""
        val prefsArr = JSONArray()
        settings?.preferences?.forEach { p ->
            prefsArr.put(
                JSONObject()
                    .put("key", p.key)
                    .put("title", p.title)
                    .put("visible", p.isVisible)
                    .put("summary", p.summary ?: JSONObject.NULL)
            )
        }
        return JSONObject()
            .put("sections", sectionsArr)
            .put("editorText", editorText)
            .put("preferences", prefsArr)
    }

    fun effects(): JSONArray = JSONArray(log.rows.toString())

    fun invokedMethods(): JSONArray = JSONArray(trace)
}
