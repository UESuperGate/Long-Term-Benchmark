package org.wikipedia.widgets.readingchallenge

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
import java.time.LocalDate
import kotlinx.coroutines.runBlocking
import org.wikipedia.settings.Prefs

/** Interactive host Activity for the reading challenge surface and article read entrypoints. */
class ReadingChallengeActivity : Activity() {
    private lateinit var page: ReadingChallengePageActionPrefix
    private lateinit var stepView: TextView
    private lateinit var stateView: TextView
    private lateinit var streakView: TextView
    private lateinit var effectsView: TextView
    private lateinit var statusView: TextView
    private lateinit var openArticleButton: Button
    private var clockDate: LocalDate = LocalDate.of(2026, 5, 11)
    private var articleOpen: Boolean = false
    private var currentStepLabel: String = "Ready"
    private val invoked = mutableListOf<String>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        Prefs.attach(this)
        page = ReadingChallengePageActionPrefix(this)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 36, 32, 32)
            setBackgroundColor(Color.parseColor("#FAFAFC"))
        }

        val title = TextView(this).apply {
            text = "Wikipedia Reading Challenge"
            textSize = 22f
            setTextColor(Color.parseColor("#111827"))
        }
        root.addView(title)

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

        val joinButton = Button(this).apply {
            text = "Join challenge"
            bindId(this, "join_challenge_btn")
            setOnClickListener {
                runBlocking { page.enroll(clockDate) }
                invoked += "ReadingChallengePageActionPrefix.enroll"
                currentStepLabel = "ui: enroll"
                syncSurface()
            }
        }
        content.addView(joinButton)

        openArticleButton = Button(this).apply {
            text = "Open article"
            bindId(this, "open_article_btn")
            setOnClickListener {
                articleOpen = true
                text = "Article open"
                runBlocking { page.openArticle(clockDate) }
                invoked += "ReadingChallengePageActionPrefix.openArticle>PageLoadCompleteActionPrefix.onPageLoadComplete"
                currentStepLabel = "ui: openArticle"
                syncSurface()
            }
        }
        content.addView(openArticleButton)

        val refreshButton = Button(this).apply {
            text = "Refresh"
            bindId(this, "refresh_challenge_btn")
            setOnClickListener {
                page.refreshChallengeSurface(clockDate)
                invoked += "ReadingChallengePageActionPrefix.refreshChallengeSurface"
                currentStepLabel = "ui: refreshChallengeSurface"
                syncSurface()
            }
        }
        content.addView(refreshButton)

        stateView = TextView(this).apply {
            textSize = 14f
            setPadding(0, 12, 0, 4)
        }
        content.addView(stateView)

        streakView = TextView(this).apply {
            textSize = 14f
            setPadding(0, 4, 0, 4)
        }
        content.addView(streakView)

        effectsView = TextView(this).apply {
            textSize = 12f
            setTextColor(Color.parseColor("#54595D"))
            setPadding(0, 4, 0, 8)
        }
        content.addView(effectsView)

        statusView = TextView(this).apply {
            textSize = 11f
            setPadding(12, 12, 12, 12)
            setBackgroundColor(Color.parseColor("#EEF2F7"))
        }
        content.addView(statusView)

        val scroll = ScrollView(this).apply {
            addView(content)
        }
        root.addView(scroll)

        padForSystemBars(root)
        setContentView(root)

        val managed = intent?.getBooleanExtra("ltbManagedByHarness", false) ?: false
        if (!managed) {
            clockDate = LocalDate.now()
            syncSurface()
        }
    }

    fun prepare(date: LocalDate) {
        clockDate = date
        articleOpen = false
        openArticleButton.text = "Open article"
        invoked.clear()
        currentStepLabel = "mounted given"
        syncSurface()
    }

    fun renderLiveState(stepLabel: String) {
        currentStepLabel = stepLabel
        syncSurface()
    }

    fun invokedProductionMethods(): List<String> = invoked.toList()

    fun pageOwner(): ReadingChallengePageActionPrefix = page

    private fun syncSurface() {
        stepView.text = "Step: $currentStepLabel"
        val snap = page.snapshot(clockDate)
        val effects = RuntimeChallengeEffects.snapshot()
        stateView.text = "State: ${snap.stateName}"
        streakView.text = "Streak: ${snap.streak}"
        effectsView.text = "Effects: ${if (effects.isEmpty()) "none" else effects.joinToString(", ")}"
        statusView.text = buildString {
            append("clockDate=").append(clockDate.toString()).append('\n')
            append("featureAvailable=").append(snap.featureAvailable).append('\n')
            append("state=").append(snap.stateName).append('\n')
            append("streak=").append(snap.streak).append('\n')
            append("enrolled=").append(Prefs.readingChallengeEnrolled).append('\n')
            append("lastReadDate=").append(Prefs.readingChallengeLastReadDate.ifEmpty { "null" }).append('\n')
            append("enrollmentDate=").append(Prefs.readingChallengeEnrollmentDate.ifEmpty { "null" })
        }
    }

    private fun bindId(view: View, id: String) {
        view.contentDescription = id
        view.tag = id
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
