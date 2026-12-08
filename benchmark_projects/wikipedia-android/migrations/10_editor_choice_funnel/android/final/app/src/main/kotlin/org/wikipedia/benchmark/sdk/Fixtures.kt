/*
 * Fixture-backed implementations of the org.wikipedia.sdk leaves. They record every request and platform call in the
 * effect log. Do not change this file.
 */
package org.wikipedia.benchmark.sdk

import org.json.JSONArray
import org.json.JSONObject
import org.wikipedia.sdk.AccountSession
import org.wikipedia.sdk.ActivityHost
import org.wikipedia.sdk.ApiException
import org.wikipedia.sdk.Cancellable
import org.wikipedia.sdk.DialogHost
import org.wikipedia.sdk.EditResponse
import org.wikipedia.sdk.EventPlatformClient
import org.wikipedia.sdk.HostedActivity
import org.wikipedia.sdk.Instrument
import org.wikipedia.sdk.MainScheduler
import org.wikipedia.sdk.PageResponse
import org.wikipedia.sdk.PageSummaryResponse
import org.wikipedia.sdk.PlatformUi
import org.wikipedia.sdk.PrefsIo
import org.wikipedia.sdk.RemoteConfigStore
import org.wikipedia.sdk.SectionModel
import org.wikipedia.sdk.SectionTextResponse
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
    private class Task(val time: Long, val seq: Long, val block: () -> Unit) { var cancelled = false }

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
            val next = tasks.filter { !it.cancelled && it.time <= limit }.minWithOrNull(compareBy({ it.time }, { it.seq })) ?: break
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

class FixtureServer(given: JSONObject, private val log: EffectLog, private val clock: FixtureClock,
                    private val account: FixtureAccount) : WikiService {
    private val server = given.optJSONObject("server") ?: JSONObject()
    private val pages = server.optJSONObject("pages") ?: JSONObject()
    private val deferred = server.optJSONArray("deferred").strings().toSet()
    private val failSummaryCalls = server.optJSONArray("failSummaryCalls").ints().toSet()
    private val editResponses = server.optJSONArray("editResponses") ?: JSONArray()
    private val pending = mutableListOf<Pair<String, () -> Unit>>()
    private val summaryIndex = mutableMapOf<String, Int>()
    private var summaryCalls = 0
    private var editCalls = 0

    private fun userEditCount(): Int? =
        if (account.isLoggedIn && server.has("userEditCount") && !server.isNull("userEditCount")) server.getInt("userEditCount") else null

    private fun deliver(api: String, block: () -> Unit) {
        if (api in deferred) pending += api to block else clock.post(block)
    }

    /** The server answers the oldest pending request of [api]. */
    fun respond(api: String) {
        val index = pending.indexOfFirst { it.first == api }
        require(index >= 0) { "no pending $api request" }
        clock.post(pending.removeAt(index).second)
    }

    override fun getPage(title: String, callback: (Result<PageResponse>) -> Unit) {
        log.emit("request", "api" to "page", "title" to title)
        val page = pages.optJSONObject(title)
        deliver("page") {
            if (page == null) {
                callback(Result.failure(ApiException("missingtitle")))
            } else {
                val sections = page.optJSONArray("sections") ?: JSONArray().put(JSONObject().put("id", 0).put("anchor", ""))
                callback(Result.success(PageResponse(title, page.optLong("revision", 1),
                    page.optBoolean("isArticle", true), page.optBoolean("descriptionEditable", true),
                    (0 until sections.length()).map { sections.getJSONObject(it).let { s -> SectionModel(s.getInt("id"), s.optString("anchor")) } },
                    userEditCount())))
            }
        }
    }

    override fun getPageSummary(title: String, forceNetwork: Boolean, callback: (Result<PageSummaryResponse>) -> Unit) {
        log.emit("request", "api" to "summary", "title" to title)
        summaryCalls++
        val call = summaryCalls
        val page = pages.optJSONObject(title)
        val revisions = page?.optJSONArray("summaryRevisions")
        val index = summaryIndex.getOrDefault(title, 0)
        summaryIndex[title] = index + 1
        deliver("summary") {
            when {
                call in failSummaryCalls -> callback(Result.failure(ApiException("summary request failed")))
                page == null -> callback(Result.failure(ApiException("missingtitle")))
                else -> {
                    val revision = if (revisions != null && revisions.length() > 0) revisions.getLong(minOf(index, revisions.length() - 1))
                    else page.optLong("revision", 1)
                    callback(Result.success(PageSummaryResponse(title, revision)))
                }
            }
        }
    }

    override fun getWikiTextForSectionWithInfo(title: String, section: Int?, callback: (Result<SectionTextResponse>) -> Unit) {
        log.emit("request", "api" to "sectionText", "title" to title, "section" to section)
        val page = pages.optJSONObject(title)
        deliver("sectionText") {
            when {
                page == null || page.optBoolean("failSectionText", false) -> callback(Result.failure(ApiException("section text request failed")))
                else -> callback(Result.success(SectionTextResponse(title, page.optLong("revision", 1),
                    page.optString("wikitext", "Text of $title"), userEditCount(),
                    if (page.has("editError")) page.getString("editError") else null)))
            }
        }
    }

    override fun postEditSubmit(title: String, section: String?, summary: String, text: String, baseRevId: Long,
                                callback: (Result<EditResponse>) -> Unit) {
        log.emit("request", "api" to "edit", "title" to title, "section" to section, "baseRevId" to baseRevId, "text" to text)
        val response = if (editResponses.length() == 0) JSONObject().put("result", "Success").put("newRevId", baseRevId + 1)
        else editResponses.getJSONObject(minOf(editCalls, editResponses.length() - 1))
        editCalls++
        deliver("edit") {
            when (response.optString("result")) {
                "Success" -> callback(Result.success(EditResponse(true, response.getLong("newRevId"), null, null)))
                "NetworkError" -> callback(Result.failure(ApiException("network error")))
                else -> callback(Result.success(EditResponse(false, 0, response.optString("code"), response.optString("info"))))
            }
        }
    }
}

class FixturePrefs(given: JSONObject) : PrefsIo {
    val values = given.optJSONObject("prefs") ?: JSONObject()

    override fun getInt(key: String, defaultValue: Int) = if (values.has(key)) values.getInt(key) else defaultValue
    override fun setInt(key: String, value: Int) { values.put(key, value) }
    override fun getBoolean(key: String, defaultValue: Boolean) = if (values.has(key)) values.getBoolean(key) else defaultValue
    override fun setBoolean(key: String, value: Boolean) { values.put(key, value) }
}

class FixtureRemoteConfig(given: JSONObject) : RemoteConfigStore {
    override val json: JSONObject = given.optJSONObject("remoteConfig") ?: JSONObject()
}

class FixtureTestKitchen(private val log: EffectLog) : TestKitchenClient {
    override fun getInstrument(name: String) = object : Instrument {
        override fun submitInteraction(action: String, actionSource: String?, elementId: String?, actionContext: Map<String, Any>?) {
            log.emit("interaction", "instrument" to name, "action" to action, "actionSource" to actionSource,
                "elementId" to elementId, "actionContext" to actionContext?.let { JSONObject(it) })
        }
    }
}

class FixtureEventPlatform(private val log: EffectLog) : EventPlatformClient {
    override fun submit(stream: String, body: JSONObject) {
        log.emit("event", "stream" to stream, "body" to JSONObject(body.toString()))
    }
}

class FixtureAccount(given: JSONObject) : AccountSession {
    private val account = given.optJSONObject("account") ?: JSONObject()
    override val isLoggedIn = account.optBoolean("loggedIn", false)
    override val isTemporaryAccount = account.optBoolean("temporary", false)
    override fun userIdForWiki(authority: String) = account.optInt("userId", 0)
}

class FixtureDialogs : DialogHost {
    override var shown: ShownDialog? = null
        private set

    override fun show(dialog: ShownDialog) { shown = dialog }
    override fun dismiss(dialog: ShownDialog) { if (shown === dialog) shown = null }
}

/** An activity the slice does not port; back closes it. */
class ExternalActivity(override val activityName: String, private val host: FixtureActivities) : HostedActivity {
    override fun onBackPressed() = host.finish(this, 0, emptyMap())
}

class FixtureActivities(private val log: EffectLog) : ActivityHost {
    private val stack = mutableListOf<Pair<HostedActivity, ((Int, Map<String, Any?>) -> Unit)?>>()

    override val top: HostedActivity? get() = stack.lastOrNull()?.first

    fun launch(activity: HostedActivity) { stack += activity to null }

    override fun startActivity(activityName: String, extras: Map<String, Any?>) {
        log.emit("startActivity", "activity" to activityName, "extras" to JSONObject(extras))
        stack += ExternalActivity(activityName, this) to null
    }

    override fun startActivityForResult(activity: HostedActivity, extras: Map<String, Any?>, onResult: (Int, Map<String, Any?>) -> Unit) {
        log.emit("startActivity", "activity" to activity.activityName, "extras" to JSONObject(extras))
        stack += activity to onResult
    }

    override fun finish(activity: HostedActivity, resultCode: Int, data: Map<String, Any?>) {
        val index = stack.indexOfFirst { it.first === activity }
        if (index < 0) return
        log.emit("finishActivity", "activity" to activity.activityName, "resultCode" to resultCode, "data" to JSONObject(data))
        val (_, onResult) = stack.removeAt(index)
        onResult?.invoke(resultCode, data)
    }
}

class FixtureUi(private val log: EffectLog) : PlatformUi {
    override fun visitInExternalBrowser(uri: String) = log.emit("externalBrowser", "uri" to uri)
    override fun showMessage(message: String) = log.emit("snackbar", "message" to message)
}

private fun JSONArray?.strings(): List<String> = if (this == null) emptyList() else (0 until length()).map { getString(it) }
private fun JSONArray?.ints(): List<Int> = if (this == null) emptyList() else (0 until length()).map { getInt(it) }
