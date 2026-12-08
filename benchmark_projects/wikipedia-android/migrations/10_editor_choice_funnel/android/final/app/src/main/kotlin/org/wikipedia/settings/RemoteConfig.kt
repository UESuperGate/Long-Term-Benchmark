/* Port of settings/RemoteConfig.kt (r/50610): the `androidv1` section of the remote configuration. */
package org.wikipedia.settings

import org.json.JSONObject
import org.wikipedia.WikipediaApp

object RemoteConfig {
    class RemoteConfigAndroidV1(json: JSONObject) {
        val hybridSearchEnabled: Boolean? = json.optBooleanOrNull("hybridSearchEnabled")
        val hybridSearchLanguages: List<String>? = json.optJSONArray("hybridSearchLanguages")?.let { array ->
            (0 until array.length()).map { array.getString(it) }
        }
        val newArticlesWithinInterestEnabled: Boolean? = json.optBooleanOrNull("newArticlesWithinInterestEnabled")
        val visualEditorEnabled: Boolean? = json.optBooleanOrNull("visualEditorEnabled")
        val readAloudLeadSectionEnabled: Boolean? = json.optBooleanOrNull("readAloudLeadSectionEnabled")
    }

    class RemoteConfigImpl(json: JSONObject) {
        val androidv1: RemoteConfigAndroidV1? = json.optJSONObject("androidv1")?.let { RemoteConfigAndroidV1(it) }
    }

    val config: RemoteConfigImpl get() = RemoteConfigImpl(WikipediaApp.instance.remoteConfigStore.json)

    private fun JSONObject.optBooleanOrNull(key: String): Boolean? = if (has(key) && !isNull(key)) getBoolean(key) else null
}
