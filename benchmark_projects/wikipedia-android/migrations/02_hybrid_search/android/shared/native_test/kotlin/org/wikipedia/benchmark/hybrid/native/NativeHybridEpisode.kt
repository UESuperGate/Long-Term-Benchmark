package org.wikipedia.benchmark.hybrid.native

import android.content.Context
import android.os.Bundle
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import org.json.JSONObject
import org.wikipedia.search.HybridHarnessActivity
import org.wikipedia.search.HybridSearchPageActionPrefix
import org.wikipedia.search.HybridSearchPageEffects
import org.wikipedia.search.HybridSearchPageSnapshot
import org.wikipedia.search.RuntimeFragmentLeaves
import org.wikipedia.search.RuntimeSearchLeaves
import org.wikipedia.settings.Prefs

object NativeHybridEpisode {
    fun run(options: Bundle, context: Context, bridge: HybridUiBridge): String = runBlocking {
        val key = options.getString("caseKey") ?: error("caseKey missing")
        RuntimeSearchLeaves.reset()
        configure(key)
        Prefs.attach(context)
        Prefs.reset()
        Prefs.isHybridSearchEnabled = true
        Prefs.reopen(context)

        val effectLeaf = RecordingPageEffects()
        val activity = RuntimeFragmentLeaves.activity as? HybridHarnessActivity
        val page = bridge.runOnMain {
            activity?.initPage(effectLeaf)
        } ?: HybridSearchPageActionPrefix(effectLeaf)
        val invoked = mutableListOf<String>()

        if (key != "enable_supported") {
            bridge.runOnMain { page.openHybridSearch() }
            invoked += "HybridSearchPageActionPrefix.openHybridSearch"
        }
        if (key in setOf("retry_recovers", "retry_partial_recovery", "feedback_mapping", "positive_feedback_second_item", "opt_out")) {
            bridge.runOnMain { page.submitSearch() }
            invoked += "HybridSearchPageActionPrefix.submitSearch>SearchResultsViewModel.loadHybridSearchResults"
            awaitSettled(page, bridge)
        }
        if (key == "retry_recovers") {
            configureRetry(lexicalError = false)
        } else if (key == "retry_partial_recovery") {
            configureRetry(lexicalError = true)
        }

        Prefs.reopen(context)
        val before = bridge.runOnMain { snapshot(page.snapshot()) }
        bridge.renderStep("mounted given", json(before), 60L)
        effectLeaf.clear()

        val givenJson = JSONObject().put("query", "Paris")
        val eventPayload = eventJson(key)
        val eventName = eventPayload.getString("name")
        val performed = bridge.performUiEvent(eventName, eventPayload, givenJson)
        val effects: List<Map<String, Any>>

        when (key) {
            "enable_supported" -> {
                if (performed) {
                    invoked += "HybridSearchPageActionPrefix.openHybridSearch"
                }
                effects = emptyList()
            }
            "concurrent_dispatch" -> {
                if (performed) {
                    invoked += "HybridSearchPageActionPrefix.submitSearch>SearchResultsViewModel.loadHybridSearchResults"
                    RuntimeSearchLeaves.awaitBothStarted()
                }
                val after = bridge.runOnMain { snapshot(page.snapshot()) }
                bridge.renderStep("step: $eventName", json(after), 40L)
                effects = RuntimeSearchLeaves.channelEffects()
                RuntimeSearchLeaves.releaseHeld()
                return@runBlocking episode(before, after, effects, invoked, effectLeaf, performed, bridge)
            }
            "retry_recovers" -> {
                if (performed) {
                    invoked += "HybridSearchPageActionPrefix.retry>SearchResultsViewModel.loadHybridSearchResults"
                    awaitSettled(page, bridge)
                }
                effects = RuntimeSearchLeaves.attemptEffects()
            }
            "retry_partial_recovery" -> {
                if (performed) {
                    invoked += "HybridSearchPageActionPrefix.retry>SearchResultsViewModel.loadHybridSearchResults"
                    awaitSettled(page, bridge)
                }
                effects = RuntimeSearchLeaves.attemptEffects()
            }
            "feedback_mapping" -> {
                if (performed) {
                    invoked += "HybridSearchPageActionPrefix.rateSemanticResult"
                }
                effects = effectLeaf.snapshot()
            }
            "positive_feedback_second_item" -> {
                if (performed) {
                    invoked += "HybridSearchPageActionPrefix.rateSemanticResult"
                }
                effects = effectLeaf.snapshot()
            }
            "opt_out" -> {
                if (performed) {
                    invoked += "HybridSearchPageActionPrefix.turnOffHybridSearch"
                }
                effects = effectLeaf.snapshot()
            }
            else -> {
                if (performed) {
                    invoked += "HybridSearchPageActionPrefix.submitSearch>SearchResultsViewModel.loadHybridSearchResults"
                    awaitSettled(page, bridge)
                }
                effects = if (key.startsWith("both_sources") ||
                    key in setOf("prefix_sufficient_skips_fulltext", "semantic_empty_response_notice")
                ) {
                    RuntimeSearchLeaves.operationEffects()
                } else {
                    RuntimeSearchLeaves.channelEffects()
                }
            }
        }

        Prefs.reopen(context)
        val after = bridge.runOnMain { snapshot(page.snapshot()) }
        bridge.renderStep("step: $eventName", json(after), 40L)
        episode(before, after, effects, invoked, effectLeaf, performed, bridge)
    }

    private fun eventJson(key: String): JSONObject = when (key) {
        "enable_supported" -> JSONObject().put("name", "openHybridSearch")
        "concurrent_dispatch" -> JSONObject().put("name", "submitSearch")
        "retry_recovers", "retry_partial_recovery" -> JSONObject().put("name", "retryAndComplete")
        "feedback_mapping" -> JSONObject()
            .put("name", "rateSemanticResult")
            .put("title", "History_of_Paris#Origins")
            .put("position", 0)
            .put("positive", false)
        "positive_feedback_second_item" -> JSONObject()
            .put("name", "rateSemanticResult")
            .put("title", "Paris_agreement#Background")
            .put("position", 1)
            .put("positive", true)
        "opt_out" -> JSONObject().put("name", "turnOffHybridSearch")
        else -> JSONObject().put("name", "submitSearchAndComplete")
    }

    private fun episode(
        before: Map<String, Any?>,
        after: Map<String, Any?>,
        effects: List<Map<String, Any>>,
        invoked: List<String>,
        effectLeaf: RecordingPageEffects,
        performed: Boolean,
        bridge: HybridUiBridge
    ): String {
        val observed = after.toMutableMap().also {
            it["effects"] = effects
            it["rawLeafCalls"] = RuntimeSearchLeaves.calls()
            it["pageLeafCalls"] = effectLeaf.snapshot()
        }
        return json(
            mapOf(
                "before" to before,
                "after" to after,
                "observed" to observed,
                "entryOwner" to "HybridSearchPageActionPrefix",
                "invokedProductionMethods" to invoked,
                "transitionExecuted" to performed,
                "storageReopened" to true,
                "uiInteractionMode" to "real_ui",
                "uiInteractions" to bridge.uiInteractions(),
                "activityMounted" to bridge.isActivityMounted(),
                "renderedFrames" to bridge.renderedFrames()
            )
        )
    }

    private fun configure(key: String) {
        RuntimeSearchLeaves.enabled = true
        RuntimeSearchLeaves.group = if (key == "both_sources_semantic_first") "semanticLexical" else "lexicalSemantic"
        when (key) {
            "enable_supported" -> RuntimeSearchLeaves.configure(emptyList(), emptyList(), emptyList(), false, false, false)
            "concurrent_dispatch" -> RuntimeSearchLeaves.configure(emptyList(), emptyList(), emptyList(), false, false, true)
            "both_sources_lexical_first" -> RuntimeSearchLeaves.configure(
                listOf("Paris", "Paris"), listOf("Paris", "Paris,_Texas"),
                listOf("History_of_Paris#Origins", "Paris_agreement#Background"), false, false, false
            )
            "both_sources_semantic_first" -> RuntimeSearchLeaves.configure(
                listOf("Paris"), emptyList(), listOf("History_of_Paris#Origins"), false, false, false
            )
            "lexical_failure_fallback" -> RuntimeSearchLeaves.configure(
                emptyList(), emptyList(), listOf("History_of_Paris#Origins"), true, false, false
            )
            "semantic_failure_fallback" -> RuntimeSearchLeaves.configure(
                listOf("Paris"), emptyList(), emptyList(), false, true, false
            )
            "both_fail", "retry_recovers", "retry_partial_recovery" -> RuntimeSearchLeaves.configure(
                emptyList(), emptyList(), emptyList(), true, true, false
            )
            "feedback_mapping", "opt_out" -> RuntimeSearchLeaves.configure(
                emptyList(), emptyList(), listOf("History_of_Paris#Origins"), false, false, false
            )
            "positive_feedback_second_item" -> RuntimeSearchLeaves.configure(
                emptyList(), emptyList(), listOf("History_of_Paris#Origins", "Paris_agreement#Background"), false, false, false
            )
            "prefix_sufficient_skips_fulltext" -> RuntimeSearchLeaves.configure(
                listOf("Paris", "Paris_commune", "Paris_Metro"), listOf("Should_Not_Run"), listOf("History_of_Paris#Origins"), false, false, false
            )
            "semantic_empty_response_notice" -> RuntimeSearchLeaves.configure(
                listOf("Paris"), listOf("Paris,_Texas", "Paris_Commune"), emptyList(), false, false, false
            )
            else -> error("unknown case $key")
        }
    }

    private fun configureRetry(lexicalError: Boolean) {
        RuntimeSearchLeaves.configure(
            prefix = listOf("Paris"),
            fullText = emptyList(),
            semantic = listOf("History_of_Paris#Origins"),
            lexicalError = lexicalError,
            semanticError = false,
            hold = false
        )
    }

    private suspend fun awaitSettled(page: HybridSearchPageActionPrefix, bridge: HybridUiBridge) {
        repeat(300) {
            val phase = bridge.runOnMain { page.snapshot().phase }
            if (phase != "loading") return
            delay(10)
        }
        error("production page and view model did not settle")
    }

    private fun snapshot(value: HybridSearchPageSnapshot): Map<String, Any?> = mapOf(
        "featureAvailable" to value.featureAvailable,
        "state" to linkedMapOf(
            "mode" to value.mode,
            "phase" to value.phase,
            "query" to value.query,
            "sections" to value.sections,
            "lexicalTitles" to value.lexicalTitles,
            "semanticTitles" to value.semanticTitles,
            "retryAvailable" to value.retryAvailable,
            "notice" to value.notice
        ),
        "persistence" to mapOf("hybridEnabled" to Prefs.isHybridSearchEnabled)
    )

    private class RecordingPageEffects : HybridSearchPageEffects {
        private val calls = mutableListOf<Map<String, Any>>()

        override fun submitFeedback(payload: Map<String, Any>) {
            calls += mapOf("leaf" to "feedback_transport", "payload" to payload)
        }

        override fun requestStandardSearch(query: String) {
            calls += mapOf("name" to "standard_search_requested", "query" to query)
        }

        fun clear() = calls.clear()
        fun snapshot(): List<Map<String, Any>> = calls.toList()
    }

    private fun json(value: Any?): String = when (value) {
        null -> "null"
        is String -> "\"${value.replace("\\", "\\\\").replace("\"", "\\\"")}\""
        is Number, is Boolean -> value.toString()
        is Map<*, *> -> value.entries.joinToString(prefix = "{", postfix = "}") { "${json(it.key.toString())}:${json(it.value)}" }
        is Iterable<*> -> value.joinToString(prefix = "[", postfix = "]") { json(it) }
        else -> error("unsupported JSON value ${value.javaClass}")
    }
}
