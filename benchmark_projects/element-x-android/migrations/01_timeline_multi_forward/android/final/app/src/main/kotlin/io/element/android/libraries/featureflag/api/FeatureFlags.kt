/*
 * Port of libraries/featureflag/api (Element X Android v26.10.1), reduced to the flags this screen reads.
 */
package io.element.android.libraries.featureflag.api

enum class FeatureFlags(val key: String, val defaultValue: Boolean) {
    NewTimelineEventRenderer("feature.new_timeline_event_renderer", false),
    MessageMultiSelect("feature.message_multi_select", false),
}

interface FeatureFlagService {
    fun isFeatureEnabled(flag: FeatureFlags): Boolean

    /** Registers [listener], called with the new value whenever [flag] changes. */
    fun observe(flag: FeatureFlags, listener: (Boolean) -> Unit)
}
