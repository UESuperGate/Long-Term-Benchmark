/*
 * Port of analytics/eventplatform/EditAttemptStepEvent.kt (r/50610). kotlinx.serialization is replaced by toJson(),
 * which produces the same body the serializer sends.
 */
package org.wikipedia.analytics.eventplatform

import org.json.JSONObject
import org.wikipedia.WikipediaApp
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.page.PageTitle

class EditAttemptStepEvent(
    private val wiki: String,
    private val event: EditAttemptStepInteractionEvent) {

    fun toJson(): JSONObject = JSONObject()
        .put("wiki", wiki)
        .put("event", event.toJson())

    companion object {
        const val INTERFACE_WIKITEXT = "wikitext"
        const val INTERFACE_OTHER = "other"

        const val STREAM_NAME = "eventlogging_EditAttemptStep"
        private const val INTEGRATION_ID = "app-android"

        fun logInit(pageTitle: PageTitle, editorInterface: String = INTERFACE_WIKITEXT, editCount: Int = -1) {
            submitEditAttemptEvent("init", editorInterface, pageTitle, editCount = editCount)
        }

        fun logSaveIntent(pageTitle: PageTitle, editorInterface: String = INTERFACE_WIKITEXT, editCount: Int = -1) {
            submitEditAttemptEvent("saveIntent", editorInterface, pageTitle, editCount = editCount)
        }

        fun logSaveAttempt(pageTitle: PageTitle, editorInterface: String = INTERFACE_WIKITEXT, editCount: Int = -1) {
            submitEditAttemptEvent("saveAttempt", editorInterface, pageTitle, editCount = editCount)
        }

        fun logSaveSuccess(pageTitle: PageTitle, revisionId: Long, editorInterface: String = INTERFACE_WIKITEXT, editCount: Int = -1) {
            submitEditAttemptEvent("saveSuccess", editorInterface, pageTitle, revisionId, editCount = editCount)
        }

        fun logSaveFailure(pageTitle: PageTitle, editorInterface: String = INTERFACE_WIKITEXT, editCount: Int = -1) {
            submitEditAttemptEvent("saveFailure", editorInterface, pageTitle, editCount = editCount)
        }

        fun logAbort(pageTitle: PageTitle, editorInterface: String = INTERFACE_WIKITEXT, editCount: Int = -1) {
            submitEditAttemptEvent("abort", editorInterface, pageTitle, editCount = editCount)
        }

        private fun submitEditAttemptEvent(action: String, editorInterface: String, pageTitle: PageTitle, revisionId: Long? = null, editCount: Int = -1) {
            val app = WikipediaApp.instance
            val event = EditAttemptStepEvent(
                wiki = pageTitle.wikiSite.dbName(),
                event = EditAttemptStepInteractionEvent(
                    action = action,
                    app_install_id = app.appInstallID,
                    editing_session_id = "",
                    editor_interface = editorInterface,
                    integration = INTEGRATION_ID,
                    mw_version = "",
                    platform = app.deviceType.lowercase(),
                    user_editcount = editCount,
                    user_id = getUserIdForWikiSite(pageTitle.wikiSite),
                    is_anon = !app.account.isLoggedIn,
                    user_is_temp = app.account.isTemporaryAccount,
                    version = 1,
                    page_title = pageTitle.prefixedText,
                    page_ns = pageTitle.namespaceCode(),
                    revision_id = revisionId
                )
            )
            app.eventPlatformClient.submit(STREAM_NAME, event.toJson())
        }

        private fun getUserIdForWikiSite(wikiSite: WikiSite): Int {
            val account = WikipediaApp.instance.account
            return if (account.isLoggedIn) account.userIdForWiki(wikiSite.authority()) else 0
        }
    }
}

@Suppress("PropertyName")
class EditAttemptStepInteractionEvent(private val action: String,
                                      private val app_install_id: String,
                                      private val editing_session_id: String,
                                      private val editor_interface: String,
                                      private val integration: String,
                                      private val mw_version: String,
                                      private val platform: String,
                                      private val user_editcount: Int,
                                      private val user_id: Int,
                                      private val is_anon: Boolean,
                                      private val user_is_temp: Boolean,
                                      private val version: Int,
                                      private val page_title: String,
                                      private val page_ns: Int,
                                      private val revision_id: Long? = null) {
    fun toJson(): JSONObject = JSONObject()
        .put("action", action)
        .put("app_install_id", app_install_id)
        .put("editing_session_id", editing_session_id)
        .put("editor_interface", editor_interface)
        .put("integration", integration)
        .put("mw_version", mw_version)
        .put("platform", platform)
        .put("user_editcount", user_editcount)
        .put("user_id", user_id)
        .put("is_anon", is_anon)
        .put("user_is_temp", user_is_temp)
        .put("version", version)
        .put("page_title", page_title)
        .put("page_ns", page_ns)
        .put("revision_id", revision_id ?: JSONObject.NULL)
}
