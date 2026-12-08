/*
 * Platform and network leaves of the Wikipedia For You Places & Games slice. The benchmark backs them with fixtures;
 * production code reaches the network, SharedPreferences, permissions, database stores, analytics, snackbars, dialogs
 * and activities only through these interfaces. Do not change this file.
 */
package org.wikipedia.sdk

fun interface Cancellable {
    fun cancel()
}

/** The main-thread looper. `post` runs after the current work; `postDelayed` after the given main-thread time. */
interface MainScheduler {
    fun post(block: () -> Unit)
    fun postDelayed(delayMs: Long, block: () -> Unit): Cancellable
}

class ApiException(message: String) : Exception(message)

data class LocalDateParts(
    val year: Int,
    val month: Int,
    val day: Int
)

data class GeoCoordinate(
    val lat: Double,
    val lon: Double
)

data class GeoPageModel(
    val title: String,
    val displayTitle: String?,
    val description: String?,
    val extract: String?,
    val thumbUrl: String?,
    val coordinates: List<GeoCoordinate>?
)

data class FeedPageModel(
    val title: String,
    val displayTitle: String?,
    val description: String?,
    val extract: String?,
    val thumbUrl: String?,
    val sectionTitle: String? = null
)

data class OnThisDayPageModel(
    val apiTitle: String,
    val displayTitle: String?,
    val description: String?,
    val thumbnailUrl: String?
)

data class OnThisDayEventModel(
    val text: String,
    val year: Int,
    val pages: List<OnThisDayPageModel> = emptyList()
)

data class OnThisDayResponse(
    val events: List<OnThisDayEventModel>
)

/** The wiki's action API and REST API. Requests are asynchronous; callbacks run on the main thread. */
interface WikiService {
    fun getArticlesByTopic(
        languageCode: String,
        topicId: String,
        limit: Int,
        callback: (Result<List<FeedPageModel>>) -> Unit
    )

    fun searchMoreLike(
        languageCode: String,
        term: String,
        limit: Int,
        callback: (Result<List<FeedPageModel>>) -> Unit
    )

    fun getInfoWithExtractsByPageTitles(
        languageCode: String,
        titles: String,
        callback: (Result<List<FeedPageModel>>) -> Unit
    )

    fun getGeoSearchWithExtracts(
        languageCode: String,
        coordinates: String,
        radiusMeters: Int,
        limit: Int,
        callback: (Result<List<GeoPageModel>>) -> Unit
    )

    fun getOnThisDay(
        languageCode: String,
        month: Int,
        day: Int,
        callback: (Result<OnThisDayResponse>) -> Unit
    )
}

/** The default SharedPreferences / DataStore leaf, by preference key. */
interface PrefsIo {
    fun getInt(key: String, defaultValue: Int): Int
    fun setInt(key: String, value: Int)
    fun getBoolean(key: String, defaultValue: Boolean): Boolean
    fun setBoolean(key: String, value: Boolean)
    fun getString(key: String, defaultValue: String?): String?
    fun setString(key: String, value: String?)
    fun getStringSet(key: String, defaultValue: Set<String>): Set<String>
    fun setStringSet(key: String, value: Set<String>)
    fun observeKeys(keys: List<String>, listener: () -> Unit): Cancellable
}

/** Runtime permission state for fine/coarse location. */
interface PermissionHost {
    fun hasLocationPermission(): Boolean
    fun observeLocationPermission(listener: () -> Unit): Cancellable
}

data class DailyGameHistoryRecord(
    val id: Int = 0,
    val gameName: Int,
    val language: String,
    val year: Int,
    val month: Int,
    val day: Int,
    val score: Int,
    val playType: Int,
    val gameData: String?,
    val status: Int,
    val currentQuestionIndex: Int
)

/** Room-backed persistence leaf for DailyGameHistory. */
interface DailyGameHistoryStore {
    fun findGameHistoryByDate(
        gameName: Int,
        language: String,
        year: Int,
        month: Int,
        day: Int
    ): DailyGameHistoryRecord?

    fun observeGameHistoryByDate(
        gameName: Int,
        language: String,
        year: Int,
        month: Int,
        day: Int,
        listener: (DailyGameHistoryRecord?) -> Unit
    ): Cancellable

    fun getGameHistory(gameName: Int, language: String): List<DailyGameHistoryRecord>
    fun getTotalGamesPlayed(gameName: Int, language: String): Int
    fun getAverageScore(gameName: Int, language: String): Double?
    fun upsert(record: DailyGameHistoryRecord): Long
}

/** Deterministic clock date leaf. */
interface DateProvider {
    fun today(): LocalDateParts
}

/** Test Kitchen (Metrics Platform) instrument. */
interface Instrument {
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
    fun onBackPressed()
    fun onResume()
    fun onPause()
    fun onDestroy()
}

interface ActivityHost {
    val top: HostedActivity?
    val lastLaunchedExtras: Map<String, Any?>?
    fun launch(activity: HostedActivity)
    fun startActivity(activityName: String, extras: Map<String, Any?> = emptyMap())
    fun startHostedActivity(activity: HostedActivity, extras: Map<String, Any?> = emptyMap())
    fun finish(activity: HostedActivity)
    fun popToRoot()
}

/** Platform UI: snackbars and external browser. */
interface PlatformUi {
    fun showMessage(message: String, actionLabel: String? = null, onAction: (() -> Unit)? = null)
    fun tapSnackbarAction()
}
