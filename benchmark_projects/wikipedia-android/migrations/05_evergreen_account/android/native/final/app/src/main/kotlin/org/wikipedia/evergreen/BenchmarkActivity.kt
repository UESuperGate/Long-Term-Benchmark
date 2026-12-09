package org.wikipedia.evergreen

import android.app.Activity
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.View
import android.view.Window
import android.view.WindowInsets
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONObject

class BenchmarkActivity : Activity() {
    lateinit var pageOwner: EvergreenPageOwner
        private set
    private lateinit var stepView: TextView
    private lateinit var surfaceView: TextView
    private lateinit var persistenceView: TextView
    private lateinit var decisionView: TextView
    private lateinit var statusView: TextView
    private lateinit var authLeafContainer: LinearLayout
    private var currentStepLabel: String = "Ready"
    private var authLeafPending: Boolean = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        pageOwner = EvergreenPageOwner(this)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 36, 32, 32)
            setBackgroundColor(Color.parseColor("#FAFAFC"))
        }

        root.addView(TextView(this).apply {
            text = "Wikipedia"
            textSize = 24f
            setTextColor(Color.parseColor("#111827"))
        })

        stepView = TextView(this).apply {
            textSize = 12f
            setTextColor(Color.parseColor("#2563EB"))
            setPadding(0, 6, 0, 12)
            text = "Step: Ready"
        }
        root.addView(stepView)

        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }

        surfaceView = TextView(this).apply {
            textSize = 14f
            setPadding(0, 4, 0, 4)
        }
        content.addView(surfaceView)

        persistenceView = TextView(this).apply {
            textSize = 13f
            setPadding(0, 4, 0, 4)
        }
        content.addView(persistenceView)

        decisionView = TextView(this).apply {
            textSize = 13f
            setPadding(0, 4, 0, 12)
        }
        content.addView(decisionView)

        content.addView(Button(this).apply {
            text = "Open article deep link"
            bindId(this, "open_deep_link_btn")
            setOnClickListener {
                currentStepLabel = "ui: openExternalArticleDeepLink"
                dispatch(JSONObject().put("name", "openExternalArticleDeepLink"))
            }
        })

        content.addView(Button(this).apply {
            text = "Create account"
            bindId(this, "create_account_btn")
            setOnClickListener {
                currentStepLabel = "ui: startCreateAccount"
                authLeafPending = true
                dispatch(JSONObject().put("name", "startCreateAccount"))
            }
        })

        content.addView(Button(this).apply {
            text = "Maybe later"
            bindId(this, "maybe_later_btn")
            setOnClickListener {
                currentStepLabel = "ui: maybeLater"
                dispatch(JSONObject().put("name", "maybeLater"))
            }
        })

        content.addView(Button(this).apply {
            text = "Close"
            bindId(this, "permanent_close_btn")
            setOnClickListener {
                currentStepLabel = "ui: pressPermanentCloseAndRelaunch"
                dispatch(JSONObject().put("name", "pressPermanentCloseAndRelaunch"))
            }
        })

        authLeafContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 12, 0, 12)
            visibility = View.GONE
            addView(TextView(this@BenchmarkActivity).apply {
                text = "External Registration Leaf"
                textSize = 14f
                setTextColor(Color.parseColor("#111827"))
            })
            addView(Button(this@BenchmarkActivity).apply {
                text = "Complete registration"
                bindId(this, "auth_success_permanent_account_btn")
                setOnClickListener {
                    currentStepLabel = "ui: auth_success_permanent_account"
                    authLeafPending = false
                    dispatch(
                        JSONObject()
                            .put("name", "completeAuthentication")
                            .put("authenticationLeafResult", "success_permanent_account")
                    )
                }
            })
            addView(Button(this@BenchmarkActivity).apply {
                text = "Cancel registration"
                bindId(this, "auth_cancelled_btn")
                setOnClickListener {
                    currentStepLabel = "ui: auth_cancelled"
                    authLeafPending = false
                    dispatch(
                        JSONObject()
                            .put("name", "completeAuthentication")
                            .put("authenticationLeafResult", "cancelled")
                    )
                }
            })
        }
        content.addView(authLeafContainer)

        statusView = TextView(this).apply {
            textSize = 11f
            setPadding(12, 12, 12, 12)
            setBackgroundColor(Color.parseColor("#EEF2F7"))
        }
        content.addView(statusView)

        val scroll = ScrollView(this).apply { addView(content) }
        root.addView(scroll, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            0,
            1f
        ))

        padForSystemBars(root)
        setContentView(root)

        val managed = intent?.getBooleanExtra("ltbManagedByHarness", false) ?: false
        if (!managed) {
            prepare(JSONObject(intent.getStringExtra("runtimeGiven") ?: "{}"))
        }
    }

    fun prepare(given: JSONObject) {
        currentStepLabel = "mounted given"
        authLeafPending = false
        pageOwner.mount(given)
        render()
    }

    fun dispatch(event: JSONObject) {
        pageOwner.dispatch(event)
        render()
    }

    fun renderLiveState(stepLabel: String, @Suppress("UNUSED_PARAMETER") snapshotJson: String) {
        currentStepLabel = stepLabel
        render()
    }

    fun pageOwnerId(): String = "BenchmarkActivity:${System.identityHashCode(this)}"

    private fun render() {
        val snap = pageOwner.snapshot()
        val state = snap.optJSONObject("state") ?: JSONObject()
        val persistence = snap.optJSONObject("persistence") ?: JSONObject()
        val decision = snap.optJSONObject("decision") ?: JSONObject()
        val showAuth = authLeafPending || state.optBoolean("authLeafPending", false)
        authLeafContainer.visibility = if (showAuth) View.VISIBLE else View.GONE
        stepView.text = "Step: $currentStepLabel"
        val surface = state.optString("surface", "main")
        val visible = state.optBoolean("visible", false)
        val banner = if (visible) "Create your account" else surface
        surfaceView.text = "Surface: $banner | visible=$visible"
        val account = state.optString("account", "logged_out")
        val impressions = persistence.optInt("impressions", 0)
        val lastDate = persistence.optString("lastImpressionDate", "")
        persistenceView.text = "Account: $account | impressions=$impressions | lastDate=$lastDate"
        decisionView.text = "Decision: evaluated=${decision.optBoolean("evaluated", false)} shouldShow=${decision.optBoolean("shouldShow", false)}"
        statusView.text = state.toString(2)
    }

    private fun bindId(view: View, id: String) {
        view.contentDescription = id
        view.setTag(id)
    }

    @Suppress("DEPRECATION")
    private fun padForSystemBars(root: View) {
        val left = root.paddingLeft
        val top = root.paddingTop
        val right = root.paddingRight
        val bottom = root.paddingBottom
        root.setOnApplyWindowInsetsListener { v, insets ->
            if (Build.VERSION.SDK_INT >= 30) {
                val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
                v.setPadding(left + bars.left, top + bars.top, right + bars.right, bottom + bars.bottom)
            } else {
                v.setPadding(
                    left + insets.systemWindowInsetLeft,
                    top + insets.systemWindowInsetTop,
                    right + insets.systemWindowInsetRight,
                    bottom + insets.systemWindowInsetBottom
                )
            }
            insets
        }
    }
}
