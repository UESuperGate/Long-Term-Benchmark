package io.element.android.benchmark

import android.app.Activity
import android.os.Bundle
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONObject

/** Launcher activity: owns the screen owner and renders live state updates. */
class MainActivity : Activity() {
    private lateinit var owner: LoggedInSessionOwner
    private lateinit var stepView: TextView
    private lateinit var bodyView: TextView

    fun pageOwner(): LoggedInSessionOwner = owner

    fun renderLiveState(stepLabel: String, snapshotJson: String) {
        stepView.text = "Element X notifications · $stepLabel"
        bodyView.text = snapshotJson
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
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
        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(36, 48, 36, 36)
            addView(stepView)
            addView(ScrollView(this@MainActivity).apply { addView(bodyView) })
        }
        setContentView(container)
    }
}
