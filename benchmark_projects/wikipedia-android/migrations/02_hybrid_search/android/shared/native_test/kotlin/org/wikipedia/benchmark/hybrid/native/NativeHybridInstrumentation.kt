package org.wikipedia.benchmark.hybrid.native

import android.app.Activity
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
import java.io.PrintWriter
import java.io.StringWriter
import org.json.JSONArray
import org.json.JSONObject
import org.wikipedia.search.HybridHarnessActivity
import org.wikipedia.search.RuntimeFragmentLeaves

interface HybridUiBridge {
    fun <T> runOnMain(block: () -> T): T
    fun renderStep(stepLabel: String, snapshotJson: String, settleMs: Long)
    fun performUiEvent(stepName: String, step: JSONObject, given: JSONObject): Boolean
    fun uiInteractions(): List<Map<String, Any?>>
    fun renderedFrames(): Int
    fun isActivityMounted(): Boolean
}

class NativeHybridInstrumentation : Instrumentation() {
    private lateinit var arguments: Bundle

    override fun onCreate(arguments: Bundle?) {
        super.onCreate(arguments)
        this.arguments = arguments ?: Bundle.EMPTY
        start()
    }

    override fun onStart() {
        val result = Bundle()
        var activity: HybridHarnessActivity? = null
        try {
            val intent = Intent(targetContext, HybridHarnessActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
                putExtra("ltbManagedByHarness", true)
            }
            val started = startActivitySync(intent) as? HybridHarnessActivity
                ?: error("failed to start HybridHarnessActivity")
            activity = started
            waitForIdleSync()
            RuntimeFragmentLeaves.activity = started

            val uiMode = arguments.getString("uiInteractionMode") ?: "real_ui"
            if (uiMode != "real_ui") {
                error("unsupported uiInteractionMode: $uiMode")
            }
            val uiActionsB64 = arguments.getString("uiActions")
                ?: error("uiActions instrumentation argument missing")
            val uiActions = JSONObject(
                String(Base64.decode(uiActionsB64, Base64.URL_SAFE or Base64.NO_WRAP))
            )
            val visualDelayMs = arguments.getString("visualDelayMs")?.toLongOrNull() ?: 120L

            val bridge = InstrumentationUiBridge(
                instrumentation = this,
                activity = started,
                uiActions = uiActions,
                visualDelayMs = visualDelayMs
            )
            val episode = NativeHybridEpisode.run(arguments, targetContext, bridge)
            targetContext.openFileOutput(REPORT, 0).bufferedWriter().use { it.write(episode) }
            result.putString("reportPath", targetContext.filesDir.resolve(REPORT).absolutePath)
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

    private class InstrumentationUiBridge(
        private val instrumentation: Instrumentation,
        private val activity: HybridHarnessActivity,
        private val uiActions: JSONObject,
        private val visualDelayMs: Long
    ) : HybridUiBridge {
        private val interactions = mutableListOf<Map<String, Any?>>()
        private var frames = 0

        override fun <T> runOnMain(block: () -> T): T {
            var value: Any? = null
            var failure: Throwable? = null
            instrumentation.runOnMainSync {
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

        override fun renderStep(stepLabel: String, snapshotJson: String, settleMs: Long) {
            runOnMain {
                activity.renderLiveState(stepLabel, snapshotJson)
            }
            instrumentation.waitForIdleSync()
            if (settleMs > 0L) {
                Thread.sleep(settleMs)
            }
            frames += 1
        }

        override fun performUiEvent(stepName: String, step: JSONObject, given: JSONObject): Boolean {
            val spec = uiActions.optJSONObject(stepName)
                ?: error("uiActions entry missing for step $stepName")
            return performAction(stepName, spec, step, given)
        }

        override fun uiInteractions(): List<Map<String, Any?>> = interactions.toList()
        override fun renderedFrames(): Int = frames
        override fun isActivityMounted(): Boolean = !activity.isFinishing && !activity.isDestroyed

        private fun resolveTemplate(template: String, step: JSONObject): String {
            val regex = Regex("\\{([A-Za-z0-9_]+)\\}")
            return regex.replace(template) { m ->
                val field = m.groupValues[1]
                if (step.has(field) && !step.isNull(field)) step.opt(field)?.toString() ?: "" else ""
            }
        }

        private fun findVisibleViewById(targetId: String): View? {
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
            instrumentation.waitForIdleSync()
            val loc = IntArray(2)
            runOnMain {
                view.getLocationOnScreen(loc)
            }
            return (loc[0] + view.width / 2f) to (loc[1] + view.height / 2f)
        }

        private fun obscuringViewAt(target: View, x: Float, y: Float): View? {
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

        private fun recordObscured(stepName: String, mode: String, targetId: String, x: Float, y: Float, by: View): Boolean {
            interactions += mapOf(
                "step" to stepName,
                "mode" to mode,
                "targetId" to targetId,
                "found" to true,
                "performed" to false,
                "obscured" to true,
                "obscuredBy" to describeView(by),
                "x" to x.toDouble(),
                "y" to y.toDouble()
            )
            return false
        }

        private fun injectTap(x: Float, y: Float) {
            val now = SystemClock.uptimeMillis()
            val down = MotionEvent.obtain(now, now, MotionEvent.ACTION_DOWN, x, y, 0).apply {
                source = InputDevice.SOURCE_TOUCHSCREEN
            }
            instrumentation.uiAutomation.injectInputEvent(down, true)
            down.recycle()
            Thread.sleep(30L)
            val up = MotionEvent.obtain(now, now + 30L, MotionEvent.ACTION_UP, x, y, 0).apply {
                source = InputDevice.SOURCE_TOUCHSCREEN
            }
            instrumentation.uiAutomation.injectInputEvent(up, true)
            up.recycle()
            instrumentation.waitForIdleSync()
        }

        private fun injectLongPress(x: Float, y: Float) {
            val now = SystemClock.uptimeMillis()
            val down = MotionEvent.obtain(now, now, MotionEvent.ACTION_DOWN, x, y, 0).apply {
                source = InputDevice.SOURCE_TOUCHSCREEN
            }
            instrumentation.uiAutomation.injectInputEvent(down, true)
            down.recycle()
            Thread.sleep(700L)
            val up = MotionEvent.obtain(now, now + 700L, MotionEvent.ACTION_UP, x, y, 0).apply {
                source = InputDevice.SOURCE_TOUCHSCREEN
            }
            instrumentation.uiAutomation.injectInputEvent(up, true)
            up.recycle()
            instrumentation.waitForIdleSync()
        }

        private fun injectKey(keyCode: Int) {
            val now = SystemClock.uptimeMillis()
            val down = KeyEvent(now, now, KeyEvent.ACTION_DOWN, keyCode, 0)
            val up = KeyEvent(now, now + 20L, KeyEvent.ACTION_UP, keyCode, 0)
            instrumentation.uiAutomation.injectInputEvent(down, true)
            Thread.sleep(20L)
            instrumentation.uiAutomation.injectInputEvent(up, true)
            instrumentation.waitForIdleSync()
        }

        private fun performAction(stepName: String, spec: JSONObject, step: JSONObject, given: JSONObject): Boolean {
            return when (val type = spec.getString("type")) {
                "click" -> {
                    val targetId = resolveTemplate(spec.getString("targetId"), step)
                    val view = findVisibleViewById(targetId)
                    if (view == null) {
                        interactions += mapOf(
                            "step" to stepName,
                            "mode" to "android_touch",
                            "targetId" to targetId,
                            "found" to false,
                            "performed" to false
                        )
                        return false
                    }
                    val (cx, cy) = scrollIntoViewAndCenter(view)
                    obscuringViewAt(view, cx, cy)?.let {
                        return recordObscured(stepName, "android_touch", targetId, cx, cy, it)
                    }
                    injectTap(cx, cy)
                    if (visualDelayMs > 0L) Thread.sleep(visualDelayMs)
                    interactions += mapOf(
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
                "longClick" -> {
                    val targetId = resolveTemplate(spec.getString("targetId"), step)
                    val view = findVisibleViewById(targetId)
                    if (view == null) {
                        interactions += mapOf(
                            "step" to stepName,
                            "mode" to "android_long_press",
                            "targetId" to targetId,
                            "found" to false,
                            "performed" to false
                        )
                        return false
                    }
                    val (cx, cy) = scrollIntoViewAndCenter(view)
                    obscuringViewAt(view, cx, cy)?.let {
                        return recordObscured(stepName, "android_long_press", targetId, cx, cy, it)
                    }
                    injectLongPress(cx, cy)
                    if (visualDelayMs > 0L) Thread.sleep(visualDelayMs)
                    interactions += mapOf(
                        "step" to stepName,
                        "mode" to "android_long_press",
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
                    val view = findVisibleViewById(targetId)
                    if (view !is EditText) {
                        interactions += mapOf(
                            "step" to stepName,
                            "mode" to "android_input",
                            "targetId" to targetId,
                            "found" to false,
                            "performed" to false
                        )
                        return false
                    }
                    val (cx, cy) = scrollIntoViewAndCenter(view)
                    obscuringViewAt(view, cx, cy)?.let {
                        return recordObscured(stepName, "android_input", targetId, cx, cy, it)
                    }
                    injectTap(cx, cy)
                    val latestView = (findVisibleViewById(targetId) as? EditText) ?: view
                    runOnMain {
                        latestView.requestFocus()
                        latestView.setText(text)
                        latestView.setSelection(latestView.text?.length ?: 0)
                        val imm = activity.getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
                        imm?.hideSoftInputFromWindow(latestView.windowToken, 0)
                    }
                    instrumentation.waitForIdleSync()
                    if (visualDelayMs > 0L) Thread.sleep(visualDelayMs)
                    interactions += mapOf(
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
                    interactions += mapOf(
                        "step" to stepName,
                        "mode" to "android_key",
                        "keyCode" to keyName,
                        "found" to true,
                        "performed" to true
                    )
                    true
                }
                "sequence" -> {
                    val sub: JSONArray = spec.getJSONArray("actions")
                    for (idx in 0 until sub.length()) {
                        if (!performAction(stepName, sub.getJSONObject(idx), step, given)) {
                            return false
                        }
                    }
                    true
                }
                else -> error("Unsupported uiAction type: $type")
            }
        }
    }

    companion object {
        const val REPORT = "runtime-episode.json"
    }
}
