/*
 * Fixture-backed implementations of the org.wikipedia.sdk leaves. They record every request and platform call in the
 * effect log. Do not change this file.
 */
package org.wikipedia.benchmark.sdk

import org.json.JSONArray
import org.json.JSONObject
import org.wikipedia.sdk.ActivityHost
import org.wikipedia.sdk.ApiException
import org.wikipedia.sdk.Cancellable
import org.wikipedia.sdk.DailyGameHistoryRecord
import org.wikipedia.sdk.DailyGameHistoryStore
import org.wikipedia.sdk.DateProvider
import org.wikipedia.sdk.DialogHost
import org.wikipedia.sdk.FeedPageModel
import org.wikipedia.sdk.GeoCoordinate
import org.wikipedia.sdk.GeoPageModel
import org.wikipedia.sdk.HostedActivity
import org.wikipedia.sdk.Instrument
import org.wikipedia.sdk.LocalDateParts
import org.wikipedia.sdk.MainScheduler
import org.wikipedia.sdk.OnThisDayEventModel
import org.wikipedia.sdk.OnThisDayPageModel
import org.wikipedia.sdk.OnThisDayResponse
import org.wikipedia.sdk.PermissionHost
import org.wikipedia.sdk.PlatformUi
import org.wikipedia.sdk.PrefsIo
import org.wikipedia.sdk.ShownDialog
import org.wikipedia.sdk.TestKitchenClient
import org.wikipedia.sdk.WikiService

class EffectLog {
    val rows = JSONArray()

    fun emit(name: String, vararg fields: Pair<String, Any?>) {
        val row = JSONObject().put("name", name)
        fields.forEach { (key, value) -> row.put(key, value ?: JSONObject.NULL) }
        rows.put(row)
    }

    fun clear() {
        while (rows.length() > 0) rows.remove(0)
    }
}

/** The main thread: a virtual clock with a FIFO queue of due tasks. */
class FixtureClock : MainScheduler {
    private class Task(val time: Long, val seq: Long, val block: () -> Unit) {
        var cancelled = false
    }

    var now = 0L
        private set
    private var seq = 0L
    private val tasks = mutableListOf<Task>()

    override fun post(block: () -> Unit) {
        postDelayed(0, block)
    }

    override fun postDelayed(delayMs: Long, block: () -> Unit): Cancellable {
        val task = Task(now + delayMs, seq++, block)
        tasks += task
        return Cancellable { task.cancelled = true }
    }

    private fun runDue(limit: Long) {
        while (true) {
            val next = tasks.filter { !it.cancelled && it.time <= limit }
                .minWithOrNull(compareBy({ it.time }, { it.seq })) ?: break
            tasks.remove(next)
            now = maxOf(now, next.time)
            next.block()
        }
        tasks.removeAll { it.cancelled }
    }

    fun runUntilIdle() = runDue(now)

    fun advance(ms: Long) {
        val target = now + ms
        runDue(target)
        now = target
        runUntilIdle()
    }
}

class FixtureServer(
    given: JSONObject,
    private val log: EffectLog,
    private val clock: FixtureClock
) : WikiService {
    private val server = given.optJSONObject("server") ?: JSONObject()
    private val geoPages = server.optJSONObject("geoPages") ?: JSONObject()
    private val onThisDay = server.optJSONObject("onThisDay") ?: JSONObject()
    private val topicArticles = server.optJSONObject("topicArticles") ?: JSONObject()
    private val moreLike = server.optJSONObject("moreLike") ?: JSONObject()
    private val deferred = server.optJSONArray("deferred").strings().toSet()
    private val failGeoSearchCalls = server.optJSONArray("failGeoSearchCalls").ints().toSet()
    private val failOnThisDayCalls = server.optJSONArray("failOnThisDayCalls").ints().toSet()
    private val pending = mutableListOf<Pair<String, () -> Unit>>()
    private var geoCalls = 0
    private var onThisDayCalls = 0

    private fun deliver(api: String, block: () -> Unit) {
        if (api in deferred) pending += api to block else clock.post(block)
    }

    fun respond(api: String) {
        val index = pending.indexOfFirst { it.first == api }
        require(index >= 0) { "no pending $api request" }
        clock.post(pending.removeAt(index).second)
    }

    private fun parseFeedPages(array: JSONArray?): List<FeedPageModel> {
        if (array == null) return emptyList()
        return (0 until array.length()).map { i ->
            val obj = array.getJSONObject(i)
            FeedPageModel(
                title = obj.getString("title"),
                displayTitle = if (obj.has("displayTitle") && !obj.isNull("displayTitle")) obj.getString("displayTitle") else null,
                description = if (obj.has("description") && !obj.isNull("description")) obj.getString("description") else null,
                extract = if (obj.has("extract") && !obj.isNull("extract")) obj.getString("extract") else null,
                thumbUrl = if (obj.has("thumbUrl") && !obj.isNull("thumbUrl")) obj.getString("thumbUrl") else null,
                sectionTitle = if (obj.has("sectionTitle") && !obj.isNull("sectionTitle")) obj.getString("sectionTitle") else null
            )
        }
    }

    override fun getArticlesByTopic(
        languageCode: String,
        topicId: String,
        limit: Int,
        callback: (Result<List<FeedPageModel>>) -> Unit
    ) {
        log.emit("request", "api" to "articlesByTopic", "language" to languageCode, "topic" to topicId)
        deliver("articlesByTopic") {
            if (server.optBoolean("failArticlesByTopic", false)) {
                callback(Result.failure(ApiException("articlesByTopic failed")))
            } else {
                val arr = topicArticles.optJSONArray(topicId)
                callback(Result.success(parseFeedPages(arr)))
            }
        }
    }

    override fun searchMoreLike(
        languageCode: String,
        term: String,
        limit: Int,
        callback: (Result<List<FeedPageModel>>) -> Unit
    ) {
        log.emit("request", "api" to "moreLike", "language" to languageCode, "term" to term)
        deliver("moreLike") {
            val arr = moreLike.optJSONArray(term)
            callback(Result.success(parseFeedPages(arr)))
        }
    }

    override fun getInfoWithExtractsByPageTitles(
        languageCode: String,
        titles: String,
        callback: (Result<List<FeedPageModel>>) -> Unit
    ) {
        log.emit("request", "api" to "pageExtracts", "language" to languageCode, "titles" to titles)
        deliver("pageExtracts") {
            callback(Result.success(emptyList()))
        }
    }

    override fun getGeoSearchWithExtracts(
        languageCode: String,
        coordinates: String,
        radiusMeters: Int,
        limit: Int,
        callback: (Result<List<GeoPageModel>>) -> Unit
    ) {
        log.emit("request", "api" to "geoSearch", "language" to languageCode, "coordinates" to coordinates)
        geoCalls++
        val call = geoCalls
        deliver("geoSearch") {
            if (server.optBoolean("failGeoSearch", false) || call in failGeoSearchCalls) {
                callback(Result.failure(ApiException("geoSearch failed")))
            } else {
                val arr = selectGeoArray(languageCode, coordinates)
                val pages = if (arr == null) emptyList() else (0 until arr.length()).map { i ->
                    val obj = arr.getJSONObject(i)
                    val coords = if (obj.has("lat") && obj.has("lon") && !obj.isNull("lat") && !obj.isNull("lon")) {
                        listOf(GeoCoordinate(obj.getDouble("lat"), obj.getDouble("lon")))
                    } else {
                        null
                    }
                    GeoPageModel(
                        title = obj.getString("title"),
                        displayTitle = if (obj.has("displayTitle") && !obj.isNull("displayTitle")) obj.getString("displayTitle") else null,
                        description = if (obj.has("description") && !obj.isNull("description")) obj.getString("description") else null,
                        extract = if (obj.has("extract") && !obj.isNull("extract")) obj.getString("extract") else null,
                        thumbUrl = if (obj.has("thumbUrl") && !obj.isNull("thumbUrl")) obj.getString("thumbUrl") else null,
                        coordinates = coords
                    )
                }
                callback(Result.success(pages))
            }
        }
    }

    private fun selectGeoArray(languageCode: String, coordinates: String): JSONArray? {
        if (coordinates.startsWith("51.5007") && geoPages.has("london")) {
            return geoPages.optJSONArray("london")
        }
        return when {
            geoPages.has(languageCode) -> geoPages.optJSONArray(languageCode)
            geoPages.has("default") -> geoPages.optJSONArray("default")
            else -> null
        }
    }

    override fun getOnThisDay(
        languageCode: String,
        month: Int,
        day: Int,
        callback: (Result<OnThisDayResponse>) -> Unit
    ) {
        log.emit("request", "api" to "onThisDay", "language" to languageCode, "month" to month, "day" to day)
        onThisDayCalls++
        val call = onThisDayCalls
        deliver("onThisDay") {
            if (server.optBoolean("failOnThisDay", false) || call in failOnThisDayCalls) {
                callback(Result.failure(ApiException("onThisDay failed")))
            } else {
                val arr = when {
                    onThisDay.has(languageCode) -> onThisDay.optJSONArray(languageCode)
                    onThisDay.has("default") -> onThisDay.optJSONArray("default")
                    else -> null
                }
                val events = if (arr == null) emptyList() else (0 until arr.length()).map { i ->
                    val obj = arr.getJSONObject(i)
                    val pagesArr = obj.optJSONArray("pages")
                    val pages = if (pagesArr == null) emptyList() else (0 until pagesArr.length()).map { j ->
                        val p = pagesArr.getJSONObject(j)
                        OnThisDayPageModel(
                            apiTitle = p.getString("apiTitle"),
                            displayTitle = if (p.has("displayTitle") && !p.isNull("displayTitle")) p.getString("displayTitle") else null,
                            description = if (p.has("description") && !p.isNull("description")) p.getString("description") else null,
                            thumbnailUrl = if (p.has("thumbnailUrl") && !p.isNull("thumbnailUrl")) p.getString("thumbnailUrl") else null
                        )
                    }
                    OnThisDayEventModel(
                        text = obj.getString("text"),
                        year = obj.getInt("year"),
                        pages = pages
                    )
                }
                callback(Result.success(OnThisDayResponse(events)))
            }
        }
    }
}

class FixturePrefs(given: JSONObject) : PrefsIo {
    val values = JSONObject((given.optJSONObject("prefs") ?: JSONObject()).toString())
    private val listeners = mutableListOf<Pair<Set<String>, () -> Unit>>()

    private fun notifyKey(key: String) {
        listeners.toList().forEach { (keys, listener) ->
            if (key in keys) listener()
        }
    }

    override fun getInt(key: String, defaultValue: Int): Int =
        if (values.has(key) && !values.isNull(key)) values.getInt(key) else defaultValue

    override fun setInt(key: String, value: Int) {
        values.put(key, value)
        notifyKey(key)
    }

    override fun getBoolean(key: String, defaultValue: Boolean): Boolean =
        if (values.has(key) && !values.isNull(key)) values.getBoolean(key) else defaultValue

    override fun setBoolean(key: String, value: Boolean) {
        values.put(key, value)
        notifyKey(key)
    }

    override fun getString(key: String, defaultValue: String?): String? =
        if (values.has(key) && !values.isNull(key)) values.getString(key) else defaultValue

    override fun setString(key: String, value: String?) {
        values.put(key, value ?: JSONObject.NULL)
        notifyKey(key)
    }

    override fun getStringSet(key: String, defaultValue: Set<String>): Set<String> {
        if (!values.has(key) || values.isNull(key)) return defaultValue
        val arr = values.optJSONArray(key) ?: return defaultValue
        return (0 until arr.length()).map { arr.getString(it) }.toSet()
    }

    override fun setStringSet(key: String, value: Set<String>) {
        val arr = JSONArray()
        value.forEach { arr.put(it) }
        values.put(key, arr)
        notifyKey(key)
    }

    override fun observeKeys(keys: List<String>, listener: () -> Unit): Cancellable {
        val entry = keys.toSet() to listener
        listeners += entry
        return Cancellable { listeners.remove(entry) }
    }
}

class FixturePermissions(given: JSONObject) : PermissionHost {
    private var locationGranted: Boolean = given.optBoolean("locationPermission", false)
    private val listeners = mutableListOf<() -> Unit>()

    override fun hasLocationPermission(): Boolean = locationGranted

    fun setLocationPermission(granted: Boolean) {
        if (locationGranted != granted) {
            locationGranted = granted
            listeners.toList().forEach { it() }
        }
    }

    override fun observeLocationPermission(listener: () -> Unit): Cancellable {
        listeners += listener
        return Cancellable { listeners.remove(listener) }
    }
}

class FixtureDailyGameHistoryStore(given: JSONObject) : DailyGameHistoryStore {
    private val records = mutableListOf<DailyGameHistoryRecord>()
    private val observers = mutableListOf<Observer>()
    private var nextId = 1

    private class Observer(
        val gameName: Int,
        val language: String,
        val year: Int,
        val month: Int,
        val day: Int,
        val listener: (DailyGameHistoryRecord?) -> Unit
    )

    init {
        val db = given.optJSONObject("db") ?: JSONObject()
        val arr = db.optJSONArray("dailyGameHistory")
        if (arr != null) {
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                val id = obj.optInt("id", nextId)
                nextId = maxOf(nextId, id + 1)
                records += DailyGameHistoryRecord(
                    id = id,
                    gameName = obj.getInt("gameName"),
                    language = obj.getString("language"),
                    year = obj.getInt("year"),
                    month = obj.getInt("month"),
                    day = obj.getInt("day"),
                    score = obj.optInt("score", 0),
                    playType = obj.optInt("playType", 0),
                    gameData = if (obj.has("gameData") && !obj.isNull("gameData")) obj.getString("gameData") else null,
                    status = obj.optInt("status", 0),
                    currentQuestionIndex = obj.optInt("currentQuestionIndex", 0)
                )
            }
        }
    }

    override fun findGameHistoryByDate(
        gameName: Int,
        language: String,
        year: Int,
        month: Int,
        day: Int
    ): DailyGameHistoryRecord? = records.firstOrNull {
        it.gameName == gameName && it.language == language && it.year == year && it.month == month && it.day == day
    }

    override fun observeGameHistoryByDate(
        gameName: Int,
        language: String,
        year: Int,
        month: Int,
        day: Int,
        listener: (DailyGameHistoryRecord?) -> Unit
    ): Cancellable {
        val observer = Observer(gameName, language, year, month, day, listener)
        observers += observer
        listener(findGameHistoryByDate(gameName, language, year, month, day))
        return Cancellable { observers.remove(observer) }
    }

    override fun getGameHistory(gameName: Int, language: String): List<DailyGameHistoryRecord> =
        records.filter { it.gameName == gameName && it.language == language && it.status == 1 }
            .sortedWith(compareByDescending<DailyGameHistoryRecord> { it.year }.thenByDescending { it.month }.thenByDescending { it.day })

    override fun getTotalGamesPlayed(gameName: Int, language: String): Int =
        records.count { it.gameName == gameName && it.language == language && it.status == 1 }

    override fun getAverageScore(gameName: Int, language: String): Double? {
        val completed = records.filter { it.gameName == gameName && it.language == language && it.status == 1 }
        return if (completed.isEmpty()) null else completed.map { it.score }.average()
    }

    override fun upsert(record: DailyGameHistoryRecord): Long {
        val idx = records.indexOfFirst {
            (record.id > 0 && it.id == record.id) ||
                (it.gameName == record.gameName && it.language == record.language &&
                    it.year == record.year && it.month == record.month && it.day == record.day)
        }
        val saved = if (idx >= 0) {
            val updated = record.copy(id = records[idx].id)
            records[idx] = updated
            updated
        } else {
            val inserted = record.copy(id = if (record.id > 0) record.id else nextId++)
            records += inserted
            inserted
        }
        observers.toList().forEach { obs ->
            if (obs.gameName == saved.gameName && obs.language == saved.language &&
                obs.year == saved.year && obs.month == saved.month && obs.day == saved.day
            ) {
                obs.listener(saved)
            }
        }
        return saved.id.toLong()
    }
}

class FixtureDateProvider(given: JSONObject) : DateProvider {
    private val todayObj = given.optJSONObject("today")
    private val current = LocalDateParts(
        year = todayObj?.optInt("year", 2026) ?: 2026,
        month = todayObj?.optInt("month", 7) ?: 7,
        day = todayObj?.optInt("day", 1) ?: 1
    )

    override fun today(): LocalDateParts = current
}

class FixtureTestKitchen(private val log: EffectLog) : TestKitchenClient {
    override fun getInstrument(name: String): Instrument = FixtureInstrument(log, name)

    private class FixtureInstrument(
        private val log: EffectLog,
        private val name: String
    ) : Instrument {
        override fun submitInteraction(
            action: String,
            actionSource: String?,
            actionSubtype: String?,
            elementId: String?,
            pageData: Map<String, Any?>?,
            actionContext: Map<String, Any?>?
        ) {
            log.emit(
                "interaction",
                "instrument" to name,
                "action" to action,
                "actionSource" to actionSource,
                "actionSubtype" to actionSubtype,
                "elementId" to elementId,
                "pageData" to pageData?.let { mapToJson(it) },
                "actionContext" to actionContext?.let { mapToJson(it) }
            )
        }
    }
}

class FixtureDialogs : DialogHost {
    override var shown: ShownDialog? = null
        private set

    override fun show(dialog: ShownDialog) {
        shown = dialog
    }

    override fun dismiss(dialog: ShownDialog) {
        if (shown === dialog) shown = null
    }
}

class FixtureActivities(private val log: EffectLog) : ActivityHost {
    private val stack = mutableListOf<HostedActivity>()
    private var topNamedActivity: String? = null
    override var lastLaunchedExtras: Map<String, Any?>? = null
        private set

    override val top: HostedActivity? get() = stack.lastOrNull()

    val currentActivityName: String? get() = topNamedActivity ?: top?.activityName

    override fun launch(activity: HostedActivity) {
        top?.onPause()
        stack += activity
        topNamedActivity = null
        activity.onResume()
    }

    override fun startActivity(activityName: String, extras: Map<String, Any?>) {
        top?.onPause()
        topNamedActivity = activityName
        lastLaunchedExtras = if (extras.isEmpty()) null else extras
        if (extras.isEmpty()) {
            log.emit("startActivity", "activity" to activityName)
        } else {
            log.emit("startActivity", "activity" to activityName, "extras" to mapToJson(extras))
        }
    }

    override fun startHostedActivity(activity: HostedActivity, extras: Map<String, Any?>) {
        top?.onPause()
        stack += activity
        topNamedActivity = null
        lastLaunchedExtras = if (extras.isEmpty()) null else extras
        if (extras.isEmpty()) {
            log.emit("startActivity", "activity" to activity.activityName)
        } else {
            log.emit("startActivity", "activity" to activity.activityName, "extras" to mapToJson(extras))
        }
        activity.onResume()
    }

    override fun finish(activity: HostedActivity) {
        if (stack.remove(activity)) {
            topNamedActivity = null
            activity.onDestroy()
            top?.onResume()
        }
    }

    override fun popToRoot() {
        topNamedActivity = null
        lastLaunchedExtras = null
        while (stack.size > 1) {
            val popped = stack.removeAt(stack.size - 1)
            popped.onDestroy()
        }
        top?.onResume()
    }
}

class FixtureUi(private val log: EffectLog) : PlatformUi {
    private var activeAction: (() -> Unit)? = null

    override fun showMessage(message: String, actionLabel: String?, onAction: (() -> Unit)?) {
        activeAction = onAction
        log.emit("snackbar", "message" to message, "actionLabel" to actionLabel)
    }

    override fun tapSnackbarAction() {
        val action = activeAction
        activeAction = null
        action?.invoke()
    }
}

private fun mapToJson(map: Map<String, Any?>): JSONObject {
    val obj = JSONObject()
    map.forEach { (key, value) -> obj.put(key, wrapValue(value)) }
    return obj
}

private fun wrapValue(value: Any?): Any = when (value) {
    null -> JSONObject.NULL
    is Map<*, *> -> JSONObject().apply { value.forEach { (k, v) -> put(k.toString(), wrapValue(v)) } }
    is List<*> -> JSONArray().apply { value.forEach { put(wrapValue(it)) } }
    else -> value
}

private fun JSONArray?.strings(): List<String> =
    if (this == null) emptyList() else (0 until length()).map { getString(it) }

private fun JSONArray?.ints(): List<Int> =
    if (this == null) emptyList() else (0 until length()).map { getInt(it) }
