package org.wikipedia.benchmark

import android.app.Activity
import android.os.Bundle
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONObject

/** Launcher activity: owns the screen owner and renders live state updates. */
class LauncherActivity : Activity() {
    private lateinit var owner: SearchOwner
    private lateinit var stepView: TextView
    private lateinit var bodyView: TextView

    fun pageOwner(): SearchOwner = owner

    fun renderLiveState(stepLabel: String, snapshotJson: String) {
        stepView.text = "Wikipedia semantic search · $stepLabel"
        bodyView.text = snapshotJson
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        owner = SearchOwner(this)
        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            owner.mount(JSONObject())
        }
        stepView = TextView(this).apply {
            text = "Wikipedia semantic search"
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
            addView(ScrollView(this@LauncherActivity).apply { addView(bodyView) })
        }
        setContentView(container)
    }
}
