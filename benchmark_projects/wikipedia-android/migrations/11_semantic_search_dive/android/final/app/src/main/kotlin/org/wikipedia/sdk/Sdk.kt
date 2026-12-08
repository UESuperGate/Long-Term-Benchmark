/*
 * Platform and network leaves of the Wikipedia search slice. The benchmark backs them with fixtures; production code
 * reaches the network, SharedPreferences, remote config, analytics clients, browser, snackbars, dialogs and
 * activities only through these interfaces. Do not change this file.
 */
package org.wikipedia.sdk

import org.json.JSONObject

fun interface Cancellable {
    fun cancel()
}

/** The main-thread looper. `post` runs after the current work; `postDelayed` after the given main-thread time. */
interface MainScheduler {
    fun post(block: () -> Unit)
    fun postDelayed(delayMs: Long, block: () -> Unit): Cancellable
}

class ApiException(message: String) : Exception(message)

class SearchPageModel(
    val title: String,
    val index: Int,
    val snippet: String?,
    val sectionTitle: String?,
    val description: String?,
    val thumbUrl: String?,
    val redirectFrom: String?
)

class SearchApiResponse(
    val pages: List<SearchPageModel>,
    val continuationOffset: Int?,
    val xSearchId: String?
)

class AttributionResponse(
    val lastUpdated: String?,
    val totalUnique: Int?,
    val referenceCount: Int?
)

class PageResponse(
    val title: String,
    val revision: Long,
    val isArticle: Boolean
)

/** The wiki's action API and REST API. Requests are asynchronous; callbacks run on the main thread. */
interface WikiService {
    fun prefixSearch(
        languageCode: String,
        term: String,
        limit: Int,
        offset: Int?,
        callback: (Result<SearchApiResponse>) -> Unit
    )

    fun fullTextSearch(
        languageCode: String,
        term: String,
        limit: Int,
        offset: Int?,
        semanticSearchType: String? = null,
        callback: (Result<SearchApiResponse>) -> Unit
    )

    fun getAttribution(
        languageCode: String,
        title: String,
        callback: (Result<AttributionResponse>) -> Unit
    )

    fun getPage(
        languageCode: String,
        title: String,
        callback: (Result<PageResponse>) -> Unit
    )
}

/** The default SharedPreferences, by preference key. */
interface PrefsIo {
    fun getInt(key: String, defaultValue: Int): Int
    fun setInt(key: String, value: Int)
    fun getBoolean(key: String, defaultValue: Boolean): Boolean
    fun setBoolean(key: String, value: Boolean)
    fun getString(key: String, defaultValue: String?): String?
    fun setString(key: String, value: String?)
    fun observeKeys(keys: List<String>, listener: () -> Unit): Cancellable
}

/** The remote configuration document fetched at startup (`{"androidv1": {...}}`). */
interface RemoteConfigStore {
    val json: JSONObject
}

class Funnel(val name: String, val id: String)

/** Test Kitchen (Metrics Platform) instrument. */
interface Instrument {
    val funnel: Funnel?
    fun setDefaultActionSource(actionSource: String?): Instrument
    fun setDefaultMediaWikiData(dbName: String?): Instrument
    fun startFunnel(name: String): Instrument
    fun continueFunnel(funnel: Funnel?): Instrument
    fun setExperiment(name: String, groupName: String): Instrument
    fun submitInteraction(
        action: String,
        actionSource: String? = null,
        actionSubtype: String? = null,
        elementId: String? = null,
        pageData: Map<String, Any?>? = null,
        actionContext: Map<String, Any?>? = null
    )
}

interface TestKitchenClient {
    fun getInstrument(name: String): Instrument
    fun submitExperimentExposure(experimentName: String, groupName: String, subjectId: String)
}

/** A dialog or bottom sheet currently on screen. */
interface ShownDialog

interface DialogHost {
    val shown: ShownDialog?
    fun show(dialog: ShownDialog)
    fun dismiss(dialog: ShownDialog)
}

/** An activity started by the app, identified by its class name. */
interface HostedActivity {
    val activityName: String
    val isResumed: Boolean
    val isFinishing: Boolean
    val isChangingConfigurations: Boolean
    fun onBackPressed()
    fun onResume()
    fun onPause()
    fun onDestroy()
}

interface ActivityHost {
    val top: HostedActivity?
    fun launch(activity: HostedActivity)
    fun startActivity(activityName: String, extras: Map<String, Any?>)
    fun startHostedActivity(activity: HostedActivity, extras: Map<String, Any?>)
    fun finish(activity: HostedActivity, resultCode: Int = 0, data: Map<String, Any?> = emptyMap())
    fun pauseTop()
    fun resumeTop()
    fun recreateTop()
}

/** Platform UI: the external browser and snackbars (by string resource key). */
interface PlatformUi {
    fun visitInExternalBrowser(uri: String)
    fun showMessage(message: String, actionLabel: String? = null, onAction: (() -> Unit)? = null)
    fun tapSnackbarAction()
}
