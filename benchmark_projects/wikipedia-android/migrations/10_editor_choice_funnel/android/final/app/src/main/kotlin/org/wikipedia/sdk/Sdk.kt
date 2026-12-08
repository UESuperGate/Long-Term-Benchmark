/*
 * Platform and network leaves of the Wikipedia app slice. The benchmark backs them with fixtures; production code
 * reaches the network, SharedPreferences, the remote config, analytics clients, the browser, snackbars, dialogs and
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

class SectionModel(val id: Int, val anchor: String)

/**
 * A page load: the page content (mobile-html and its metadata) plus the watch-status query that the page screen sends
 * with it. [userEditCount] is the `userinfo.editcount` of that query, or null when the response has no user info.
 */
class PageResponse(
    val title: String,
    val revision: Long,
    val isArticle: Boolean,
    val descriptionEditable: Boolean,
    val sections: List<SectionModel>,
    val userEditCount: Int?
)

/** REST page summary. */
class PageSummaryResponse(val title: String, val revision: Long)

/**
 * `action=query&prop=revisions|info&meta=userinfo` for one section. [userEditCount] is null when the response has no
 * user info; [editError] is the code of the first `edit` action error (e.g. `protectedpage`), or null.
 */
class SectionTextResponse(
    val title: String,
    val revId: Long,
    val wikitext: String,
    val userEditCount: Int?,
    val editError: String?
)

/** `action=edit` response. */
class EditResponse(val editSucceeded: Boolean, val newRevId: Long, val code: String?, val info: String?)

/** The wiki's action API and REST API. Requests are asynchronous; callbacks run on the main thread. */
interface WikiService {
    fun getPage(title: String, callback: (Result<PageResponse>) -> Unit)
    fun getPageSummary(title: String, forceNetwork: Boolean, callback: (Result<PageSummaryResponse>) -> Unit)
    fun getWikiTextForSectionWithInfo(title: String, section: Int?, callback: (Result<SectionTextResponse>) -> Unit)
    fun postEditSubmit(title: String, section: String?, summary: String, text: String, baseRevId: Long,
                       callback: (Result<EditResponse>) -> Unit)
}

/** The default SharedPreferences, by preference key. */
interface PrefsIo {
    fun getInt(key: String, defaultValue: Int): Int
    fun setInt(key: String, value: Int)
    fun getBoolean(key: String, defaultValue: Boolean): Boolean
    fun setBoolean(key: String, value: Boolean)
}

/** The remote configuration document fetched at startup (`{"androidv1": {...}}`). */
interface RemoteConfigStore {
    val json: JSONObject
}

/** Test Kitchen (Metrics Platform) instrument. */
interface Instrument {
    fun submitInteraction(action: String, actionSource: String? = null, elementId: String? = null,
                          actionContext: Map<String, Any>? = null)
}

interface TestKitchenClient {
    fun getInstrument(name: String): Instrument
}

/** Event Platform: submits one event body to a stream. */
interface EventPlatformClient {
    fun submit(stream: String, body: JSONObject)
}

/** The account the app is using. `userId` is the `UserID` cookie of the wiki (0 when absent). */
interface AccountSession {
    val isLoggedIn: Boolean
    val isTemporaryAccount: Boolean
    fun userIdForWiki(authority: String): Int
}

/** A dialog or popup currently on screen. */
interface ShownDialog

interface DialogHost {
    val shown: ShownDialog?
    fun show(dialog: ShownDialog)
    fun dismiss(dialog: ShownDialog)
}

/** An activity started by the app, identified by its class name. */
interface HostedActivity {
    val activityName: String
    fun onBackPressed()
}

interface ActivityHost {
    val top: HostedActivity?

    /** Starts an activity that the app does not port (e.g. the description editor); [extras] are its intent extras. */
    fun startActivity(activityName: String, extras: Map<String, Any?>)

    /** Starts [activity] and delivers its result to [onResult] when it finishes. */
    fun startActivityForResult(activity: HostedActivity, extras: Map<String, Any?>,
                               onResult: (resultCode: Int, data: Map<String, Any?>) -> Unit)

    fun finish(activity: HostedActivity, resultCode: Int, data: Map<String, Any?>)
}

/** Platform UI: the external browser and snackbars (by string resource key). */
interface PlatformUi {
    fun visitInExternalBrowser(uri: String)
    fun showMessage(message: String)
}
