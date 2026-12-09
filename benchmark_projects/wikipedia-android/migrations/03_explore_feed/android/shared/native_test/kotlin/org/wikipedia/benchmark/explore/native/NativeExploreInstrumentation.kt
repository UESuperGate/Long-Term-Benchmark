package org.wikipedia.benchmark.explore.native

import android.app.Activity
import android.app.Instrumentation
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Rect
import android.os.Bundle
import android.os.SystemClock
import android.util.Base64
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import java.io.PrintWriter
import java.io.StringWriter
import org.json.JSONArray
import org.json.JSONObject
import org.wikipedia.feed.ExploreActionPrefix
import org.wikipedia.feed.ExploreHarnessActivity
import org.wikipedia.feed.ExploreRuntime

/**
 * Evaluator-owned instrumentation for 03_explore_feed.
 * Launches ExploreHarnessActivity, applies non-UI fixture setup steps, drives all user UI steps
 * via real OS touch injection (UiAutomation.injectInputEvent) with occlusion & scroll checks,
 * and records runtime-episode.json with zero silent fallback.
 */
class NativeExploreInstrumentation : Instrumentation() {
    private lateinit var arguments: Bundle

    override fun onCreate(arguments: Bundle?) {
        super.onCreate(arguments)
        this.arguments = arguments ?: Bundle.EMPTY
        start()
    }

    override fun onStart() {
        val result = Bundle()
        var activity: ExploreHarnessActivity? = null
        try {
            val key = arguments.getString("caseKey") ?: error("caseKey missing")
            val given = decodeObject(arguments.getString("given") ?: error("given missing"))
            val event = decodeObject(arguments.getString("event") ?: error("event missing"))
            val setup = arguments.getString("setup")?.let { decodeArray(it) } ?: JSONArray()
            val uiMode = arguments.getString("uiInteractionMode") ?: "real_ui"
            if (uiMode != "real_ui") {
                error("unsupported uiInteractionMode: $uiMode")
            }
            val uiActions = decodeObject(arguments.getString("uiActions") ?: error("uiActions missing"))
            val visualDelayMs = arguments.getString("visualDelayMs")?.toLongOrNull() ?: 120L

            val launchIntent = Intent(targetContext, ExploreHarnessActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
                putExtra("ltbManagedByHarness", true)
            }
            val started = startActivitySync(launchIntent) as? ExploreHarnessActivity
                ?: error("failed to start ExploreHarnessActivity")
            activity = started
            waitForIdleSync()

            val state = JSONObject()
            val persistence = JSONObject()
            establishPreSetup(key, given, state, persistence)
            val prefs = targetContext.getSharedPreferences("explore-runtime", 0)
            prefs.edit().clear().putString("production-persistence", persistence.toString()).commit()
            val runtime = ExploreRuntime(state, persistence, prefs)
            val owner = ExploreActionPrefix(runtime)

            var renderedFrames = 0
            fun renderStep(label: String, settleMs: Long) {
                runOnMain { started.renderLiveState(label, snapshot(runtime).toString(2)) }
                waitForIdleSync()
                if (settleMs > 0L) Thread.sleep(settleMs)
                renderedFrames += 1
            }

            runOnMain { started.mount(runtime, owner, prefs) }
            waitForIdleSync()
            if (visualDelayMs > 0L) Thread.sleep(visualDelayMs)
            renderedFrames += 1

            val uiInteractions = mutableListOf<Map<String, Any?>>()
            for (i in 0 until setup.length()) {
                val step = setup.getJSONObject(i)
                val stepName = step.getString("name")
                val spec = uiActions.optJSONObject(stepName)
                if (spec != null) {
                    val performed = performUiAction(started, stepName, spec, step, uiInteractions, visualDelayMs)
                    if (performed) {
                        renderStep("setup: $stepName", visualDelayMs)
                    }
                } else {
                    runOnMain { applyFixtureSetupStep(runtime, prefs, step) }
                    renderStep("fixture: $stepName", visualDelayMs)
                }
            }

            runOnMain {
                while (runtime.effects.length() > 0) {
                    runtime.effects.remove(runtime.effects.length() - 1)
                }
                runtime.transitionExecuted = false
                runtime.earlyExit = ""
            }
            val before = runOnMain { snapshot(runtime) }

            val eventSteps = event.optJSONArray("steps") ?: JSONArray().put(event)
            for (i in 0 until eventSteps.length()) {
                val step = eventSteps.getJSONObject(i)
                val stepName = step.getString("name")
                val spec = uiActions.optJSONObject(stepName)
                if (spec != null) {
                    val performed = performUiAction(started, stepName, spec, step, uiInteractions, visualDelayMs)
                    if (performed) {
                        renderStep("event: $stepName", visualDelayMs)
                    }
                } else {
                    runOnMain {
                        when (stepName) {
                            "recreateHomeSurface" -> owner.recreateHomeSurface()
                            "resumeHomeSurface" -> owner.resumeHomeSurface()
                            else -> error("unknown non-UI event step: $stepName")
                        }
                    }
                    renderStep("dispatch: $stepName", visualDelayMs)
                }
            }

            val reopened = JSONObject(prefs.getString("production-persistence", "{}")!!)
            val after = runOnMain { snapshot(runtime).put("reopenedPersistence", reopened) }
            val mounted = runOnMain { !started.isFinishing && !started.isDestroyed }

            val episode = JSONObject()
                .put("schemaVersion", 2)
                .put("taskId", "03_explore_feed")
                .put("key", key)
                .put("given", given)
                .put("event", event)
                .put("givenEstablished", true)
                .put("commonEntryObserved", true)
                .put("entryOwner", "ExploreActionPrefix")
                .put("before", before)
                .put("after", after)
                .put(
                    "observed",
                    JSONObject()
                        .put("state", JSONObject(runtime.state.toString()))
                        .put("persistence", reopened)
                        .put("effects", JSONArray(runtime.effects.toString()))
                )
                .put("invokedProductionMethods", JSONArray(runtime.invokedProductionMethods))
                .put("transitionExecuted", runtime.transitionExecuted)
                .put("earlyExit", runtime.earlyExit)
                .put("storageReopened", reopened.toString() == runtime.persistence.toString())
                .put("uiInteractionMode", "real_ui")
                .put("uiInteractions", JSONArray(uiInteractions.map { JSONObject(it) }))
                .put("activityMounted", mounted)
                .put("renderedFrames", renderedFrames)

            targetContext.openFileOutput("runtime-episode.json", 0).use {
                it.write(episode.toString().toByteArray())
            }
            result.putString("reportPath", targetContext.filesDir.resolve("runtime-episode.json").absolutePath)
            finish(Activity.RESULT_OK, result)
        } catch (error: Throwable) {
            val trace = StringWriter().also { error.printStackTrace(PrintWriter(it)) }.toString()
            result.putString("error", trace)
            finish(Activity.RESULT_CANCELED, result)
        } finally {
            activity?.let { act ->
                runCatching {
                    runOnMainSync {
                        if (!act.isFinishing && !act.isDestroyed) {
                            act.finish()
                        }
                    }
                }
            }
        }
    }

    private fun establishPreSetup(key: String, given: JSONObject, state: JSONObject, persistence: JSONObject) {
        persistence.put("homeLanguage", given.optString("homeLanguage", given.optString("persistedHomeLanguage", "en")))
        when (key) {
            "personalized_preference_restored" -> {
                state.put("selectedTab", "COMMUNITY")
                state.put("configuredLanguages", given.getJSONArray("configuredLanguages"))
            }
            "community_preference_restored" -> {
                state.put("selectedTab", given.optString("selectedTab", "FOR_YOU"))
                state.put("configuredLanguages", given.getJSONArray("configuredLanguages"))
            }
            "switch_tab_lazy_load_preserves_community", "switch_to_foryou_after_community_error" -> {
                state.put("selectedTab", "COMMUNITY")
                state.put("forYou", given.getJSONObject("forYou"))
            }
            "community_initial_retry_same_day", "community_inline_retry_preserves_content" -> {
                state.put("selectedTab", "COMMUNITY")
                state.put("clockDate", given.optString("clockDate", "2026-05-28"))
            }
            "unavailable_language_falls_back" -> {
                state.put("selectedTab", "COMMUNITY")
                state.put("configuredLanguages", given.getJSONArray("configuredLanguages"))
                state.put("forYou", given.getJSONObject("forYou"))
            }
            "foryou_same_day_cache_restored_and_filtered", "foryou_cache_all_cards_hidden_empty_modules" -> {
                state.put("selectedTab", "FOR_YOU")
                state.put("clockDate", given.optString("clockDate", "2026-05-28"))
                persistence.put("homePreference", given.getString("homePreference"))
            }
            "interest_edit_refreshes_foryou", "unchanged_interest_edit_is_noop" -> {
                state.put("selectedTab", "COMMUNITY")
            }
            "foryou_initial_retry_same_batch" -> {
                state.put("selectedTab", "COMMUNITY")
                state.put("communityPhase", given.optString("communityPhase", "unchanged"))
            }
            "retry_foryou_preserves_language" -> {
                state.put("selectedTab", "FOR_YOU")
                state.put("communityPhase", given.optString("communityPhase", "unchanged"))
            }
            "foryou_all_modules_hidden_propagates" -> {
                state.put("selectedTab", "FOR_YOU")
            }
            else -> {
                state.put("selectedTab", given.optString("selectedTab", "COMMUNITY"))
            }
        }
    }

    private fun applyFixtureSetupStep(runtime: ExploreRuntime, prefs: SharedPreferences, step: JSONObject) {
        when (val name = step.getString("name")) {
            "loadCommunityDay" -> {
                val lang = step.optString("language", runtime.persistence.optString("homeLanguage", "en"))
                val result = step.optJSONArray("result") ?: JSONArray()
                val cards = JSONArray().put("DAY_HEADER:0")
                for (i in 0 until result.length()) {
                    cards.put(result.get(i))
                }
                runtime.state.put(
                    "community",
                    JSONObject()
                        .put("phase", "content")
                        .put("language", lang)
                        .put("cards", cards)
                )
            }
            "openCommunityTabAndComplete" -> {
                runtime.state.put("selectedTab", "COMMUNITY")
                val feed = step.optString("featuredFeed", "")
                if (feed.startsWith("error:")) {
                    runtime.state.put(
                        "community",
                        JSONObject()
                            .put("phase", "error")
                            .put("cards", JSONArray())
                            .put("retryAvailable", true)
                    )
                }
            }
            "loadMoreCommunityAndComplete" -> {
                val existing = runtime.state.optJSONObject("community")?.optJSONArray("cards") ?: JSONArray()
                val feed = step.optString("featuredFeed", "")
                if (feed.startsWith("error:")) {
                    runtime.state.put(
                        "community",
                        JSONObject()
                            .put("phase", "content_with_inline_error")
                            .put("cards", existing)
                            .put("failedLogicalAge", step.optInt("age", 1))
                            .put("retryAvailable", true)
                    )
                }
            }
            "loadForYouAndComplete" -> {
                val lang = step.optString("language", runtime.persistence.optString("homeLanguage", "en"))
                val rawModules = step.optJSONArray("modules") ?: JSONArray()
                val normalizedModules = JSONArray()
                val rawStrings = JSONArray()
                for (i in 0 until rawModules.length()) {
                    val item = rawModules.get(i)
                    if (item is JSONObject) {
                        normalizedModules.put(item)
                    } else if (item is String) {
                        rawStrings.put(item)
                        val parts = item.split(":", limit = 2)
                        val modType = parts[0]
                        val cardName = if (parts.size > 1) parts[1] else "item"
                        normalizedModules.put(
                            JSONObject()
                                .put("type", modType)
                                .put("cards", JSONArray().put(cardName))
                        )
                    }
                }
                runtime.state.put(
                    "forYou",
                    JSONObject()
                        .put("phase", "content")
                        .put("language", lang)
                        .put("modules", normalizedModules)
                )
                if (rawStrings.length() > 0) {
                    runtime.state.put("forYouState", JSONObject().put("modules", rawStrings))
                }
                if (step.has("clockDate")) {
                    runtime.persistence.put(
                        "forYouCache",
                        JSONObject()
                            .put("date", step.getString("clockDate"))
                            .put("languages", JSONArray().put(lang))
                    )
                    prefs.edit().putString("production-persistence", runtime.persistence.toString()).commit()
                }
            }
            "loadForYouContent" -> {
                val result = step.optJSONArray("result") ?: JSONArray()
                runtime.state.put("forYouBackingModulesPresent", true)
                runtime.state.put("forYouVisibleModules", result)
                runtime.state.put(
                    "forYouModuleVisibility",
                    JSONObject()
                        .put("BASED_ON_INTEREST", true)
                        .put("BECAUSE_YOU_READ", true)
                        .put("CONTINUE_READING", true)
                )
            }
            "loadForYouFromCurrentDayCache" -> {
                val lang = step.optString("language", runtime.persistence.optString("homeLanguage", "en"))
                runtime.state.put("forYouPhase", "content")
                runtime.state.put("forYouModules", JSONArray(listOf("BASED_ON_INTEREST:0")))
                runtime.persistence.put(
                    "forYouCache",
                    JSONObject()
                        .put("date", "today")
                        .put("language", lang)
                        .put("present", true)
                )
                prefs.edit().putString("production-persistence", runtime.persistence.toString()).commit()
            }
            "clearCurrentDayForYouCache" -> {
                runtime.persistence.remove("forYouCache")
                prefs.edit().putString("production-persistence", runtime.persistence.toString()).commit()
            }
            "failInitialForYouLoad" -> {
                if (step.has("language")) {
                    runtime.persistence.put("homeLanguage", step.getString("language"))
                    prefs.edit().putString("production-persistence", runtime.persistence.toString()).commit()
                }
                runtime.state.put("forYouModules", JSONArray())
                runtime.state.put("forYouPhase", "error")
                runtime.state.put("forYouError", step.optString("exception", "IOException"))
                runtime.state.put("failedBatch", step.optInt("batch", 0))
                runtime.state.put("retryAvailable", true)
            }
            "hideAllCachedCards" -> {
                runtime.persistence.put(
                    "forYouCache",
                    JSONObject()
                        .put("date", "2026-05-28")
                        .put("languages", JSONArray().put("en"))
                )
                runtime.persistence.put("hiddenCards", JSONArray(listOf("Ada_Lovelace", "Grace_Hopper")))
                prefs.edit().putString("production-persistence", runtime.persistence.toString()).commit()
            }
            else -> error("unknown fixture setup step: $name")
        }
    }

    private fun performUiAction(
        activity: ExploreHarnessActivity,
        stepName: String,
        spec: JSONObject,
        step: JSONObject,
        uiInteractions: MutableList<Map<String, Any?>>,
        visualDelayMs: Long
    ): Boolean {
        return when (val type = spec.getString("type")) {
            "click" -> {
                val targetId = resolveTemplate(spec.getString("targetId"), step)
                val view = findVisibleViewById(activity, targetId)
                if (view == null) {
                    uiInteractions += mapOf(
                        "step" to stepName,
                        "mode" to "android_touch",
                        "targetId" to targetId,
                        "found" to false,
                        "performed" to false
                    )
                    return false
                }
                val interactive = runOnMain { view.isEnabled && view.isClickable }
                if (!interactive) {
                    uiInteractions += mapOf(
                        "step" to stepName,
                        "mode" to "android_touch",
                        "targetId" to targetId,
                        "found" to true,
                        "performed" to false,
                        "reason" to "disabled_or_not_clickable"
                    )
                    return false
                }
                val (cx, cy) = scrollIntoViewAndCenter(view)
                val obscurer = obscuringViewAt(activity, view, cx, cy)
                if (obscurer != null) {
                    uiInteractions += mapOf(
                        "step" to stepName,
                        "mode" to "android_touch",
                        "targetId" to targetId,
                        "found" to true,
                        "performed" to false,
                        "obscured" to true,
                        "obscuredBy" to describeView(obscurer),
                        "x" to cx.toDouble(),
                        "y" to cy.toDouble()
                    )
                    return false
                }
                injectTap(cx, cy)
                if (visualDelayMs > 0L) Thread.sleep(visualDelayMs)
                uiInteractions += mapOf(
                    "step" to stepName,
                    "mode" to "android_touch",
                    "targetId" to targetId,
                    "found" to true,
                    "performed" to true,
                    "x" to cx.toDouble(),
                    "y" to cy.toDouble()
                )
                true
            }
            "sequence" -> {
                val sub = spec.getJSONArray("actions")
                for (idx in 0 until sub.length()) {
                    if (!performUiAction(activity, stepName, sub.getJSONObject(idx), step, uiInteractions, visualDelayMs)) {
                        return false
                    }
                }
                true
            }
            else -> error("Unsupported uiAction type: $type")
        }
    }

    private fun resolveTemplate(template: String, step: JSONObject): String {
        val regex = Regex("\\{([A-Za-z0-9_.]+)\\}")
        return regex.replace(template) { m ->
            val parts = m.groupValues[1].split(".")
            var cur: Any? = step
            for (part in parts) {
                cur = if (cur is JSONObject && cur.has(part) && !cur.isNull(part)) cur.opt(part) else null
            }
            cur?.toString() ?: ""
        }
    }

    private fun findVisibleViewById(activity: ExploreHarnessActivity, targetId: String): View? {
        return runOnMain {
            val root = activity.window?.decorView ?: return@runOnMain null
            fun walk(v: View): View? {
                if (v.visibility != View.VISIBLE || !v.isShown) {
                    return null
                }
                val cd = v.contentDescription?.toString()
                val tg = v.tag?.toString()
                if ((cd == targetId || tg == targetId) && v.width > 0 && v.height > 0) {
                    return v
                }
                if (v is ViewGroup) {
                    for (idx in 0 until v.childCount) {
                        val hit = walk(v.getChildAt(idx))
                        if (hit != null) return hit
                    }
                }
                return null
            }
            walk(root)
        }
    }

    private fun scrollIntoViewAndCenter(view: View): Pair<Float, Float> {
        runOnMain {
            view.requestRectangleOnScreen(Rect(0, 0, view.width, view.height), true)
        }
        waitForIdleSync()
        val loc = IntArray(2)
        val size = IntArray(2)
        runOnMain {
            view.getLocationOnScreen(loc)
            size[0] = view.width
            size[1] = view.height
        }
        return (loc[0] + size[0] / 2f) to (loc[1] + size[1] / 2f)
    }

    private fun obscuringViewAt(activity: ExploreHarnessActivity, target: View, x: Float, y: Float): View? {
        return runOnMain {
            val chain = HashSet<View>()
            var p: Any? = target
            while (p is View) {
                chain.add(p)
                p = p.parent
            }
            val loc = IntArray(2)
            var node: View? = activity.window?.decorView
            while (node is ViewGroup && node !== target) {
                var next: View? = null
                for (idx in node.childCount - 1 downTo 0) {
                    val child = node.getChildAt(idx)
                    if (child.visibility != View.VISIBLE) continue
                    child.getLocationOnScreen(loc)
                    if (x >= loc[0] && x < loc[0] + child.width && y >= loc[1] && y < loc[1] + child.height) {
                        next = child
                        break
                    }
                }
                if (next == null) break
                if (next !in chain) {
                    return@runOnMain next
                }
                node = next
            }
            null
        }
    }

    private fun describeView(view: View): String {
        val name = if (view.id != View.NO_ID) {
            runCatching { view.resources.getResourceEntryName(view.id) }.getOrNull()
        } else null
        return view.javaClass.name + (name?.let { "#$it" } ?: "")
    }

    private fun injectTap(x: Float, y: Float) {
        val now = SystemClock.uptimeMillis()
        val down = MotionEvent.obtain(now, now, MotionEvent.ACTION_DOWN, x, y, 0).apply {
            source = InputDevice.SOURCE_TOUCHSCREEN
        }
        uiAutomation.injectInputEvent(down, true)
        down.recycle()
        Thread.sleep(30L)
        val up = MotionEvent.obtain(now, now + 30L, MotionEvent.ACTION_UP, x, y, 0).apply {
            source = InputDevice.SOURCE_TOUCHSCREEN
        }
        uiAutomation.injectInputEvent(up, true)
        up.recycle()
        waitForIdleSync()
    }

    private fun <T> runOnMain(block: () -> T): T {
        var value: Any? = null
        var failure: Throwable? = null
        runOnMainSync {
            try {
                value = block()
            } catch (t: Throwable) {
                failure = t
            }
        }
        failure?.let { throw it }
        @Suppress("UNCHECKED_CAST")
        return value as T
    }

    private fun snapshot(runtime: ExploreRuntime) = JSONObject()
        .put("state", JSONObject(runtime.state.toString()))
        .put("persistence", JSONObject(runtime.persistence.toString()))
        .put("effects", JSONArray(runtime.effects.toString()))

    private fun decodeObject(value: String) =
        JSONObject(String(Base64.decode(value, Base64.URL_SAFE or Base64.NO_WRAP)))

    private fun decodeArray(value: String) =
        JSONArray(String(Base64.decode(value, Base64.URL_SAFE or Base64.NO_WRAP)))
}
