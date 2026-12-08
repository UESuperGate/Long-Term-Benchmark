/*
 * Port of analytics/eventplatform/EditAttemptStepEvent.kt (r/50600). kotlinx.serialization is replaced by toJson(),
 * which produces the same body the serializer sends.
 */
package org.wikipedia.analytics.eventplatform

import org.json.JSONObject
import org.wikipedia.WikipediaApp
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.page.PageTitle

class EditAttemptStepEvent(private val event: EditAttemptStepInteractionEvent) {

    fun toJson(): JSONObject = JSONObject()
        .put("event", event.toJson())

    companion object {
        const val INTERFACE_WIKITEXT = "wikitext"
        const val INTERFACE_OTHER = "other"

        const val STREAM_NAME = "eventlogging_EditAttemptStep"
        private const val INTEGRATION_ID = "app-android"

        fun logInit(pageTitle: PageTitle, editorInterface: String = INTERFACE_WIKITEXT) {
            submitEditAttemptEvent("init", editorInterface, pageTitle)
        }

        fun logSaveIntent(pageTitle: PageTitle, editorInterface: String = INTERFACE_WIKITEXT) {
            submitEditAttemptEvent("saveIntent", editorInterface, pageTitle)
        }

        fun logSaveAttempt(pageTitle: PageTitle, editorInterface: String = INTERFACE_WIKITEXT) {
            submitEditAttemptEvent("saveAttempt", editorInterface, pageTitle)
        }

        fun logSaveSuccess(pageTitle: PageTitle, revisionId: Long, editorInterface: String = INTERFACE_WIKITEXT) {
            submitEditAttemptEvent("saveSuccess", editorInterface, pageTitle, revisionId)
        }

        fun logSaveFailure(pageTitle: PageTitle, editorInterface: String = INTERFACE_WIKITEXT) {
            submitEditAttemptEvent("saveFailure", editorInterface, pageTitle)
        }

        private fun submitEditAttemptEvent(action: String, editorInterface: String, pageTitle: PageTitle, revisionId: Long? = null) {
            val app = WikipediaApp.instance
            app.eventPlatformClient.submit(STREAM_NAME, EditAttemptStepEvent(EditAttemptStepInteractionEvent(action,
                app.appInstallID, "", editorInterface,
                INTEGRATION_ID, "", app.deviceType.lowercase(), 0, getUserIdForWikiSite(pageTitle.wikiSite),
                !app.account.isLoggedIn, app.account.isTemporaryAccount, 1, pageTitle.prefixedText,
                pageTitle.namespaceCode(), revisionId, pageTitle.wikiSite.dbName())).toJson())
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
                                      private val revision_id: Long? = null,
                                      private val wiki: String) {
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
        .put("wiki", wiki)
}
