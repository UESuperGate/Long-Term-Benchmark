package ltb.evaluator

import android.app.Activity
import android.app.Instrumentation
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.Base64
import android.view.Gravity
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject

/**
 * Evaluator-owned kit-v2 harness. It launches the candidate's real launcher Activity,
 * reuses its mounted page owner (or binds one onto the live Activity context), updates
 * rendered UI frames for mount + each dispatched step, and emits before/after snapshots
 * plus the owner's effect log. It never reads expected values; scoring happens on the host.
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
                Thread.sleep(settleMs)
                renderedFrames += 1
                episode.put("renderedFrames", renderedFrames)
                return snap
            }

            call("mount", case.getJSONObject("given"))
            episode.put("mounted", true)
            val beforeSnap = renderStep("mounted given", 25L)
            episode.put("before", JSONObject().put("state", beforeSnap))

            val event = case.getJSONObject("event")
            val steps = event.optJSONArray("steps") ?: JSONArray().put(event)
            var afterSnap = beforeSnap
            for (i in 0 until steps.length()) {
                val step = steps.getJSONObject(i)
                val stepName = step.getString("name")
                call("dispatch", step)
                episode.getJSONArray("dispatched").put(JSONObject().put("name", stepName))
                val isLast = i == steps.length() - 1
                afterSnap = renderStep("step ${i + 1}/${steps.length()}: $stepName", if (isLast) 60L else 25L)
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
