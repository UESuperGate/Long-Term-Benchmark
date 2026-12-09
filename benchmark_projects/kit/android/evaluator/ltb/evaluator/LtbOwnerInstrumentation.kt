package ltb.evaluator

import android.app.Activity
import android.app.Instrumentation
import android.content.Context
import android.content.Intent
import android.graphics.Rect
import android.os.Bundle
import android.os.SystemClock
import android.util.Base64
import android.view.Gravity
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject

/**
 * Evaluator-owned kit-v2 harness. It launches the candidate's real launcher Activity,
 * reuses its mounted page owner (or binds one onto the live Activity context), drives
 * UI steps via real on-screen touch/input/key injection when uiInteractionMode == "real_ui"
 * (and dispatches non-UI fixture/external steps directly onto the mounted owner), updates
 * rendered UI frames, and emits before/after snapshots plus effects and UI interaction proof.
 */
class LtbOwnerInstrumentation : Instrumentation() {
    private var args: Bundle = Bundle.EMPTY

    override fun onCreate(arguments: Bundle?) {
        super.onCreate(arguments)
        args = arguments ?: Bundle.EMPTY
        start()
    }

    override fun onStart() {
        val episode = JSONObject()
            .put("mounted", false)
            .put("activityMounted", false)
            .put("renderedFrames", 0)
            .put("dispatched", JSONArray())
        var activity: Activity? = null
        try {
            val case = JSONObject(String(Base64.decode(args.getString("case_b64"), Base64.URL_SAFE or Base64.NO_WRAP)))
            val ownerClass = Class.forName(args.getString("owner_class") ?: error("owner_class missing"))
            val uiMode = case.optString("uiInteractionMode", "")
            val uiActions = case.optJSONObject("uiActions")
            val visualDelayMs = case.optLong("visualDelayMs", if (uiMode == "real_ui") 120L else 25L)
            val uiInteractions = JSONArray()
            if (uiMode == "real_ui") {
                episode.put("uiInteractionMode", "real_ui")
                episode.put("uiInteractions", uiInteractions)
            }

            val launchIntent = targetContext.packageManager.getLaunchIntentForPackage(targetContext.packageName)
                ?.apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
                    putExtra("ltbManagedByHarness", true)
                }
                ?: error("launcher intent missing for ${targetContext.packageName}")
            val startedActivity = startActivitySync(launchIntent) ?: error("failed to start launcher Activity")
            activity = startedActivity
            waitForIdleSync()
            episode.put("activityMounted", !startedActivity.isFinishing && !startedActivity.isDestroyed)

            var owner: Any? = null
            runOnMainSync {
                val ownerGetter = startedActivity.javaClass.methods.firstOrNull {
                    it.name == "pageOwner" && it.parameterTypes.isEmpty()
                }
                val existing = ownerGetter?.let { runCatching { it.invoke(startedActivity) }.getOrNull() }
                owner = if (existing != null && ownerClass.isInstance(existing)) {
                    existing
                } else {
                    ownerClass.getConstructor(Context::class.java).newInstance(startedActivity)
                }
            }
            val o = owner ?: error("owner construction failed")

            var fallbackHeader: TextView? = null
            var fallbackBody: TextView? = null
            val renderMethod = startedActivity.javaClass.methods.firstOrNull {
                it.name == "renderLiveState" &&
                    it.parameterTypes.size == 2 &&
                    it.parameterTypes[0] == String::class.java &&
                    it.parameterTypes[1] == String::class.java
            }
            if (renderMethod == null) {
                runOnMainSync {
                    val container = LinearLayout(startedActivity).apply {
                        orientation = LinearLayout.VERTICAL
                        setPadding(36, 48, 36, 36)
                    }
                    val title = TextView(startedActivity).apply {
                        text = startedActivity.title ?: ownerClass.simpleName
                        textSize = 18f
                    }
                    val header = TextView(startedActivity).apply {
                        textSize = 14f
                        gravity = Gravity.START
                    }
                    val body = TextView(startedActivity).apply {
                        textSize = 11f
                    }
                    val scroll = ScrollView(startedActivity).apply { addView(body) }
                    container.addView(title)
                    container.addView(header)
                    container.addView(scroll)
                    startedActivity.setContentView(container)
                    fallbackHeader = header
                    fallbackBody = body
                }
            }

            fun call(name: String, vararg values: Any): Any? {
                val method = ownerClass.methods.firstOrNull { it.name == name && it.parameterTypes.size == values.size }
                    ?: error("owner method $name/${values.size} missing")
                var result: Any? = null
                var failure: Throwable? = null
                runOnMainSync {
                    try {
                        result = method.invoke(o, *values)
                    } catch (t: Throwable) {
                        failure = t.cause ?: t
                    }
                }
                failure?.let { throw it }
                return result
            }

            var renderedFrames = 0
            fun renderStep(stepLabel: String, settleMs: Long): JSONObject {
                val snap = JSONObject(call("snapshot").toString())
                val formatted = snap.toString(2)
                var renderFailure: Throwable? = null
                runOnMainSync {
                    try {
                        if (renderMethod != null) {
                            renderMethod.invoke(startedActivity, stepLabel, formatted)
                        } else {
                            fallbackHeader?.text = "Step: $stepLabel"
                            fallbackBody?.text = formatted
                        }
                    } catch (t: Throwable) {
                        renderFailure = t.cause ?: t
                    }
                }
                renderFailure?.let { throw it }
                waitForIdleSync()
                if (settleMs > 0L) {
                    Thread.sleep(settleMs)
                }
                renderedFrames += 1
                episode.put("renderedFrames", renderedFrames)
                return snap
            }

            fun resolveTemplate(template: String, step: JSONObject): String {
                val regex = Regex("\\{([A-Za-z0-9_]+)\\}")
                return regex.replace(template) { m ->
                    val field = m.groupValues[1]
                    if (step.has(field) && !step.isNull(field)) step.opt(field)?.toString() ?: "" else ""
                }
            }

            fun findVisibleViewById(targetId: String): View? {
                var found: View? = null
                runOnMainSync {
                    val root = startedActivity.window?.decorView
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

            fun scrollIntoViewAndCenter(view: View): Pair<Float, Float> {
                runOnMainSync {
                    view.requestRectangleOnScreen(Rect(0, 0, view.width, view.height), true)
                }
                waitForIdleSync()
                val loc = IntArray(2)
                runOnMainSync {
                    view.getLocationOnScreen(loc)
                }
                val cx = loc[0] + view.width / 2f
                val cy = loc[1] + view.height / 2f
                return cx to cy
            }

            // Touch dispatch delivers (x, y) to the topmost child under the point; a sibling drawn above the
            // target (e.g. an edge-to-edge ActionBar) swallows the tap even though the target is "shown".
            fun obscuringViewAt(target: View, x: Float, y: Float): View? {
                var obscurer: View? = null
                runOnMainSync {
                    val chain = HashSet<View>()
                    var p: Any? = target
                    while (p is View) {
                        chain.add(p)
                        p = p.parent
                    }
                    val loc = IntArray(2)
                    var node: View? = startedActivity.window?.decorView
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

            fun describeView(view: View): String {
                val name = if (view.id != View.NO_ID) {
                    try {
                        view.resources.getResourceEntryName(view.id)
                    } catch (e: Exception) {
                        null
                    }
                } else null
                return view.javaClass.name + (name?.let { "#$it" } ?: "")
            }

            fun recordObscured(stepName: String, mode: String, targetId: String, x: Float, y: Float, by: View): Boolean {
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

            fun injectTap(x: Float, y: Float) {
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

            fun injectLongPress(x: Float, y: Float) {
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

            fun injectKey(keyCode: Int) {
                val now = SystemClock.uptimeMillis()
                val down = KeyEvent(now, now, KeyEvent.ACTION_DOWN, keyCode, 0)
                val up = KeyEvent(now, now + 20L, KeyEvent.ACTION_UP, keyCode, 0)
                uiAutomation.injectInputEvent(down, true)
                Thread.sleep(20L)
                uiAutomation.injectInputEvent(up, true)
                waitForIdleSync()
            }

            fun performUiAction(stepName: String, spec: JSONObject, step: JSONObject): Boolean {
                when (val type = spec.getString("type")) {
                    "click", "clickDispatch" -> {
                        val targetId = resolveTemplate(spec.getString("targetId"), step)
                        val view = findVisibleViewById(targetId)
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
                        val (cx, cy) = scrollIntoViewAndCenter(view)
                        obscuringViewAt(view, cx, cy)?.let {
                            return recordObscured(stepName, "android_touch", targetId, cx, cy, it)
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
                        // Marker controls are tappable only; payload-bearing fixture steps
                        // still need the full step JSON delivered to the page owner.
                        if (type == "clickDispatch") {
                            call("dispatch", step)
                        }
                        return true
                    }
                    "longClick" -> {
                        val targetId = resolveTemplate(spec.getString("targetId"), step)
                        val view = findVisibleViewById(targetId)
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
                        val (cx, cy) = scrollIntoViewAndCenter(view)
                        obscuringViewAt(view, cx, cy)?.let {
                            return recordObscured(stepName, "android_long_press", targetId, cx, cy, it)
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
                        return true
                    }
                    "optionalClick" -> {
                        val whenField = spec.getString("whenField")
                        if (!step.has(whenField) || step.isNull(whenField)) {
                            return true
                        }
                        val clickSpec = JSONObject()
                            .put("type", "click")
                            .put("targetId", spec.getString("targetId"))
                        return performUiAction(stepName, clickSpec, step)
                    }
                    "inputText" -> {
                        val targetId = resolveTemplate(spec.getString("targetId"), step)
                        val field = spec.getString("field")
                        val text = step.optString(field, "")
                        val clearBtnId = if (spec.has("clearButtonId") && !spec.isNull("clearButtonId")) {
                            resolveTemplate(spec.getString("clearButtonId"), step)
                        } else null
                        if (text.isEmpty() && clearBtnId != null) {
                            val clearView = findVisibleViewById(clearBtnId)
                            if (clearView != null) {
                                val (cx, cy) = scrollIntoViewAndCenter(clearView)
                                obscuringViewAt(clearView, cx, cy)?.let {
                                    return recordObscured(stepName, "android_touch", clearBtnId, cx, cy, it)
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
                        val view = findVisibleViewById(targetId)
                        if (view !is EditText) {
                            uiInteractions.put(
                                JSONObject()
                                    .put("step", stepName)
                                    .put("mode", "android_input")
                                    .put("targetId", targetId)
                                    .put("found", false)
                                    .put("performed", false)
                            )
                            return false
                        }
                        val (cx, cy) = scrollIntoViewAndCenter(view)
                        obscuringViewAt(view, cx, cy)?.let {
                            return recordObscured(stepName, "android_input", targetId, cx, cy, it)
                        }
                        injectTap(cx, cy)
                        val latestView = findVisibleViewById(targetId) as? EditText ?: view
                        runOnMainSync {
                            latestView.requestFocus()
                            latestView.setText(text)
                            latestView.setSelection(latestView.text?.length ?: 0)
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
                        return true
                    }
                    "clickOrInputThenClick" -> {
                        val targetId = resolveTemplate(spec.getString("targetId"), step)
                        val direct = findVisibleViewById(targetId)
                        if (direct != null) {
                            return performUiAction(
                                stepName,
                                JSONObject().put("type", "click").put("targetId", targetId),
                                step,
                            )
                        }
                        val okInput = performUiAction(
                            stepName,
                            JSONObject()
                                .put("type", "inputText")
                                .put("targetId", spec.getString("inputTargetId"))
                                .put("field", spec.getString("field")),
                            step,
                        )
                        if (!okInput) return false
                        return performUiAction(
                            stepName,
                            JSONObject().put("type", "click").put("targetId", spec.getString("submitTargetId")),
                            step,
                        )
                    }
                    "longClickOrInputThenClick" -> {
                        val targetId = resolveTemplate(spec.getString("targetId"), step)
                        val direct = findVisibleViewById(targetId)
                        if (direct != null) {
                            return performUiAction(
                                stepName,
                                JSONObject().put("type", "longClick").put("targetId", targetId),
                                step,
                            )
                        }
                        val okInput = performUiAction(
                            stepName,
                            JSONObject()
                                .put("type", "inputText")
                                .put("targetId", spec.getString("inputTargetId"))
                                .put("field", spec.getString("field")),
                            step,
                        )
                        if (!okInput) return false
                        return performUiAction(
                            stepName,
                            JSONObject().put("type", "click").put("targetId", spec.getString("submitTargetId")),
                            step,
                        )
                    }
                    "key" -> {
                        val keyName = spec.getString("keyCode")
                        val focusTargetId = if (spec.has("focusTargetId") && !spec.isNull("focusTargetId")) {
                            resolveTemplate(spec.getString("focusTargetId"), step)
                        } else null
                        if (focusTargetId != null) {
                            val focusView = findVisibleViewById(focusTargetId)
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
                            obscuringViewAt(focusView, cx, cy)?.let {
                                return recordObscured(stepName, "android_key", focusTargetId, cx, cy, it)
                            }
                            injectTap(cx, cy)
                        }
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
                        return true
                    }
                    "sequence" -> {
                        val sub = spec.getJSONArray("actions")
                        for (idx in 0 until sub.length()) {
                            if (!performUiAction(stepName, sub.getJSONObject(idx), step)) {
                                return false
                            }
                        }
                        return true
                    }
                    else -> error("Unsupported uiAction type: $type")
                }
            }

            call("mount", case.getJSONObject("given"))
            episode.put("mounted", true)
            val beforeSnap = renderStep("mounted given", if (uiMode == "real_ui") visualDelayMs else 25L)
            episode.put("before", JSONObject().put("state", beforeSnap))

            val event = case.getJSONObject("event")
            val steps = event.optJSONArray("steps") ?: JSONArray().put(event)
            var afterSnap = beforeSnap
            for (i in 0 until steps.length()) {
                val step = steps.getJSONObject(i)
                val stepName = step.getString("name")
                val actionSpec = if (uiMode == "real_ui") uiActions?.optJSONObject(stepName) else null
                if (actionSpec != null) {
                    val performed = performUiAction(stepName, actionSpec, step)
                    episode.getJSONArray("dispatched").put(JSONObject().put("name", stepName))
                    if (performed) {
                        val snap = JSONObject(call("snapshot").toString())
                        afterSnap = snap
                        episode.put("renderedFrames", renderedFrames + 1)
                        renderedFrames += 1
                    } else {
                        afterSnap = JSONObject(call("snapshot").toString())
                    }
                } else {
                    call("dispatch", step)
                    episode.getJSONArray("dispatched").put(JSONObject().put("name", stepName))
                    val isLast = i == steps.length() - 1
                    val settle = if (uiMode == "real_ui") visualDelayMs else if (isLast) 60L else 25L
                    afterSnap = renderStep("step ${i + 1}/${steps.length()}: $stepName", settle)
                }
            }
            if (steps.length() == 0) {
                Thread.sleep(35L)
            }

            episode.put("activityMounted", !startedActivity.isFinishing && !startedActivity.isDestroyed)
            episode.put("renderedFrames", renderedFrames)
            episode.put("after", JSONObject().put("state", afterSnap))
            episode.put("effects", JSONArray(call("effects").toString()))
            val trace = runCatching { call("invokedMethods") }.getOrNull()
            episode.put("invokedMethods", if (trace == null) JSONArray() else JSONArray(trace.toString()))
        } catch (t: Throwable) {
            episode.put("error", t.toString() + "\n" + t.stackTrace.take(12).joinToString("\n"))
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
        val result = Bundle()
        result.putString("ltb_episode_b64", Base64.encodeToString(episode.toString().toByteArray(), Base64.URL_SAFE or Base64.NO_WRAP))
        finish(0, result)
    }
}
