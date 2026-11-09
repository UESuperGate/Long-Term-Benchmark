package org.wikipedia.yearreview

import android.app.Activity
import android.os.Bundle
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONObject

class BenchmarkActivity : Activity() {
    lateinit var pageOwner: YearReviewPageOwner
        private set
    private lateinit var status: TextView
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pageOwner = YearReviewPageOwner(this)
        pageOwner.mount(JSONObject(intent.getStringExtra("runtimeGiven") ?: "{}"))
        status = TextView(this).apply { textSize = 20f }
        val layout = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(32, 32, 32, 32)
            addView(TextView(this@BenchmarkActivity).apply { text = "Wikipedia — Year in Review 2026 experience"; textSize = 28f })
            addView(status)
            addView(Button(this@BenchmarkActivity).apply { text = "Primary action"; setOnClickListener { dispatch(JSONObject().put("name", "primaryAction")) } })
        }
        setContentView(layout); render()
    }
    fun dispatch(event: JSONObject) { pageOwner.dispatch(event); render() }
    private fun render() { status.text = pageOwner.snapshot().getJSONObject("state").toString() }
}
