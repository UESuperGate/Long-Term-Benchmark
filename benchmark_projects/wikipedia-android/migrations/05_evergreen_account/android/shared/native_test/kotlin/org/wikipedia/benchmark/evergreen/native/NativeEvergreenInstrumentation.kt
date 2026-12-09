package org.wikipedia.benchmark.evergreen.native

import android.app.Instrumentation
import android.content.Intent
import android.graphics.Rect
import android.os.Bundle
import android.os.SystemClock
import android.util.Base64
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.EditText
import org.json.JSONArray
import org.json.JSONObject
import org.wikipedia.evergreen.BenchmarkActivity
import org.wikipedia.evergreen.EvergreenPageOwner

/**
 * Evaluator-owned instrumentation for 05_evergreen_account.
 * Launches BenchmarkActivity via startActivitySync, mounts fixture given state,
 * drives user UI actions via real OS touch/key injection (UiAutomation.injectInputEvent)
 * with scrollIntoViewAndCenter and obscuringViewAt checks (zero silent fallback),
 * and dispatches non-UI lifecycle/external steps on the Activity/owner boundary.
 */
class NativeEvergreenInstrumentation : Instrumentation() {
    private lateinit var arguments: Bundle

    override fun onCreate(arguments: Bundle?) {
        super.onCreate(arguments)
        this.arguments = arguments ?: Bundle.EMPTY
        start()
    }

    override fun onStart() {
        var activity: BenchmarkActivity? = null
        try {
            val caseKey = arguments.getString("caseKey") ?: error("caseKey missing")
            val given = decode(arguments.getString("given") ?: error("given missing"))
            val event = decode(arguments.getString("event") ?: error("event missing"))
            val uiMode = arguments.getString("uiInteractionMode") ?: "real_ui"
            if (uiMode != "real_ui") {
                error("unsupported uiInteractionMode: $uiMode")
            }
            val uiActionsRaw = arguments.getString("uiActions")
                ?: error("uiActions instrumentation argument missing")
            val uiActions = decode(uiActionsRaw)
            val visualDelayMs = arguments.getString("visualDelayMs")?.toLongOrNull() ?: 120L

            val runtimeGiven = JSONObject(given.toString())
            if (given.optBoolean("ordinaryLaunchEligibility")) {
                runtimeGiven.put("clockDate", "2026-09-02")
                runtimeGiven.put("distinctReadingDays", JSONArray().put("2026-08-25").put("2026-08-26"))
            }

            val prefs = targetContext.getSharedPreferences(EvergreenPageOwner.PREFS, 0)
            val edit = prefs.edit().clear().putInt("impressions", given.optInt("impressions", 0))
            if (given.has("lastImpressionDate")) {
                edit.putString("lastImpressionDate", given.optString("lastImpressionDate"))
            }
            edit.commit()

            val intent = Intent()
                .setClassName(targetContext.packageName, "org.wikipedia.evergreen.BenchmarkActivity")
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
                .putExtra("ltbManagedByHarness", true)
            val started = startActivitySync(intent) as? BenchmarkActivity
                ?: error("failed to start BenchmarkActivity")
            activity = started
            waitForIdleSync()

            runOnMainSync { started.prepare(runtimeGiven) }
            waitForIdleSync()
            val before = runOnMainValue { started.pageOwner.snapshot() }
            var renderedFrames = 1
            runOnMainSync { started.renderLiveState("mounted given", before.toString()) }
            waitForIdleSync()
            if (visualDelayMs > 0L) {
                Thread.sleep(visualDelayMs)
            }

            val positiveControl = if (given.optBoolean("ordinaryLaunchEligibility")) {
                runOnMainValue { started.pageOwner.ordinaryLaunchWouldShow() }
            } else {
                null
            }

            val steps = event.optJSONArray("steps") ?: JSONArray().put(event)
            val dispatched = JSONArray()
            val uiInteractions = JSONArray()

            for (i in 0 until steps.length()) {
                val step = steps.getJSONObject(i)
                val stepName = step.getString("name")
                dispatched.put(JSONObject().put("name", stepName))
                val actionSpec = uiActions.optJSONObject(stepName)
                if (actionSpec != null) {
                    val performed = performUiAction(started, stepName, actionSpec, step, uiInteractions, visualDelayMs)
                    if (performed) {
                        renderedFrames += 1
                        val snap = runOnMainValue { started.pageOwner.snapshot() }
                        runOnMainSync { started.renderLiveState("ui: $stepName", snap.toString()) }
                        waitForIdleSync()
                    }
                } else {
                    runOnMainSync { started.dispatch(step) }
                    waitForIdleSync()
                    renderedFrames += 1
                    val snap = runOnMainValue { started.pageOwner.snapshot() }
                    runOnMainSync {
                        started.renderLiveState("step ${i + 1}/${steps.length()}: $stepName", snap.toString())
                    }
                    waitForIdleSync()
                    if (visualDelayMs > 0L) {
                        Thread.sleep(visualDelayMs)
                    }
                }
            }

            val after = runOnMainValue { started.pageOwner.snapshot() }
            val reopened = JSONObject()
                .put("impressions", prefs.getInt("impressions", 0))
                .put("lastImpressionDate", prefs.getString("lastImpressionDate", ""))
            val activityMounted = !started.isFinishing && !started.isDestroyed

            val episode = JSONObject()
                .put("schemaVersion", 2)
                .put("taskId", "05_evergreen_account")
                .put("caseKey", caseKey)
                .put("given", given)
                .put("event", event)
                .put("givenEstablished", true)
                .put("commonEntryObserved", true)
                .put("entryOwner", "BenchmarkActivity.EvergreenPageOwner")
                .put("activityMounted", activityMounted)
                .put("renderedFrames", renderedFrames)
                .put("uiInteractionMode", "real_ui")
                .put("uiInteractions", uiInteractions)
                .put("dispatched", dispatched)
                .put("before", before)
                .put("after", after)
                .put("observed", after)
                .put("invokedProductionMethods", after.optJSONArray("invokedProductionMethods"))
                .put("transitionExecuted", true)
                .put("earlyExit", false)
                .put("storageReopened", after.getJSONObject("persistence").toString() == reopened.toString())
            positiveControl?.let { episode.put("ordinaryLaunchPositiveControl", it) }

            targetContext.openFileOutput("runtime-episode.json", 0).use {
                it.write(episode.toString().toByteArray())
            }
            runOnMainSync { started.finish() }
            finish(0, Bundle())
        } catch (t: Throwable) {
            activity?.let { act ->
                runCatching {
                    runOnMainSync {
                        if (!act.isFinishing && !act.isDestroyed) {
                            act.finish()
                        }
                    }
                }
            }
            val bundle = Bundle()
            bundle.putString("error", t.toString())
            finish(1, bundle)
        }
    }

    private fun performUiAction(
        activity: BenchmarkActivity,
        stepName: String,
        spec: JSONObject,
        step: JSONObject,
        uiInteractions: JSONArray,
        visualDelayMs: Long
    ): Boolean {
        return when (val type = spec.getString("type")) {
            "click" -> {
                val targetId = resolveTemplate(spec.getString("targetId"), step)
                val view = findVisibleViewById(activity, targetId)
                if (view == null) {
                    uiInteractions.put(
                        JSONObject()
                            .put("step", stepName)
                            .put("mode", "android_touch")
                            .put("targetId", targetId)
                            .put("found", false)
                            .put("performed", false)
                    )
                    return false
                }
                if (!isViewInteractive(view, false)) {
                    uiInteractions.put(
                        JSONObject()
                            .put("step", stepName)
                            .put("mode", "android_touch")
                            .put("targetId", targetId)
                            .put("found", true)
                            .put("performed", false)
                            .put("reason", "disabled_or_not_clickable")
                    )
                    return false
                }
                val (cx, cy) = scrollIntoViewAndCenter(view)
                obscuringViewAt(activity, view, cx, cy)?.let {
                    return recordObscured(uiInteractions, stepName, "android_touch", targetId, cx, cy, it)
                }
                injectTap(cx, cy)
                if (visualDelayMs > 0L) Thread.sleep(visualDelayMs)
                uiInteractions.put(
                    JSONObject()
                        .put("step", stepName)
                        .put("mode", "android_touch")
                        .put("targetId", targetId)
                        .put("found", true)
                        .put("performed", true)
                        .put("x", cx.toDouble())
                        .put("y", cy.toDouble())
                )
                true
            }
            "longClick" -> {
                val targetId = resolveTemplate(spec.getString("targetId"), step)
                val view = findVisibleViewById(activity, targetId)
                if (view == null) {
                    uiInteractions.put(
                        JSONObject()
                            .put("step", stepName)
                            .put("mode", "android_long_press")
                            .put("targetId", targetId)
                            .put("found", false)
                            .put("performed", false)
                    )
                    return false
                }
                if (!isViewInteractive(view, true)) {
                    uiInteractions.put(
                        JSONObject()
                            .put("step", stepName)
                            .put("mode", "android_long_press")
                            .put("targetId", targetId)
                            .put("found", true)
                            .put("performed", false)
                            .put("reason", "disabled_or_not_long_clickable")
                    )
                    return false
                }
                val (cx, cy) = scrollIntoViewAndCenter(view)
                obscuringViewAt(activity, view, cx, cy)?.let {
                    return recordObscured(uiInteractions, stepName, "android_long_press", targetId, cx, cy, it)
                }
                injectLongPress(cx, cy)
                if (visualDelayMs > 0L) Thread.sleep(visualDelayMs)
                uiInteractions.put(
                    JSONObject()
                        .put("step", stepName)
                        .put("mode", "android_long_press")
                        .put("targetId", targetId)
                        .put("found", true)
                        .put("performed", true)
                        .put("x", cx.toDouble())
                        .put("y", cy.toDouble())
                )
                true
            }
            "optionalClick" -> {
                val whenField = spec.getString("whenField")
                if (!step.has(whenField) || step.isNull(whenField)) {
                    return true
                }
                val clickSpec = JSONObject().put("type", "click").put("targetId", spec.getString("targetId"))
                performUiAction(activity, stepName, clickSpec, step, uiInteractions, visualDelayMs)
            }
            "inputText" -> {
                val targetId = resolveTemplate(spec.getString("targetId"), step)
                val text = step.optString(spec.getString("field"), "")
                val view = findVisibleViewById(activity, targetId)
                if (view !is EditText || !view.isEnabled) {
                    uiInteractions.put(
                        JSONObject()
                            .put("step", stepName)
                            .put("mode", "android_input")
                            .put("targetId", targetId)
                            .put("found", view != null)
                            .put("performed", false)
                    )
                    return false
                }
                val (cx, cy) = scrollIntoViewAndCenter(view)
                obscuringViewAt(activity, view, cx, cy)?.let {
                    return recordObscured(uiInteractions, stepName, "android_input", targetId, cx, cy, it)
                }
                injectTap(cx, cy)
                val latest = findVisibleViewById(activity, targetId) as? EditText ?: view
                runOnMainSync {
                    latest.requestFocus()
                    latest.setText(text)
                    latest.setSelection(latest.text?.length ?: 0)
                }
                waitForIdleSync()
                if (visualDelayMs > 0L) Thread.sleep(visualDelayMs)
                uiInteractions.put(
                    JSONObject()
                        .put("step", stepName)
                        .put("mode", "android_input")
                        .put("targetId", targetId)
                        .put("found", true)
                        .put("performed", true)
                        .put("x", cx.toDouble())
                        .put("y", cy.toDouble())
                        .put("textLength", text.length)
                )
                true
            }
            "key" -> {
                val keyName = spec.getString("keyCode")
                val code = when (keyName) {
                    "BACK" -> KeyEvent.KEYCODE_BACK
                    "DEL" -> KeyEvent.KEYCODE_DEL
                    else -> error("Unsupported keyCode: $keyName")
                }
                injectKey(code)
                if (visualDelayMs > 0L) Thread.sleep(visualDelayMs)
                uiInteractions.put(
                    JSONObject()
                        .put("step", stepName)
                        .put("mode", "android_key")
                        .put("keyCode", keyName)
                        .put("found", true)
                        .put("performed", true)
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

    private fun isViewInteractive(view: View, longClick: Boolean): Boolean {
        return runOnMainValue {
            val enabled = view.isEnabled
            val clickable = if (longClick) (view.isLongClickable || view.isClickable) else view.isClickable
            enabled && clickable
        }
    }

    private fun findVisibleViewById(activity: BenchmarkActivity, targetId: String): View? {
        return runOnMainValue {
            val root = activity.window?.decorView ?: return@runOnMainValue null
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
        runOnMainSync {
            view.requestRectangleOnScreen(Rect(0, 0, view.width, view.height), true)
        }
        waitForIdleSync()
        val loc = IntArray(2)
        val size = IntArray(2)
        runOnMainSync {
            view.getLocationOnScreen(loc)
            size[0] = view.width
            size[1] = view.height
        }
        return (loc[0] + size[0] / 2f) to (loc[1] + size[1] / 2f)
    }

    private fun obscuringViewAt(activity: BenchmarkActivity, target: View, x: Float, y: Float): View? {
        return runOnMainValue {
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
                    return@runOnMainValue next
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

    private fun recordObscured(
        uiInteractions: JSONArray,
        stepName: String,
        mode: String,
        targetId: String,
        x: Float,
        y: Float,
        by: View
    ): Boolean {
        uiInteractions.put(
            JSONObject()
                .put("step", stepName)
                .put("mode", mode)
                .put("targetId", targetId)
                .put("found", true)
                .put("performed", false)
                .put("obscured", true)
                .put("obscuredBy", describeView(by))
                .put("x", x.toDouble())
                .put("y", y.toDouble())
        )
        return false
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

    private fun injectLongPress(x: Float, y: Float) {
        val now = SystemClock.uptimeMillis()
        val down = MotionEvent.obtain(now, now, MotionEvent.ACTION_DOWN, x, y, 0).apply {
            source = InputDevice.SOURCE_TOUCHSCREEN
        }
        uiAutomation.injectInputEvent(down, true)
        down.recycle()
        Thread.sleep(700L)
        val up = MotionEvent.obtain(now, now + 700L, MotionEvent.ACTION_UP, x, y, 0).apply {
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

    private fun resolveTemplate(template: String, step: JSONObject): String {
        val regex = Regex("\\{([A-Za-z0-9_]+)\\}")
        return regex.replace(template) { m ->
            val field = m.groupValues[1]
            if (step.has(field) && !step.isNull(field)) step.opt(field)?.toString() ?: "" else ""
        }
    }

    private fun <T> runOnMainValue(block: () -> T): T {
        var result: Any? = null
        var failure: Throwable? = null
        runOnMainSync {
            try {
                result = block()
            } catch (t: Throwable) {
                failure = t
            }
        }
        failure?.let { throw it }
        @Suppress("UNCHECKED_CAST")
        return result as T
    }

    private fun decode(value: String): JSONObject {
        val padded = value + "=".repeat((4 - value.length % 4) % 4)
        return JSONObject(String(Base64.decode(padded, Base64.URL_SAFE or Base64.NO_WRAP)))
    }
}
