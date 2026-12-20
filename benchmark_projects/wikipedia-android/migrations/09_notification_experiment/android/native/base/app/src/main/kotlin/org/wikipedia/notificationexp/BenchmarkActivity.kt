package org.wikipedia.notificationexp

import android.app.Activity
import android.os.Bundle
import android.view.View
import android.view.Window
import android.view.WindowInsets
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONObject

/** User retry belongs to the page; eligibility and alarm callbacks remain external. */
class BenchmarkActivity : Activity() {
    lateinit var pageOwner: NotificationExpPageOwner
        private set
    private lateinit var status: TextView
    private lateinit var retry: Button
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        pageOwner = NotificationExpPageOwner(this)
        status = TextView(this).apply { textSize = 18f }
        retry = Button(this).apply {
            text = "Retry notification"
            contentDescription = "retry_notification_btn"
            tag = "retry_notification_btn"
            visibility = View.GONE
            setOnClickListener { dispatch(JSONObject().put("name", "retryExperimentNotification")) }
        }
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(24, 24, 24, 24)
            addView(TextView(this@BenchmarkActivity).apply { text = "Recommended reading notifications"; textSize = 24f })
            addView(status)
            addView(retry)
            setOnApplyWindowInsetsListener { view, insets ->
                val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
                view.setPadding(24 + bars.left, 24 + bars.top, 24 + bars.right, 24 + bars.bottom)
                insets
            }
        }
        setContentView(root)
        if (!intent.getBooleanExtra("ltbManagedByHarness", false)) prepare(JSONObject(intent.getStringExtra("runtimeGiven") ?: "{}"))
    }
    fun prepare(given: JSONObject) { pageOwner.mount(given); render() }
    fun dispatch(event: JSONObject) { pageOwner.dispatch(event); render() }
    fun renderLiveState(stepLabel: String?, snapshotJson: String?) { render() }
    private fun render() {
        val snapshot = pageOwner.snapshot()
        val state = snapshot.getJSONObject("state")
        status.text = buildString {
            append("Notifications: ")
            append(if (state.optBoolean("notificationPosted")) "sent" else "waiting")
            if (state.has("eligible")) append("\nEligible: ${state.optBoolean("eligible")}")
            if (state.has("groupName")) append("\nGroup: ${state.optString("groupName")}")
            if (state.has("scheduledLocal")) append("\nScheduled: ${state.optString("scheduledLocal")}")
            if (state.optString("postError").isNotEmpty()) append("\n${state.optString("postError")}")
        }
        retry.visibility = if (snapshot.optBoolean("featureAvailable") && state.optBoolean("retryVisible")) View.VISIBLE else View.GONE
    }
}
