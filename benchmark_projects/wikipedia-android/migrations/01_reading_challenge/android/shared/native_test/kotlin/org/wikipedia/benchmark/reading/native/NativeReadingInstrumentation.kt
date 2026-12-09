package org.wikipedia.benchmark.reading.native

import android.app.Activity
import android.app.Instrumentation
import android.content.Intent
import android.graphics.Rect
import android.os.Bundle
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import java.io.PrintWriter
import java.io.StringWriter
import java.util.concurrent.atomic.AtomicReference
import org.wikipedia.widgets.readingchallenge.ReadingChallengeActivity

/**
 * Evaluator-owned instrumentation for 01_reading_challenge.
 * Launches ReadingChallengeActivity, establishes fixture state, drives user UI steps
 * via real OS touch injection (UiAutomation.injectInputEvent) with occlusion & scroll checks,
 * and records runtime-episode.json with zero silent fallback to direct invocation.
 */
class NativeReadingInstrumentation : Instrumentation() {
    private var arguments: Bundle = Bundle.EMPTY

    override fun onCreate(arguments: Bundle?) {
        super.onCreate(arguments)
        this.arguments = arguments ?: Bundle.EMPTY
        start()
    }

    override fun onStart() {
        val result = Bundle()
        var activity: ReadingChallengeActivity? = null
        try {
            val visualDelayMs = arguments.getString("visualDelayMs")?.toLongOrNull() ?: 120L
            val launchIntent = Intent(Intent.ACTION_MAIN)
                .setClassName(targetContext.packageName, ReadingChallengeActivity::class.java.name)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
                .putExtra("ltbManagedByHarness", true)

            val started = startActivitySync(launchIntent) as? ReadingChallengeActivity
                ?: error("failed to start ReadingChallengeActivity")
            activity = started
            waitForIdleSync()

            val date = NativeReadingEpisode.prepareFixture(arguments, targetContext)
            onMain { started.prepare(date) }
            var renderedFrames = 1
            if (visualDelayMs > 0L) {
                Thread.sleep(visualDelayMs)
            }

            val uiInteractions = mutableListOf<Map<String, Any?>>()
            val dispatched = mutableListOf<Map<String, Any?>>()

            if (arguments.getString("setupRefresh") == "true") {
                val setupEvent = "refreshChallengeSurface"
                val setupTarget = NativeReadingEpisode.targetIdForEvent(setupEvent)
                val performed = performUiClick(started, setupEvent, setupTarget, uiInteractions, visualDelayMs)
                dispatched += linkedMapOf("name" to setupEvent)
                if (performed) {
                    renderedFrames += 1
                    onMain { started.renderLiveState("setup: $setupEvent") }
                }
            }

            val before = NativeReadingEpisode.captureSnapshot(targetContext, date)
            val eventName = arguments.getString("event") ?: error("event missing")
            val eventTarget = NativeReadingEpisode.targetIdForEvent(eventName)
            val eventPerformed = performUiClick(started, eventName, eventTarget, uiInteractions, visualDelayMs)
            dispatched += linkedMapOf("name" to eventName)
            if (eventPerformed) {
                renderedFrames += 1
                onMain { started.renderLiveState("ui: $eventName") }
            }

            val after = NativeReadingEpisode.captureSnapshot(targetContext, date)
            val invoked = mutableListOf<String>()
            var activityMounted = false
            onMain {
                invoked.addAll(started.invokedProductionMethods())
                activityMounted = !started.isFinishing && !started.isDestroyed
            }

            val episode = NativeReadingEpisode.buildEpisodeJson(
                before = before,
                after = after,
                invoked = invoked,
                uiInteractions = uiInteractions,
                dispatched = dispatched,
                activityMounted = activityMounted,
                renderedFrames = renderedFrames
            )
            targetContext.openFileOutput(REPORT, 0).bufferedWriter().use { it.write(episode) }
            result.putString("reportPath", targetContext.filesDir.resolve(REPORT).absolutePath)
            finish(Activity.RESULT_OK, result)
        } catch (error: Throwable) {
            val trace = StringWriter().also { error.printStackTrace(PrintWriter(it)) }.toString()
            result.putString("error", trace)
            finish(Activity.RESULT_CANCELED, result)
        } finally {
            activity?.let { act ->
                try {
                    runOnMainSync {
                        if (!act.isFinishing && !act.isDestroyed) {
                            act.finish()
                        }
                    }
                } catch (_: Throwable) {
                }
            }
        }
    }

    private fun performUiClick(
        activity: ReadingChallengeActivity,
        stepName: String,
        targetId: String,
        uiInteractions: MutableList<Map<String, Any?>>,
        visualDelayMs: Long
    ): Boolean {
        val view = findVisibleViewById(activity, targetId)
        if (view == null) {
            uiInteractions += linkedMapOf(
                "step" to stepName,
                "mode" to "android_touch",
                "targetId" to targetId,
                "found" to false,
                "performed" to false
            )
            return false
        }
        if (!isViewInteractive(view)) {
            uiInteractions += linkedMapOf(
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
            uiInteractions += linkedMapOf(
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
        if (visualDelayMs > 0L) {
            Thread.sleep(visualDelayMs)
        }
        uiInteractions += linkedMapOf(
            "step" to stepName,
            "mode" to "android_touch",
            "targetId" to targetId,
            "found" to true,
            "performed" to true,
            "x" to cx.toDouble(),
            "y" to cy.toDouble()
        )
        return true
    }

    private fun isViewInteractive(view: View): Boolean {
        val result = booleanArrayOf(false)
        runOnMainSync {
            result[0] = view.isEnabled && view.isClickable
        }
        return result[0]
    }

    private fun findVisibleViewById(activity: ReadingChallengeActivity, targetId: String): View? {
        val found = arrayOfNulls<View>(1)
        runOnMainSync {
            val root = activity.window?.decorView
            if (root != null) {
                found[0] = walkVisibleById(root, targetId)
            }
        }
        return found[0]
    }

    private fun walkVisibleById(v: View, targetId: String): View? {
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
                val hit = walkVisibleById(v.getChildAt(idx), targetId)
                if (hit != null) return hit
            }
        }
        return null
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

    private fun obscuringViewAt(activity: ReadingChallengeActivity, target: View, x: Float, y: Float): View? {
        val obscurer = arrayOfNulls<View>(1)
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
                    obscurer[0] = next
                    break
                }
                node = next
            }
        }
        return obscurer[0]
    }

    private fun describeView(view: View): String {
        val name = if (view.id != View.NO_ID) {
            try {
                view.resources.getResourceEntryName(view.id)
            } catch (_: Exception) {
                null
            }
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

    private fun onMain(action: () -> Unit) {
        val failure = AtomicReference<Throwable?>(null)
        runOnMainSync {
            try {
                action()
            } catch (error: Throwable) {
                failure.set(error)
            }
        }
        failure.get()?.let { throw it }
        waitForIdleSync()
    }

    companion object {
        const val REPORT = "runtime-episode.json"
    }
}
