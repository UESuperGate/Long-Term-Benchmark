package io.element.android.benchmark

import android.app.Activity
import android.os.Bundle
import android.view.View
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONObject

/** Launcher activity: owns the screen owner and exposes real_ui session controls. */
class MainActivity : Activity() {
    private lateinit var owner: LoggedInSessionOwner
    private lateinit var stepView: TextView
    private lateinit var bodyView: TextView

    fun pageOwner(): LoggedInSessionOwner = owner

    fun renderLiveState(stepLabel: String, snapshotJson: String) {
        stepView.text = "Element X notifications · $stepLabel"
        bodyView.text = snapshotJson
    }

    private fun View.bindSemanticId(id: String) {
        contentDescription = id
        tag = id
    }

    private fun markerButton(label: String, semanticId: String): Button =
        Button(this).apply {
            text = label
            textSize = 12f
            isAllCaps = false
            minHeight = 0
            minimumHeight = 0
            setPadding(16, 10, 16, 10)
            bindSemanticId(semanticId)
            // Marker only: harness clickDispatch delivers the full step JSON.
            setOnClickListener { }
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(android.view.Window.FEATURE_NO_TITLE)
        owner = LoggedInSessionOwner(this)
        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            owner.mount(JSONObject())
            owner.dispatch(JSONObject().put("name", "flowCreated"))
        }
        stepView = TextView(this).apply {
            text = "Element X notifications"
            textSize = 16f
        }
        bodyView = TextView(this).apply {
            text = if (managed) "Awaiting scenario..." else owner.snapshot().toString(2)
            textSize = 11f
        }
        val controls = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            addView(markerButton("Flow created", "session_flow_created"))
            addView(markerButton("Sync response", "session_sync_response"))
            addView(markerButton("Flow destroyed", "session_flow_destroyed"))
            addView(markerButton("Membership changed", "session_membership_changed"))
        }
        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(36, 48, 36, 36)
            addView(stepView)
            addView(controls)
            addView(ScrollView(this@MainActivity).apply { addView(bodyView) })
        }
        setContentView(container)
    }
}
