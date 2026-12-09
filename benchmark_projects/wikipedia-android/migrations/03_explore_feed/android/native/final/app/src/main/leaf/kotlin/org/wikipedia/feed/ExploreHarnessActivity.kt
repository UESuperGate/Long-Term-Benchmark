package org.wikipedia.feed

import android.app.Activity
import android.content.SharedPreferences
import android.graphics.Color
import android.graphics.Typeface
import android.os.Build
import android.os.Bundle
import android.view.View
import android.view.Window
import android.view.WindowInsets
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject

/** Interactive host Activity for Wikipedia Explore / Home feed UI and harness evaluation. */
class ExploreHarnessActivity : Activity() {
    private var runtime: ExploreRuntime? = null
    private var owner: ExploreActionPrefix? = null
    private var prefs: SharedPreferences? = null

    private lateinit var stepView: TextView
    private lateinit var statusView: TextView
    private lateinit var cardsContainer: LinearLayout
    private lateinit var interestContainer: LinearLayout
    private lateinit var modulesContainer: LinearLayout
    private lateinit var snapshotView: TextView

    private var currentStepLabel: String = "Ready"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(24, 28, 24, 24)
            setBackgroundColor(Color.parseColor("#FAFAFC"))
        }

        val titleView = TextView(this).apply {
            text = "Wikipedia Explore"
            textSize = 20f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.parseColor("#111827"))
        }
        root.addView(titleView)

        stepView = TextView(this).apply {
            textSize = 12f
            setTextColor(Color.parseColor("#2563EB"))
            setPadding(0, 4, 0, 8)
            text = "Step: Ready"
        }
        root.addView(stepView)

        val tabRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 8)
        }
        tabRow.addView(Button(this).apply {
            text = "Community"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "home_tab_COMMUNITY")
            setOnClickListener {
                currentStepLabel = "ui: selectHomeTab(COMMUNITY)"
                owner?.selectHomeTab("COMMUNITY")
                syncSurface("")
            }
        })
        tabRow.addView(Button(this).apply {
            text = "For you"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "home_tab_FOR_YOU")
            setOnClickListener {
                currentStepLabel = "ui: selectHomeTab(FOR_YOU)"
                owner?.selectHomeTab("FOR_YOU")
                syncSurface("")
            }
        })
        root.addView(tabRow)

        val scrollContent = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }

        statusView = TextView(this).apply {
            textSize = 13f
            setTextColor(Color.parseColor("#1F2937"))
            setPadding(0, 4, 0, 6)
        }
        scrollContent.addView(statusView)

        val prefRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 2, 0, 6)
        }
        prefRow.addView(Button(this).apply {
            text = "Prefer Personalized"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "home_pref_PERSONALIZED_btn")
            setOnClickListener { choosePreference("PERSONALIZED") }
        })
        prefRow.addView(Button(this).apply {
            text = "Prefer Community"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "home_pref_COMMUNITY_btn")
            setOnClickListener { choosePreference("COMMUNITY") }
        })
        scrollContent.addView(prefRow)

        val retryRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 2, 0, 6)
        }
        retryRow.addView(Button(this).apply {
            text = "Retry Community"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "community_retry_btn")
            setOnClickListener {
                currentStepLabel = "ui: retryCommunityLoad"
                owner?.retryCommunityLoad()
                syncSurface("")
            }
        })
        retryRow.addView(Button(this).apply {
            text = "Retry More"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "community_inline_retry_btn")
            setOnClickListener {
                currentStepLabel = "ui: retryCommunityLoadMore"
                owner?.retryCommunityLoadMore()
                syncSurface("")
            }
        })
        retryRow.addView(Button(this).apply {
            text = "Retry For You"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "foryou_retry_btn")
            setOnClickListener {
                currentStepLabel = "ui: retryForYouLoad"
                owner?.retryForYouLoad()
                syncSurface("")
            }
        })
        scrollContent.addView(retryRow)

        cardsContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 4, 0, 6)
        }
        scrollContent.addView(cardsContainer)

        val interestHeader = TextView(this).apply {
            text = "Personalization & Interests"
            textSize = 13f
            setTypeface(null, Typeface.BOLD)
            setPadding(0, 6, 0, 2)
        }
        scrollContent.addView(interestHeader)

        val interestBtnRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 2, 0, 4)
        }
        interestBtnRow.addView(Button(this).apply {
            text = "Customize Interests"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "open_interest_editor_btn")
            setOnClickListener { openInterestEditor() }
        })
        interestBtnRow.addView(Button(this).apply {
            text = "Finish Interests"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "finish_interest_edit_btn")
            setOnClickListener {
                currentStepLabel = "ui: finishInterestEditing"
                owner?.finishInterestEditing()
                syncSurface("")
            }
        })
        scrollContent.addView(interestBtnRow)

        interestContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 2, 0, 6)
        }
        scrollContent.addView(interestContainer)

        val modulesHeader = TextView(this).apply {
            text = "For You Modules"
            textSize = 13f
            setTypeface(null, Typeface.BOLD)
            setPadding(0, 6, 0, 2)
        }
        scrollContent.addView(modulesHeader)

        val modulesActionRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 2, 0, 4)
        }
        modulesActionRow.addView(Button(this).apply {
            text = "Disable Modules"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "disable_foryou_modules_btn")
            setOnClickListener { disableDefaultModules() }
        })
        modulesActionRow.addView(Button(this).apply {
            text = "Confirm All Off"
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            bindId(this, "confirm_all_modules_off_btn")
            setOnClickListener {
                currentStepLabel = "ui: confirmAllModulesOff"
                owner?.confirmAllModulesOff()
                syncSurface("")
            }
        })
        scrollContent.addView(modulesActionRow)

        modulesContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 2, 0, 6)
        }
        scrollContent.addView(modulesContainer)

        snapshotView = TextView(this).apply {
            textSize = 11f
            setPadding(10, 10, 10, 10)
            setBackgroundColor(Color.parseColor("#EEF2F7"))
            setTextColor(Color.parseColor("#374151"))
        }
        scrollContent.addView(snapshotView)

        val scroll = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
            addView(scrollContent)
        }
        root.addView(scroll)

        padForSystemBars(root)
        setContentView(root)

        val managed = intent?.getBooleanExtra("ltbManagedByHarness", false) == true
        if (!managed) {
            val defaultPrefs = getSharedPreferences("explore-runtime", 0)
            val rt = ExploreRuntime(JSONObject().put("selectedTab", "COMMUNITY"), JSONObject(), defaultPrefs)
            val ap = ExploreActionPrefix(rt)
            mount(rt, ap, defaultPrefs)
        }
    }

    fun mount(rt: ExploreRuntime, ap: ExploreActionPrefix, sharedPrefs: SharedPreferences) {
        runtime = rt
        owner = ap
        prefs = sharedPrefs
        ap.enterHome()
        renderLiveState("mounted", "")
    }

    fun renderLiveState(stepLabel: String, snapshotJson: String) {
        currentStepLabel = stepLabel.ifEmpty { "Ready" }
        syncSurface(snapshotJson)
    }

    private fun choosePreference(preference: String) {
        val rt = runtime ?: return
        currentStepLabel = "ui: chooseHomePreference($preference)"
        rt.persistence.put("homePreference", preference)
        commitPersistence(rt)
        syncSurface("")
    }

    private fun openInterestEditor() {
        val rt = runtime ?: return
        currentStepLabel = "ui: openInterestEditor"
        rt.state.put("interestEditorOpen", true)
        if (rt.state.optJSONObject("interestEditor") == null) {
            rt.state.put(
                "interestEditor",
                JSONObject()
                    .put("initialSelections", JSONArray(listOf("topic:technology")))
                    .put("currentSelections", JSONArray(listOf("topic:technology")))
                    .put("interestsUpdated", false)
            )
        }
        syncSurface("")
    }

    private fun toggleInterest(language: String, apiTitle: String) {
        val rt = runtime ?: return
        currentStepLabel = "ui: toggleInterestArticle($language:$apiTitle)"
        val key = "$language:$apiTitle"
        val articles = rt.persistence.optJSONArray("interestArticles") ?: JSONArray()
        val updated = JSONArray()
        var removed = false
        for (i in 0 until articles.length()) {
            val item = articles.optString(i)
            if (item == key) {
                removed = true
            } else if (item.isNotEmpty()) {
                updated.put(item)
            }
        }
        if (!removed) {
            updated.put(key)
        }
        rt.persistence.put("interestArticles", updated)
        rt.persistence.put("forYouCacheBeforeReload", "")
        val editor = rt.state.optJSONObject("interestEditor") ?: JSONObject()
        editor.put("interestsUpdated", true)
        editor.put("pendingResult", 100)
        rt.state.put("interestEditor", editor)
        commitPersistence(rt)
        syncSurface("")
    }

    private fun hideCard(title: String) {
        val rt = runtime ?: return
        currentStepLabel = "ui: hideForYouCard($title)"
        val hidden = rt.persistence.optJSONArray("hiddenCards") ?: JSONArray()
        var exists = false
        for (i in 0 until hidden.length()) {
            if (hidden.optString(i) == title) {
                exists = true
                break
            }
        }
        if (!exists) {
            hidden.put(title)
        }
        rt.persistence.put("hiddenCards", hidden)
        val forYou = rt.state.optJSONObject("forYou")
        val modules = forYou?.optJSONArray("modules")
        if (modules != null) {
            for (i in 0 until modules.length()) {
                val mod = modules.optJSONObject(i) ?: continue
                val cards = mod.optJSONArray("cards") ?: continue
                val filtered = JSONArray()
                for (j in 0 until cards.length()) {
                    val card = cards.optString(j)
                    if (card != title) filtered.put(card)
                }
                mod.put("cards", filtered)
            }
        }
        commitPersistence(rt)
        syncSurface("")
    }

    private fun disableDefaultModules() {
        val rt = runtime ?: return
        currentStepLabel = "ui: disableForYouModules"
        setModuleHidden(rt, "BASED_ON_INTEREST", true)
        setModuleHidden(rt, "BECAUSE_YOU_READ", true)
        commitPersistence(rt)
        syncSurface("")
    }

    private fun toggleModule(moduleKey: String) {
        val rt = runtime ?: return
        currentStepLabel = "ui: toggleForYouModule($moduleKey)"
        val vis = rt.state.optJSONObject("forYouModuleVisibility") ?: defaultVisibility()
        val currentlyVisible = vis.optBoolean(moduleKey, true)
        setModuleHidden(rt, moduleKey, currentlyVisible)
        val updatedVis = rt.state.optJSONObject("forYouModuleVisibility") ?: defaultVisibility()
        val allHidden = MODULE_KEYS.all { !updatedVis.optBoolean(it, true) }
        if (allHidden) {
            rt.state.put("pendingAllModulesOffConfirmation", true)
        }
        commitPersistence(rt)
        syncSurface("")
    }

    private fun setModuleHidden(rt: ExploreRuntime, moduleKey: String, hidden: Boolean) {
        val vis = rt.state.optJSONObject("forYouModuleVisibility") ?: defaultVisibility()
        vis.put(moduleKey, !hidden)
        rt.state.put("forYouModuleVisibility", vis)
        val hiddenArr = JSONArray()
        for (key in MODULE_KEYS) {
            if (!vis.optBoolean(key, true)) {
                hiddenArr.put(key)
            }
        }
        rt.persistence.put("hiddenModules", hiddenArr)
    }

    private fun defaultVisibility(): JSONObject = JSONObject()
        .put("BASED_ON_INTEREST", true)
        .put("BECAUSE_YOU_READ", true)
        .put("CONTINUE_READING", true)

    private fun commitPersistence(rt: ExploreRuntime) {
        prefs?.edit()?.putString("production-persistence", rt.persistence.toString())?.commit()
    }

    private fun syncSurface(snapshotJson: String) {
        stepView.text = "Step: $currentStepLabel"
        val rt = runtime
        if (rt == null) {
            statusView.text = "Tab: COMMUNITY"
            snapshotView.text = snapshotJson
            return
        }
        val state = rt.state
        val persistence = rt.persistence
        val selectedTab = state.optString("selectedTab", "COMMUNITY")
        val fyPhase = state.optString("forYouPhase", state.optJSONObject("forYou")?.optString("phase", "idle") ?: "idle")
        val commPhase = state.optJSONObject("community")?.optString("phase", state.optString("communityPhase", "idle")) ?: "idle"
        val lang = state.optString("activeLanguage", persistence.optString("homeLanguage", "en"))
        statusView.text = "Tab: $selectedTab | ForYou: $fyPhase | Community: $commPhase | Lang: $lang | Pref: ${persistence.optString("homePreference", "none")}"

        cardsContainer.removeAllViews()
        val commCards = state.optJSONObject("community")?.optJSONArray("cards")
        if (commCards != null && commCards.length() > 0) {
            cardsContainer.addView(TextView(this).apply {
                text = "Community Cards: " + (0 until commCards.length()).joinToString(", ") { commCards.optString(it) }
                textSize = 12f
            })
        }

        val cardTitles = linkedSetOf<String>()
        val fyModules = state.optJSONObject("forYou")?.optJSONArray("modules")
        if (fyModules != null) {
            for (i in 0 until fyModules.length()) {
                val mod = fyModules.optJSONObject(i) ?: continue
                val cards = mod.optJSONArray("cards") ?: continue
                for (j in 0 until cards.length()) {
                    val card = cards.optString(j)
                    if (card.isNotEmpty()) cardTitles += card
                }
            }
        }
        if (cardTitles.isEmpty()) {
            cardTitles += "Ada_Lovelace"
        }
        for (title in cardTitles) {
            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 2, 0, 2)
                addView(TextView(this@ExploreHarnessActivity).apply {
                    text = "Card: $title"
                    textSize = 12f
                    layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                })
                addView(Button(this@ExploreHarnessActivity).apply {
                    text = "Hide $title"
                    bindId(this, "hide_card_${title}_btn")
                    setOnClickListener { hideCard(title) }
                })
            }
            cardsContainer.addView(row)
        }

        interestContainer.removeAllViews()
        val interestRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 2, 0, 2)
            addView(TextView(this@ExploreHarnessActivity).apply {
                text = "Interest: en:Ada_Lovelace"
                textSize = 12f
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
            addView(Button(this@ExploreHarnessActivity).apply {
                text = "Toggle Ada"
                bindId(this, "toggle_interest_en_Ada_Lovelace_btn")
                setOnClickListener { toggleInterest("en", "Ada_Lovelace") }
            })
        }
        interestContainer.addView(interestRow)

        modulesContainer.removeAllViews()
        val vis = state.optJSONObject("forYouModuleVisibility") ?: defaultVisibility()
        for (key in MODULE_KEYS) {
            val visible = vis.optBoolean(key, true)
            modulesContainer.addView(LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 2, 0, 2)
                addView(TextView(this@ExploreHarnessActivity).apply {
                    text = "$key: ${if (visible) "ON" else "OFF"}"
                    textSize = 12f
                    layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                })
                addView(Button(this@ExploreHarnessActivity).apply {
                    text = "Toggle $key"
                    bindId(this, "toggle_module_${key}_btn")
                    setOnClickListener { toggleModule(key) }
                })
            })
        }

        snapshotView.text = if (snapshotJson.isNotEmpty()) {
            snapshotJson
        } else {
            "state=${state}\npersistence=${persistence}"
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
                val bars = insets.getInsets(
                    WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout()
                )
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

    companion object {
        private val MODULE_KEYS = listOf("BASED_ON_INTEREST", "BECAUSE_YOU_READ", "CONTINUE_READING")
    }
}
