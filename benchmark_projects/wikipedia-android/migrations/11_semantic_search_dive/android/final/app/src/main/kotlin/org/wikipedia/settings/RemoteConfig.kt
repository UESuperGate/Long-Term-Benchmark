/* Port of settings/RemoteConfig.kt (r/50616): the `androidv1` section of the remote configuration. */
package org.wikipedia.settings

import org.json.JSONObject
import org.wikipedia.WikipediaApp

object RemoteConfig {
    class RemoteConfigAndroidV1(json: JSONObject) {
        val semanticSearchEnabledv2: Boolean? = json.optBooleanOrNull("semanticSearchEnabledv2")
        val semanticSearchLanguagesv2: List<String>? = json.optJSONArray("semanticSearchLanguagesv2")?.let { array ->
            (0 until array.length()).map { array.getString(it) }
        }
    }

    class RemoteConfigImpl(json: JSONObject) {
        val androidv1: RemoteConfigAndroidV1? = json.optJSONObject("androidv1")?.let { RemoteConfigAndroidV1(it) }
    }

    val config: RemoteConfigImpl get() = RemoteConfigImpl(WikipediaApp.instance.remoteConfigStore.json)

    private fun JSONObject.optBooleanOrNull(key: String): Boolean? = if (has(key) && !isNull(key)) getBoolean(key) else null
}
