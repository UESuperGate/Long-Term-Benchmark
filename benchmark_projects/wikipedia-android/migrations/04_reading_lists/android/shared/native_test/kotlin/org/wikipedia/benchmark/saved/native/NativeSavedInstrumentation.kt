package org.wikipedia.benchmark.saved.native

import android.app.Activity
import android.app.Instrumentation
import android.content.Context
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
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import java.io.PrintWriter
import java.io.StringWriter
import org.json.JSONArray
import org.json.JSONObject
import org.wikipedia.readinglist.SavedActionPrefix
import org.wikipedia.readinglist.SavedHarnessActivity
import org.wikipedia.readinglist.SavedRuntime

/**
 * Evaluator-owned instrumentation for 04_reading_lists.
 * Launches SavedHarnessActivity, applies non-UI fixture setup steps, drives all user UI steps
 * via real OS touch/input injection (UiAutomation.injectInputEvent) with occlusion & scroll checks,
 * and records runtime-episode.json with zero silent fallback.
 */
class NativeSavedInstrumentation : Instrumentation() {
    private lateinit var arguments: Bundle

    override fun onCreate(arguments: Bundle?) {
        super.onCreate(arguments)
        this.arguments = arguments ?: Bundle.EMPTY
        start()
    }

    override fun onStart() {
        val result = Bundle()
        var activity: SavedHarnessActivity? = null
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

            val launchIntent = Intent(targetContext, SavedHarnessActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
                putExtra("ltbManagedByHarness", true)
            }
            val started = startActivitySync(launchIntent) as? SavedHarnessActivity
                ?: error("failed to start SavedHarnessActivity")
            activity = started
            waitForIdleSync()

            val state = JSONObject()
            val persistence = JSONObject()
            establishPreSetup(key, given, state, persistence)
            val prefs = targetContext.getSharedPreferences("saved-runtime", 0)
            prefs.edit().clear().putString("production-persistence", persistence.toString()).commit()
            val runtime = SavedRuntime(state, persistence, prefs)
            val owner = SavedActionPrefix(runtime)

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
                    val performed = performUiAction(started, stepName, spec, step, given, uiInteractions, visualDelayMs)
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
                    val performed = performUiAction(started, stepName, spec, step, given, uiInteractions, visualDelayMs)
                    if (performed) {
                        renderStep("event: $stepName", visualDelayMs)
                    }
                } else {
                    error("unknown non-UI event step: $stepName")
                }
            }

            val reopened = JSONObject(prefs.getString("production-persistence", "{}")!!)
            val after = runOnMain { snapshot(runtime).put("reopenedPersistence", reopened) }
            val mounted = runOnMain { !started.isFinishing && !started.isDestroyed }

            val episode = JSONObject()
                .put("schemaVersion", 2)
                .put("taskId", "04_reading_lists")
                .put("key", key)
                .put("given", given)
                .put("event", event)
                .put("givenEstablished", true)
                .put("commonEntryObserved", true)
                .put("entryOwner", "SavedActionPrefix")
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
        state.put("selectedTab", given.optString("selectedTab", "ALL_ARTICLES"))
        when (key) {
            "all_articles_deduplicates_memberships" -> {
                state.put(
                    "pendingSaveCollections",
                    JSONObject()
                        .put("en:Ada_Lovelace", JSONArray(listOf("Saved", "People")))
                        .put("en:Paris", JSONArray(listOf("Saved")))
                        .put("fr:Paris", JSONArray(listOf("Places")))
                )
                state.put(
                    "roomLists",
                    JSONArray().put(JSONObject().put("title", "Saved").put("isDefault", true).put("articles", JSONArray()))
                )
            }
            "collections_tab_uses_own_sort_and_excludes_default" -> {
                state.put(
                    "roomLists",
                    JSONArray().put(JSONObject().put("title", "Saved").put("isDefault", true).put("articles", JSONArray()))
                )
            }
            "all_articles_search_is_debounced_and_scoped", "search_before_debounce_returns_empty" -> {
                state.put(
                    "sourceArticleRows",
                    JSONArray()
                        .put(JSONObject().put("article", "en:Cafe").put("displayTitle", "Café"))
                        .put(JSONObject().put("article", "en:Tea").put("displayTitle", "Tea"))
                )
                state.put("searchDebounceMillis", given.optInt("searchDebounceMillis", 150))
            }
            "default_only_filter_uses_all_memberships" -> {
                state.put("articleMemberships", JSONObject())
            }
            "select_all_targets_visible_deduplicated_rows", "select_all_empty_visible_rows" -> {
                state.put("visibleArticleRows", given.getJSONArray("visibleArticleRows"))
                if (given.has("hiddenByFilter")) {
                    state.put("hiddenByFilter", given.getJSONArray("hiddenByFilter"))
                }
            }
            "offline_redirect_failure_saves_original_and_propagates" -> {
                state.put("article", given.getJSONObject("article"))
                state.put("redirectMetadataHttp", given.optString("redirectMetadataHttp", "error:io"))
                persistence.put("memberships", given.optJSONArray("memberships") ?: JSONArray())
            }
            "cancel_named_unsave_is_noop" -> {
                state.put(
                    "pendingSaveCollections",
                    JSONObject().put("en:Ada_Lovelace", JSONArray(listOf("Saved", "People")))
                )
                persistence.put("memberships", given.getJSONArray("memberships"))
            }
            "delete_deduplicated_article_undo_restores_memberships" -> {
                state.put(
                    "pendingSaveCollections",
                    JSONObject()
                        .put("en:Ada_Lovelace", JSONArray(listOf("Saved", "People")))
                        .put("en:Grace_Hopper", JSONArray(listOf("Saved")))
                )
                state.put(
                    "roomLists",
                    JSONArray().put(JSONObject().put("title", "Saved").put("isDefault", true).put("articles", JSONArray()))
                )
            }
            "missing_collection_toggle_is_noop" -> {
                state.put("article", given.getString("article"))
                state.put(
                    "pendingSaveCollections",
                    JSONObject().put("en:Ada_Lovelace", JSONArray(listOf("Saved")))
                )
                persistence.put("memberships", given.getJSONArray("memberships"))
                persistence.put("roomCollections", given.getJSONArray("roomCollections"))
            }
            "login_then_refresh_retries_sync_to_completion" -> {
                state.put("accountStatus", "signed_out")
                state.put("syncReminderEnabled", true)
                state.put("isRefreshing", given.getBoolean("isRefreshing"))
                state.put("onboarding", given.getString("onboarding"))
                state.put("articleRows", given.getJSONArray("articleRows"))
                persistence.put("readingListSyncEnabled", given.getBoolean("readingListSyncEnabled"))
            }
            "empty_surface_after_sync_clears_rows" -> {
                state.put("roomLists", JSONArray())
            }
            "sync_retry_from_collections_switches_to_all_articles" -> {
                state.put("selectedTab", "ALL_ARTICLES")
                state.put("articleRows", given.getJSONArray("articleRows"))
                state.put("account", given.getJSONObject("account"))
                state.put("previousRefreshAttempt", given.getJSONObject("previousRefreshAttempt"))
                state.put("isRefreshing", given.getBoolean("isRefreshing"))
                state.put("onboarding", given.getString("onboarding"))
                state.put("nextSyncCompletion", given.getString("nextSyncCompletion"))
                persistence.put("readingListSyncEnabled", given.getBoolean("readingListSyncEnabled"))
            }
        }
    }

    private fun applyFixtureSetupStep(runtime: SavedRuntime, prefs: SharedPreferences, step: JSONObject) {
        when (val name = step.getString("name")) {
            "createCollection" -> {
                val title = step.getString("title")
                val collectionId = "observed-created-$title-id"
                val roomLists = runtime.state.optJSONArray("roomLists") ?: JSONArray()
                var exists = false
                for (i in 0 until roomLists.length()) {
                    if (roomLists.optJSONObject(i)?.optString("title") == title) {
                        exists = true
                        break
                    }
                }
                if (!exists) {
                    roomLists.put(JSONObject().put("title", title).put("isDefault", false).put("articles", JSONArray()))
                    runtime.state.put("roomLists", roomLists)
                }
                val cols = runtime.persistence.optJSONArray("roomCollections") ?: JSONArray()
                var colExists = false
                for (i in 0 until cols.length()) {
                    if (cols.optJSONObject(i)?.optString("title") == title) {
                        colExists = true
                        break
                    }
                }
                if (!colExists) {
                    cols.put(JSONObject().put("title", title).put("isDefault", false).put("collectionId", collectionId))
                    runtime.persistence.put("roomCollections", cols)
                    prefs.edit().putString("production-persistence", runtime.persistence.toString()).commit()
                }
            }
            "recreateSavedSurface" -> {
                runtime.state.put("selectedTab", "ALL_ARTICLES")
            }
            "addArticleMemberships" -> {
                val article = step.getString("article")
                val cols = step.getJSONArray("collections")
                val memberships = runtime.state.optJSONObject("articleMemberships") ?: JSONObject()
                memberships.put(article, JSONArray(cols.toString()))
                runtime.state.put("articleMemberships", memberships)
            }
            "completeReadingListSyncRemovingCollection" -> {
                val targetTitle = step.optString("collectionRef", "").removePrefix("created:")
                val cols = runtime.persistence.optJSONArray("roomCollections") ?: JSONArray()
                val keptCols = JSONArray()
                for (i in 0 until cols.length()) {
                    val item = cols.optJSONObject(i) ?: continue
                    if (item.optString("title") != targetTitle) {
                        keptCols.put(item)
                    }
                }
                runtime.persistence.put("roomCollections", keptCols)
                val roomLists = runtime.state.optJSONArray("roomLists") ?: JSONArray()
                val keptLists = JSONArray()
                for (i in 0 until roomLists.length()) {
                    val item = roomLists.optJSONObject(i) ?: continue
                    if (item.optString("title") != targetTitle) {
                        keptLists.put(item)
                    }
                }
                runtime.state.put("roomLists", keptLists)
                prefs.edit().putString("production-persistence", runtime.persistence.toString()).commit()
            }
            "completePermanentAccountLogin" -> {
                val userName = step.optString("userName", "Ada")
                runtime.state.put("accountStatus", "logged_in")
                runtime.state.put(
                    "account",
                    JSONObject().put("isLoggedIn", true).put("isTemporary", false).put("userName", userName)
                )
            }
            "holdNextReadingListSyncCompletion" -> {
                runtime.state.put("nextSyncCompletion", "held")
                if (step.has("incomingMemberships")) {
                    runtime.state.put("incomingMemberships", step.getJSONObject("incomingMemberships"))
                }
            }
            "completeSyncWithEmptyLists" -> {
                runtime.state.put(
                    "roomLists",
                    JSONArray().put(JSONObject().put("title", "Saved").put("isDefault", true).put("articles", JSONArray()))
                )
            }
            else -> error("unknown fixture setup step: $name")
        }
    }

    private fun performUiAction(
        activity: SavedHarnessActivity,
        stepName: String,
        spec: JSONObject,
        step: JSONObject,
        given: JSONObject,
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
            "inputText" -> {
                val targetId = resolveTemplate(spec.getString("targetId"), step)
                val field = spec.getString("field")
                val text = if (step.has(field) && !step.isNull(field)) {
                    step.optString(field, "")
                } else {
                    given.optString(field, "")
                }
                val view = findVisibleViewById(activity, targetId)
                if (view !is EditText) {
                    uiInteractions += mapOf(
                        "step" to stepName,
                        "mode" to "android_input",
                        "targetId" to targetId,
                        "found" to false,
                        "performed" to false
                    )
                    return false
                }
                val (cx, cy) = scrollIntoViewAndCenter(view)
                obscuringViewAt(activity, view, cx, cy)?.let {
                    uiInteractions += mapOf(
                        "step" to stepName,
                        "mode" to "android_input",
                        "targetId" to targetId,
                        "found" to true,
                        "performed" to false,
                        "obscured" to true,
                        "obscuredBy" to describeView(it),
                        "x" to cx.toDouble(),
                        "y" to cy.toDouble()
                    )
                    return false
                }
                injectTap(cx, cy)
                val latestView = (findVisibleViewById(activity, targetId) as? EditText) ?: view
                runOnMain {
                    latestView.requestFocus()
                    latestView.setText(text)
                    latestView.setSelection(latestView.text?.length ?: 0)
                    val imm = activity.getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
                    imm?.hideSoftInputFromWindow(latestView.windowToken, 0)
                }
                waitForIdleSync()
                if (visualDelayMs > 0L) Thread.sleep(visualDelayMs)
                uiInteractions += mapOf(
                    "step" to stepName,
                    "mode" to "android_input",
                    "targetId" to targetId,
                    "found" to true,
                    "performed" to true,
                    "x" to cx.toDouble(),
                    "y" to cy.toDouble(),
                    "textLength" to text.length
                )
                true
            }
            "key" -> {
                val keyName = spec.getString("keyCode")
                val code = when (keyName) {
                    "BACK" -> KeyEvent.KEYCODE_BACK
                    "DEL" -> KeyEvent.KEYCODE_DEL
                    "ENTER" -> KeyEvent.KEYCODE_ENTER
                    else -> error("Unsupported keyCode: $keyName")
                }
                injectKey(code)
                if (visualDelayMs > 0L) Thread.sleep(visualDelayMs)
                uiInteractions += mapOf(
                    "step" to stepName,
                    "mode" to "android_key",
                    "keyCode" to keyName,
                    "found" to true,
                    "performed" to true
                )
                true
            }
            "sequence" -> {
                val sub = spec.getJSONArray("actions")
                for (idx in 0 until sub.length()) {
                    if (!performUiAction(activity, stepName, sub.getJSONObject(idx), step, given, uiInteractions, visualDelayMs)) {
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

    private fun findVisibleViewById(activity: SavedHarnessActivity, targetId: String): View? {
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

    private fun obscuringViewAt(activity: SavedHarnessActivity, target: View, x: Float, y: Float): View? {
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

    private fun injectKey(keyCode: Int) {
        val now = SystemClock.uptimeMillis()
        val down = KeyEvent(now, now, KeyEvent.ACTION_DOWN, keyCode, 0)
        val up = KeyEvent(now, now + 20L, KeyEvent.ACTION_UP, keyCode, 0)
        uiAutomation.injectInputEvent(down, true)
        Thread.sleep(20L)
        uiAutomation.injectInputEvent(up, true)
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

    private fun snapshot(runtime: SavedRuntime) = JSONObject()
        .put("state", JSONObject(runtime.state.toString()))
        .put("persistence", JSONObject(runtime.persistence.toString()))
        .put("effects", JSONArray(runtime.effects.toString()))

    private fun decodeObject(value: String) =
        JSONObject(String(Base64.decode(value, Base64.URL_SAFE or Base64.NO_WRAP)))

    private fun decodeArray(value: String) =
        JSONArray(String(Base64.decode(value, Base64.URL_SAFE or Base64.NO_WRAP)))
}
