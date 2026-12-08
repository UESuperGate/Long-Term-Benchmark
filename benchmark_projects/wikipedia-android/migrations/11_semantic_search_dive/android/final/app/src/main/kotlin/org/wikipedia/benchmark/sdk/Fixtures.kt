/*
 * Fixture-backed implementations of the org.wikipedia.sdk leaves. They record every request and platform call in the
 * effect log. Do not change this file.
 */
package org.wikipedia.benchmark.sdk

import org.json.JSONArray
import org.json.JSONObject
import org.wikipedia.sdk.ActivityHost
import org.wikipedia.sdk.ApiException
import org.wikipedia.sdk.AttributionResponse
import org.wikipedia.sdk.Cancellable
import org.wikipedia.sdk.DialogHost
import org.wikipedia.sdk.Funnel
import org.wikipedia.sdk.HostedActivity
import org.wikipedia.sdk.Instrument
import org.wikipedia.sdk.MainScheduler
import org.wikipedia.sdk.PageResponse
import org.wikipedia.sdk.PlatformUi
import org.wikipedia.sdk.PrefsIo
import org.wikipedia.sdk.RemoteConfigStore
import org.wikipedia.sdk.SearchApiResponse
import org.wikipedia.sdk.SearchPageModel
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

    /** Runs everything that is due now (the main thread becomes idle). */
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
    private val pages = server.optJSONObject("pages") ?: JSONObject()
    private val lexicalPages = server.optJSONObject("lexicalPages") ?: JSONObject()
    private val prefixPages = server.optJSONObject("prefixPages") ?: JSONObject()
    private val fullTextPages = server.optJSONObject("fullTextPages") ?: JSONObject()
    private val semanticResults = server.optJSONObject("semanticResults") ?: JSONObject()
    private val attributions = server.optJSONObject("attributions") ?: JSONObject()
    private val deferred = server.optJSONArray("deferred").strings().toSet()
    private val failSemanticCalls = server.optJSONArray("failSemanticCalls").ints().toSet()
    private val failAttributionTitles = server.optJSONArray("failAttributionTitles").strings().toSet()
    private val pending = mutableListOf<Pair<String, () -> Unit>>()
    private var semanticCalls = 0

    private fun deliver(api: String, block: () -> Unit) {
        if (api in deferred) pending += api to block else clock.post(block)
    }

    /** The server answers the oldest pending request of [api]. */
    fun respond(api: String) {
        val index = pending.indexOfFirst { it.first == api }
        require(index >= 0) { "no pending $api request" }
        clock.post(pending.removeAt(index).second)
    }

    private fun parsePages(array: JSONArray?): List<SearchPageModel> {
        if (array == null) return emptyList()
        return (0 until array.length()).map { i ->
            val obj = array.getJSONObject(i)
            SearchPageModel(
                title = obj.getString("title"),
                index = obj.optInt("index", i + 1),
                snippet = if (obj.has("snippet") && !obj.isNull("snippet")) obj.getString("snippet") else null,
                sectionTitle = if (obj.has("sectionTitle") && !obj.isNull("sectionTitle")) obj.getString("sectionTitle") else null,
                description = if (obj.has("description") && !obj.isNull("description")) obj.getString("description") else null,
                thumbUrl = if (obj.has("thumbUrl") && !obj.isNull("thumbUrl")) obj.getString("thumbUrl") else null,
                redirectFrom = if (obj.has("redirectFrom") && !obj.isNull("redirectFrom")) obj.getString("redirectFrom") else null
            )
        }
    }

    override fun prefixSearch(
        languageCode: String,
        term: String,
        limit: Int,
        offset: Int?,
        callback: (Result<SearchApiResponse>) -> Unit
    ) {
        log.emit("request", "api" to "prefixSearch", "language" to languageCode, "query" to term)
        deliver("prefixSearch") {
            if (server.optBoolean("failPrefixSearch", false)) {
                callback(Result.failure(ApiException("prefix search failed")))
            } else {
                val arr = when {
                    prefixPages.has(term) -> prefixPages.optJSONArray(term)
                    lexicalPages.has(term) -> lexicalPages.optJSONArray(term)
                    else -> null
                }
                val searchId = if (server.has("prefixSearchId") && !server.isNull("prefixSearchId")) server.getString("prefixSearchId") else ""
                callback(Result.success(SearchApiResponse(parsePages(arr), null, searchId)))
            }
        }
    }

    override fun fullTextSearch(
        languageCode: String,
        term: String,
        limit: Int,
        offset: Int?,
        semanticSearchType: String?,
        callback: (Result<SearchApiResponse>) -> Unit
    ) {
        log.emit(
            "request",
            "api" to "fullTextSearch",
            "language" to languageCode,
            "query" to term,
            "semanticSearchType" to semanticSearchType
        )
        if (semanticSearchType != null) {
            semanticCalls++
            val call = semanticCalls
            deliver("semanticSearch") {
                if (server.optBoolean("failSemanticSearch", false) || call in failSemanticCalls) {
                    callback(Result.failure(ApiException("semantic search failed")))
                } else {
                    val arr = semanticResults.optJSONArray(term)
                    val searchId = if (server.has("semanticSearchId") && !server.isNull("semanticSearchId")) server.getString("semanticSearchId") else ""
                    callback(Result.success(SearchApiResponse(parsePages(arr), null, searchId)))
                }
            }
        } else {
            deliver("fullTextSearch") {
                if (server.optBoolean("failFullTextSearch", false)) {
                    callback(Result.failure(ApiException("full text search failed")))
                } else {
                    val arr = if (fullTextPages.has(term)) fullTextPages.optJSONArray(term) else null
                    val searchId = if (server.has("fullTextSearchId") && !server.isNull("fullTextSearchId")) server.getString("fullTextSearchId") else ""
                    callback(Result.success(SearchApiResponse(parsePages(arr), null, searchId)))
                }
            }
        }
    }

    override fun getAttribution(
        languageCode: String,
        title: String,
        callback: (Result<AttributionResponse>) -> Unit
    ) {
        log.emit("request", "api" to "attribution", "language" to languageCode, "title" to title)
        deliver("attribution") {
            if (title in failAttributionTitles) {
                callback(Result.failure(ApiException("attribution failed")))
            } else {
                val obj = attributions.optJSONObject(title)
                if (obj == null) {
                    callback(Result.success(AttributionResponse(null, null, null)))
                } else {
                    callback(
                        Result.success(
                            AttributionResponse(
                                lastUpdated = if (obj.has("lastUpdated") && !obj.isNull("lastUpdated")) obj.getString("lastUpdated") else null,
                                totalUnique = if (obj.has("totalUnique") && !obj.isNull("totalUnique")) obj.getInt("totalUnique") else null,
                                referenceCount = if (obj.has("referenceCount") && !obj.isNull("referenceCount")) obj.getInt("referenceCount") else null
                            )
                        )
                    )
                }
            }
        }
    }

    override fun getPage(
        languageCode: String,
        title: String,
        callback: (Result<PageResponse>) -> Unit
    ) {
        log.emit("request", "api" to "page", "language" to languageCode, "title" to title)
        val page = pages.optJSONObject(title)
        deliver("page") {
            if (page == null || page.optBoolean("failPage", false)) {
                callback(Result.failure(ApiException("missingtitle")))
            } else {
                callback(Result.success(PageResponse(title, page.optLong("revision", 1), page.optBoolean("isArticle", true))))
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

    override fun getInt(key: String, defaultValue: Int) = if (values.has(key) && !values.isNull(key)) values.getInt(key) else defaultValue
    override fun setInt(key: String, value: Int) {
        values.put(key, value)
        notifyKey(key)
    }

    override fun getBoolean(key: String, defaultValue: Boolean) = if (values.has(key) && !values.isNull(key)) values.getBoolean(key) else defaultValue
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

    override fun observeKeys(keys: List<String>, listener: () -> Unit): Cancellable {
        val entry = keys.toSet() to listener
        listeners += entry
        return Cancellable { listeners.remove(entry) }
    }
}

class FixtureRemoteConfig(given: JSONObject) : RemoteConfigStore {
    override val json: JSONObject = given.optJSONObject("remoteConfig") ?: JSONObject()
}

class FixtureTestKitchen(private val log: EffectLog) : TestKitchenClient {
    private var nextFunnelSeq = 0

    override fun getInstrument(name: String): Instrument = FixtureInstrument(log, name)

    override fun submitExperimentExposure(experimentName: String, groupName: String, subjectId: String) {
        log.emit(
            "experimentExposure",
            "experiment" to experimentName,
            "group" to groupName,
            "subjectId" to subjectId
        )
    }

    private inner class FixtureInstrument(
        private val log: EffectLog,
        private val name: String
    ) : Instrument {
        private var defaultActionSource: String? = null
        private var defaultWikiDb: String? = null
        private var experimentName: String? = null
        private var experimentGroup: String? = null
        override var funnel: Funnel? = null
            private set

        override fun setDefaultActionSource(actionSource: String?): Instrument {
            defaultActionSource = actionSource
            return this
        }

        override fun setDefaultMediaWikiData(dbName: String?): Instrument {
            defaultWikiDb = dbName
            return this
        }

        override fun startFunnel(name: String): Instrument {
            nextFunnelSeq++
            funnel = Funnel(name, "$name-$nextFunnelSeq")
            return this
        }

        override fun continueFunnel(funnel: Funnel?): Instrument {
            this.funnel = funnel
            return this
        }

        override fun setExperiment(name: String, groupName: String): Instrument {
            experimentName = name
            experimentGroup = groupName
            return this
        }

        override fun submitInteraction(
            action: String,
            actionSource: String?,
            actionSubtype: String?,
            elementId: String?,
            pageData: Map<String, Any?>?,
            actionContext: Map<String, Any?>?
        ) {
            val expJson = if (experimentName != null && experimentGroup != null) {
                JSONObject().put("name", experimentName).put("group", experimentGroup)
            } else null
            val pageDataJson = pageData?.let { mapToJson(it) }
            val ctxJson = actionContext?.let { mapToJson(it) }
            log.emit(
                "interaction",
                "instrument" to name,
                "action" to action,
                "actionSource" to (actionSource ?: defaultActionSource),
                "actionSubtype" to actionSubtype,
                "elementId" to elementId,
                "wiki" to defaultWikiDb,
                "experiment" to expJson,
                "funnel" to funnel?.id,
                "pageData" to pageDataJson,
                "actionContext" to ctxJson
            )
        }
    }
}

private fun mapToJson(map: Map<String, Any?>): JSONObject {
    val obj = JSONObject()
    map.forEach { (k, v) -> obj.put(k, v ?: JSONObject.NULL) }
    return obj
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

/** An activity the slice does not port; back closes it. */
class ExternalActivity(override val activityName: String, private val host: FixtureActivities) : HostedActivity {
    override var isResumed = true
    override var isFinishing = false
    override var isChangingConfigurations = false
    override fun onBackPressed() = host.finish(this, 0, emptyMap())
    override fun onResume() { isResumed = true }
    override fun onPause() { isResumed = false }
    override fun onDestroy() {}
}

class FixtureActivities(private val log: EffectLog) : ActivityHost {
    private val stack = mutableListOf<HostedActivity>()

    override val top: HostedActivity? get() = stack.lastOrNull()

    override fun launch(activity: HostedActivity) {
        stack.lastOrNull()?.onPause()
        stack += activity
        activity.onResume()
    }

    override fun startActivity(activityName: String, extras: Map<String, Any?>) {
        log.emit("startActivity", "activity" to activityName, "extras" to mapToJson(extras))
        stack.lastOrNull()?.onPause()
        stack += ExternalActivity(activityName, this)
    }

    override fun startHostedActivity(activity: HostedActivity, extras: Map<String, Any?>) {
        log.emit("startActivity", "activity" to activity.activityName, "extras" to mapToJson(extras))
        stack.lastOrNull()?.onPause()
        stack += activity
        activity.onResume()
    }

    override fun finish(activity: HostedActivity, resultCode: Int, data: Map<String, Any?>) {
        val index = stack.indexOfFirst { it === activity }
        if (index < 0) return
        val wasTop = index == stack.lastIndex
        activity.onPause()
        log.emit("finishActivity", "activity" to activity.activityName, "resultCode" to resultCode, "data" to mapToJson(data))
        stack.removeAt(index)
        activity.onDestroy()
        if (wasTop) {
            stack.lastOrNull()?.onResume()
        }
    }

    override fun pauseTop() {
        stack.lastOrNull()?.onPause()
    }

    override fun resumeTop() {
        stack.lastOrNull()?.onResume()
    }

    override fun recreateTop() {
        val activity = stack.lastOrNull() ?: return
        activity.onPause()
        activity.onDestroy()
    }
}

class FixtureUi(private val log: EffectLog) : PlatformUi {
    private var pendingAction: (() -> Unit)? = null

    override fun visitInExternalBrowser(uri: String) {
        log.emit("externalBrowser", "uri" to uri)
    }

    override fun showMessage(message: String, actionLabel: String?, onAction: (() -> Unit)?) {
        pendingAction = onAction
        log.emit("snackbar", "message" to message, "actionLabel" to actionLabel)
    }

    override fun tapSnackbarAction() {
        val action = pendingAction
        pendingAction = null
        action?.invoke()
    }
}

private fun JSONArray?.strings(): List<String> = if (this == null) emptyList() else (0 until length()).map { getString(it) }
private fun JSONArray?.ints(): List<Int> = if (this == null) emptyList() else (0 until length()).map { getInt(it) }
