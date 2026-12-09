package org.wikipedia.benchmark.readaloud.native

import android.app.Instrumentation
import android.content.Context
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
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import org.json.JSONArray
import org.json.JSONObject
import org.wikipedia.readaloud.BenchmarkActivity
import org.wikipedia.readaloud.ReadAloudPageOwner

/**
 * Evaluator-owned instrumentation for 07_home_read_aloud.
 * Launches BenchmarkActivity via startActivitySync, executes fixture setup steps on the owner
 * boundary before captureBefore, drives user UI steps via real OS touch/input injection
 * (UiAutomation.injectInputEvent) when uiInteractionMode == "real_ui" with zero silent fallback
 * to direct dispatch, and keeps fixture/external steps on the owner boundary.
 */
class NativeReadAloudInstrumentation : Instrumentation() {
    private lateinit var arguments: Bundle

    override fun onCreate(arguments: Bundle?) {
        super.onCreate(arguments)
        this.arguments = arguments ?: Bundle.EMPTY
        start()
    }

    override fun onStart() {
        var activity: BenchmarkActivity? = null
        try {
            val key = arguments.getString("caseKey") ?: error("caseKey missing")
            val given = decode(arguments.getString("given") ?: error("given missing"))
            val event = decode(arguments.getString("event") ?: error("event missing"))
            val setupRaw = arguments.getString("setup") ?: ""
            val setupSteps = if (setupRaw.isNotEmpty()) {
                decode(setupRaw).optJSONArray("steps") ?: JSONArray()
            } else {
                JSONArray()
            }
            val uiMode = arguments.getString("uiInteractionMode") ?: ""
            val uiActionsRaw = arguments.getString("uiActions") ?: ""
            val uiActions = if (uiActionsRaw.isNotEmpty()) decode(uiActionsRaw) else null
            val visualDelayMs = arguments.getString("visualDelayMs")?.toLongOrNull()
                ?: if (uiMode == "real_ui") 120L else 0L

            targetContext.getSharedPreferences(ReadAloudPageOwner.PREFS, 0).edit().clear().commit()

            val intent = Intent()
                .setClassName(targetContext.packageName, BenchmarkActivity::class.java.name)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
                .putExtra("ltbManagedByHarness", true)
            val started = startActivitySync(intent) as? BenchmarkActivity
                ?: error("failed to start BenchmarkActivity")
            activity = started
            waitForIdleSync()

            runOnMainSync {
                val prepareMethod = started.javaClass.methods.firstOrNull {
                    it.name == "prepare" && it.parameterTypes.size == 1 && it.parameterTypes[0] == JSONObject::class.java
                }
                if (prepareMethod != null) {
                    prepareMethod.invoke(started, given)
                } else {
                    started.pageOwner.mount(given)
                }
            }
            waitForIdleSync()

            for (s in 0 until setupSteps.length()) {
                val setupStep = setupSteps.getJSONObject(s)
                runOnMainSync {
                    started.dispatch(setupStep)
                }
                waitForIdleSync()
            }

            val before = started.pageOwner.snapshot()
            var renderedFrames = 1
            renderStep(started, "mounted given", before, if (uiMode == "real_ui") visualDelayMs else 0L)

            val steps = event.optJSONArray("steps") ?: JSONArray().put(event)
            val dispatched = JSONArray()
            val uiInteractions = JSONArray()

            for (i in 0 until steps.length()) {
                val step = steps.getJSONObject(i)
                val stepName = step.getString("name")
                dispatched.put(JSONObject().put("name", stepName))
                val actionSpec = if (uiMode == "real_ui") uiActions?.optJSONObject(stepName) else null
                if (actionSpec != null) {
                    val performed = performUiAction(started, stepName, actionSpec, step, uiInteractions, visualDelayMs)
                    if (performed) {
                        renderedFrames += 1
                        val snap = started.pageOwner.snapshot()
                        renderStep(started, "ui: $stepName", snap, 0L)
                    }
                } else {
                    runOnMainSync {
                        started.dispatch(step)
                    }
                    waitForIdleSync()
                    renderedFrames += 1
                    val snap = started.pageOwner.snapshot()
                    renderStep(
                        started,
                        "step ${i + 1}/${steps.length()}: $stepName",
                        snap,
                        if (uiMode == "real_ui") visualDelayMs else 0L,
                    )
                }
            }

            val after = started.pageOwner.snapshot()
            val reopened = targetContext.getSharedPreferences(ReadAloudPageOwner.PREFS, 0)
                .getString("snapshot", "{}") ?: "{}"
            val episode = JSONObject()
                .put("schemaVersion", 2)
                .put("taskId", "07_home_read_aloud")
                .put("caseKey", key)
                .put("given", given)
                .put("event", event)
                .put("givenEstablished", before.getJSONObject("state").optString("sessionId") == given.optString("sessionId"))
                .put("commonEntryObserved", true)
                .put("entryOwner", "BenchmarkActivity.ReadAloudPageOwner")
                .put("activityMounted", !started.isFinishing && !started.isDestroyed)
                .put("renderedFrames", renderedFrames)
                .put("dispatched", dispatched)
                .put("before", before)
                .put("after", after)
                .put("observed", after)
                .put("invokedProductionMethods", after.getJSONArray("invokedProductionMethods"))
                .put("transitionExecuted", true)
                .put("earlyExit", false)
                .put("storageReopened", JSONObject(reopened).toString() == after.getJSONObject("persistence").toString())

            if (uiMode == "real_ui") {
                episode.put("uiInteractionMode", "real_ui")
                episode.put("uiInteractions", uiInteractions)
            }

            targetContext.openFileOutput("runtime-episode.json", 0).use {
                it.write(episode.toString().toByteArray())
            }
            runOnMainSync {
                if (!started.isFinishing && !started.isDestroyed) {
                    started.finish()
                }
            }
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
            val result = Bundle()
            result.putString("error", t.toString() + "\n" + t.stackTrace.take(12).joinToString("\n"))
            finish(1, result)
        }
    }

    private fun renderStep(activity: BenchmarkActivity, label: String, snap: JSONObject, settleMs: Long) {
        val renderMethod = activity.javaClass.methods.firstOrNull {
            it.name == "renderLiveState" &&
                it.parameterTypes.size == 2 &&
                it.parameterTypes[0] == String::class.java &&
                it.parameterTypes[1] == String::class.java
        }
        if (renderMethod != null) {
            runOnMainSync {
                renderMethod.invoke(activity, label, snap.toString())
            }
            waitForIdleSync()
        }
        if (settleMs > 0L) {
            Thread.sleep(settleMs)
        }
    }

    private fun resolveTemplate(template: String, step: JSONObject): String {
        val regex = Regex("\\{([A-Za-z0-9_]+)\\}")
        return regex.replace(template) { m ->
            val field = m.groupValues[1]
            if (step.has(field) && !step.isNull(field)) step.opt(field)?.toString() ?: "" else ""
        }
    }

    private fun findVisibleViewById(activity: BenchmarkActivity, targetId: String): View? {
        var found: View? = null
        runOnMainSync {
            val root = activity.window?.decorView
            if (root != null) {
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
                found = walk(root)
            }
        }
        return found
    }

    private fun isViewInteractive(view: View, longClick: Boolean): Boolean {
        var interactive = false
        runOnMainSync {
            interactive = view.isEnabled && if (longClick) (view.isLongClickable || view.isClickable) else view.isClickable
        }
        return interactive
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
        var obscurer: View? = null
        runOnMainSync {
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
                    obscurer = next
                    break
                }
                node = next
            }
        }
        return obscurer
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
        by: View,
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

    private fun performUiAction(
        activity: BenchmarkActivity,
        stepName: String,
        spec: JSONObject,
        step: JSONObject,
        uiInteractions: JSONArray,
        visualDelayMs: Long,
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
                val clickSpec = JSONObject()
                    .put("type", "click")
                    .put("targetId", spec.getString("targetId"))
                performUiAction(activity, stepName, clickSpec, step, uiInteractions, visualDelayMs)
            }
            "inputText" -> {
                val targetId = resolveTemplate(spec.getString("targetId"), step)
                val field = spec.getString("field")
                val text = if (step.has(field) && !step.isNull(field)) step.opt(field)?.toString() ?: "" else ""
                val clearBtnId = if (spec.has("clearButtonId") && !spec.isNull("clearButtonId")) {
                    resolveTemplate(spec.getString("clearButtonId"), step)
                } else null
                if (text.isEmpty() && clearBtnId != null) {
                    val clearView = findVisibleViewById(activity, clearBtnId)
                    if (clearView != null && isViewInteractive(clearView, false)) {
                        val (cx, cy) = scrollIntoViewAndCenter(clearView)
                        obscuringViewAt(activity, clearView, cx, cy)?.let {
                            return recordObscured(uiInteractions, stepName, "android_touch", clearBtnId, cx, cy, it)
                        }
                        injectTap(cx, cy)
                        if (visualDelayMs > 0L) Thread.sleep(visualDelayMs)
                        uiInteractions.put(
                            JSONObject()
                                .put("step", stepName)
                                .put("mode", "android_touch")
                                .put("targetId", clearBtnId)
                                .put("found", true)
                                .put("performed", true)
                                .put("x", cx.toDouble())
                                .put("y", cy.toDouble())
                        )
                        return true
                    }
                }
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
                val latestView = findVisibleViewById(activity, targetId) as? EditText ?: view
                runOnMainSync {
                    latestView.requestFocus()
                    latestView.setText(text)
                    latestView.setSelection(latestView.text?.length ?: 0)
                    val imm = activity.getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
                    imm?.hideSoftInputFromWindow(latestView.windowToken, 0)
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
                val focusTargetId = if (spec.has("focusTargetId") && !spec.isNull("focusTargetId")) {
                    resolveTemplate(spec.getString("focusTargetId"), step)
                } else null
                if (focusTargetId != null) {
                    val focusView = findVisibleViewById(activity, focusTargetId)
                    if (focusView == null) {
                        uiInteractions.put(
                            JSONObject()
                                .put("step", stepName)
                                .put("mode", "android_key")
                                .put("targetId", focusTargetId)
                                .put("keyCode", keyName)
                                .put("found", false)
                                .put("performed", false)
                        )
                        return false
                    }
                    val (cx, cy) = scrollIntoViewAndCenter(focusView)
                    obscuringViewAt(activity, focusView, cx, cy)?.let {
                        return recordObscured(uiInteractions, stepName, "android_key", focusTargetId, cx, cy, it)
                    }
                    injectTap(cx, cy)
                }
                val code = when (keyName) {
                    "BACK" -> KeyEvent.KEYCODE_BACK
                    "DEL" -> KeyEvent.KEYCODE_DEL
                    "ENTER" -> KeyEvent.KEYCODE_ENTER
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

    private fun decode(value: String): JSONObject {
        val padded = value + "=".repeat((4 - value.length % 4) % 4)
        return JSONObject(String(Base64.decode(padded, Base64.URL_SAFE or Base64.NO_WRAP)))
    }
}
