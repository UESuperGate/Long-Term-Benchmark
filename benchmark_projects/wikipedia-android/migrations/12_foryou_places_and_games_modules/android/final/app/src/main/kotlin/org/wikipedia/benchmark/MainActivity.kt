package org.wikipedia.benchmark

import android.app.Activity
import android.graphics.Color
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

/** Launcher activity for Wikipedia final (r/50598): renders interactive For You Places, Games, and Settings controls. */
class MainActivity : Activity() {
    private lateinit var owner: PlacesGamesFeedOwner
    private lateinit var stepView: TextView
    private lateinit var topBar: LinearLayout
    private lateinit var snackbarBanner: LinearLayout
    private lateinit var contentContainer: LinearLayout
    private var currentStepLabel: String = "Ready"

    fun pageOwner(): PlacesGamesFeedOwner = owner

    fun renderLiveState(stepLabel: String, @Suppress("UNUSED_PARAMETER") snapshotJson: String) {
        currentStepLabel = stepLabel
        refreshUi()
    }

    private fun View.bindSemanticId(id: String) {
        contentDescription = id
        tag = id
    }

    private fun compactButton(label: String, semanticId: String, enabled: Boolean = true, onClick: () -> Unit): Button =
        Button(this).apply {
            text = label
            textSize = 12f
            isAllCaps = false
            isEnabled = enabled
            minHeight = 0
            minimumHeight = 0
            setPadding(16, 10, 16, 10)
            bindSemanticId(semanticId)
            setOnClickListener { onClick() }
        }

    private fun dispatchUi(event: JSONObject, label: String) {
        owner.dispatch(event)
        currentStepLabel = label
        refreshUi()
    }

    private fun moduleTitle(key: String): String = when (key) {
        "BASED_ON_INTEREST" -> "Based on your interests"
        "BECAUSE_YOU_READ" -> "Because you read"
        "CONTINUE_READING" -> "Continue reading"
        "PLACES_OF_INTEREST" -> "Places of interest"
        "GAMES" -> "Games"
        else -> key
    }

    private fun configTitle(cfgType: String): String = when (cfgType) {
        "INTERESTS" -> "Your interests"
        "LOCATION" -> "Your location"
        "READING_HISTORY" -> "Reading history"
        "LANGUAGES" -> "Languages"
        else -> cfgType
    }

    private fun refreshUi() {
        stepView.text = "Wikipedia For You (r/50598) · $currentStepLabel"
        topBar.removeAllViews()
        snackbarBanner.removeAllViews()
        contentContainer.removeAllViews()

        val snap = owner.snapshot()
        val activityName = if (snap.isNull("activity")) null else snap.optString("activity")
        val selectedTab = snap.optString("selectedTab", "FOR_YOU")
        val wikiLang = snap.optString("wikiSiteLanguage", "en")

        topBar.addView(compactButton("Open Feed", "wiki_open_feed") {
            dispatchUi(JSONObject().put("name", "openFeed"), "ui: openFeed")
        })
        topBar.addView(TextView(this).apply {
            text = "  ${activityName ?: "closed"} · $selectedTab · $wikiLang"
            textSize = 12f
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        })

        val snack = owner.uiActiveSnackbar()
        if (snack != null) {
            snackbarBanner.visibility = View.VISIBLE
            snackbarBanner.addView(TextView(this).apply {
                text = snack.optString("message", "")
                textSize = 12f
                setTextColor(Color.WHITE)
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
            val actionLabel = snack.optString("actionLabel", "Undo").ifEmpty { "Undo" }
            snackbarBanner.addView(compactButton(actionLabel, "snackbar_action_btn") {
                dispatchUi(JSONObject().put("name", "tapSnackbarAction"), "ui: tapSnackbarAction")
            })
        } else {
            snackbarBanner.visibility = View.GONE
        }

        val settings = snap.optJSONObject("settings")
        if (settings != null) {
            renderSettings(settings)
        } else if (activityName != null) {
            renderFeed(snap, wikiLang)
        } else {
            contentContainer.addView(TextView(this).apply {
                text = "Feed not opened yet. Tap Open Feed to launch HomeActivity."
                textSize = 13f
                setPadding(0, 12, 0, 12)
            })
        }
    }

    private fun renderSettings(settings: JSONObject) {
        val bar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 4, 0, 8)
        }
        bar.addView(compactButton("← Feed", "settings_return_to_feed_btn") {
            dispatchUi(JSONObject().put("name", "returnToFeed"), "ui: returnToFeed")
        })
        bar.addView(compactButton("Modules", "settings_modules_btn") {
            dispatchUi(JSONObject().put("name", "openForYouModulesSettings"), "ui: openForYouModulesSettings")
        })
        bar.addView(compactButton("Feed config", "settings_feed_config_btn") {
            dispatchUi(JSONObject().put("name", "openFeedConfiguration"), "ui: openFeedConfiguration")
        })
        contentContainer.addView(bar)

        if (settings.optBoolean("allOffDialogVisible", false)) {
            val dlg = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(14, 14, 14, 14)
                setBackgroundColor(Color.parseColor("#FFF0F0"))
            }
            dlg.addView(TextView(this).apply {
                text = "All For You modules disabled. Keep at least one module?"
                textSize = 13f
                setPadding(0, 0, 0, 8)
            })
            val dlgRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            dlgRow.addView(compactButton("Cancel", "settings_all_off_cancel_btn") {
                dispatchUi(JSONObject().put("name", "cancelAllModulesOff"), "ui: cancelAllModulesOff")
            })
            dlgRow.addView(compactButton("Confirm", "settings_all_off_confirm_btn") {
                dispatchUi(JSONObject().put("name", "confirmAllModulesOff"), "ui: confirmAllModulesOff")
            })
            dlg.addView(dlgRow)
            contentContainer.addView(dlg)
        }

        val screen = settings.optString("screen", "forYouModules")
        if (screen == "feedConfiguration") {
            val types = settings.optJSONArray("feedConfigTypes") ?: JSONArray()
            for (i in 0 until types.length()) {
                val cfgType = types.getString(i)
                contentContainer.addView(compactButton(configTitle(cfgType), "settings_config_$cfgType") {
                    if (cfgType == "LOCATION") {
                        dispatchUi(JSONObject().put("name", "tapFeedConfigLocation"), "ui: tapFeedConfigLocation")
                    }
                })
            }
        } else {
            val avail = settings.optJSONArray("availableModuleKeys") ?: JSONArray()
            val hiddenArr = settings.optJSONArray("hiddenModuleKeys") ?: JSONArray()
            val hiddenSet = (0 until hiddenArr.length()).map { hiddenArr.getString(it) }.toSet()
            for (i in 0 until avail.length()) {
                val key = avail.getString(i)
                val isHidden = hiddenSet.contains(key)
                val label = "${if (isHidden) "[OFF]" else "[ON]"} ${moduleTitle(key)}"
                contentContainer.addView(compactButton(label, "settings_module_toggle_$key") {
                    dispatchUi(
                        JSONObject().put("name", "toggleForYouModule").put("moduleKey", key).put("visible", isHidden),
                        "ui: toggleForYouModule $key"
                    )
                })
            }
        }
    }

    private fun renderFeed(snap: JSONObject, wikiLang: String) {
        val actionsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 4, 0, 6)
        }
        actionsRow.addView(compactButton("Refresh", "feed_refresh_btn") {
            dispatchUi(JSONObject().put("name", "refreshForYou"), "ui: refreshForYou")
        })
        actionsRow.addView(compactButton("Modules Settings", "feed_modules_settings_btn") {
            dispatchUi(JSONObject().put("name", "openForYouModulesSettings"), "ui: openForYouModulesSettings")
        })
        contentContainer.addView(actionsRow)

        val langs = owner.uiFeedLanguages()
        if (langs.isNotEmpty()) {
            val langRow = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, 2, 0, 8)
            }
            for (lang in langs) {
                langRow.addView(compactButton(if (lang == wikiLang) "[$lang]" else lang, "feed_lang_$lang") {
                    dispatchUi(
                        JSONObject().put("name", "selectFeedLanguage").put("language", lang),
                        "ui: selectFeedLanguage $lang"
                    )
                })
            }
            contentContainer.addView(langRow)
        }

        val forYou = snap.optJSONObject("forYou") ?: JSONObject()
        if (forYou.optBoolean("isInitialLoading", false)) {
            contentContainer.addView(TextView(this).apply { text = "Loading For You..."; textSize = 12f })
        }
        if (!forYou.isNull("error")) {
            contentContainer.addView(TextView(this).apply {
                text = "Error: ${forYou.optString("error")}"
                textSize = 12f
                setTextColor(Color.parseColor("#B00020"))
            })
        }
        if (!forYou.isNull("emptyState")) {
            contentContainer.addView(TextView(this).apply {
                text = "Empty: ${forYou.optString("emptyState")}"
                textSize = 12f
            })
        }

        val moduleKeys = forYou.optJSONArray("moduleKeys") ?: JSONArray()
        val placesMod = forYou.optJSONObject("placesModule")
        val gamesMod = forYou.optJSONObject("gamesModule")

        for (i in 0 until moduleKeys.length()) {
            val key = moduleKeys.getString(i)
            val card = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(12, 10, 12, 10)
                setBackgroundColor(Color.parseColor("#F4F6FA"))
            }
            val header = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            header.addView(TextView(this).apply {
                text = moduleTitle(key)
                textSize = 13f
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
            header.addView(compactButton("Hide", "hide_module_$key") {
                dispatchUi(JSONObject().put("name", "hideModule").put("moduleKey", key), "ui: hideModule $key")
            })
            card.addView(header)

            if (key == "PLACES_OF_INTEREST" && placesMod != null) {
                renderPlacesModule(card, placesMod)
            } else if (key == "GAMES" && gamesMod != null) {
                renderGamesModule(card, gamesMod)
            }
            contentContainer.addView(card)
        }
    }

    private fun renderPlacesModule(container: LinearLayout, placesMod: JSONObject) {
        val mode = placesMod.optString("mode", "")
        if (mode == "loading") {
            container.addView(TextView(this).apply {
                text = "Loading places nearby..."
                textSize = 12f
            })
        } else if (mode == "location_prompt") {
            val prompt = placesMod.optJSONObject("promptCard")
            if (prompt != null) {
                container.addView(TextView(this).apply {
                    text = prompt.optString("title", "")
                    textSize = 12f
                    setPadding(0, 4, 0, 4)
                })
                container.addView(compactButton(prompt.optString("buttonText", "Go to Places"), "places_prompt_cta_btn") {
                    dispatchUi(JSONObject().put("name", "tapPlacesPromptCta"), "ui: tapPlacesPromptCta")
                })
            }
        } else {
            val cards = placesMod.optJSONArray("cards") ?: JSONArray()
            for (idx in 0 until cards.length()) {
                val item = cards.getJSONObject(idx)
                val row = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(0, 4, 0, 4)
                }
                val title = item.optString("displayText", item.optString("title", ""))
                val dist = item.optString("distance", "")
                val footer = item.optString("footerText", "")
                row.addView(compactButton("$title · $dist · $footer", "places_card_$idx") {
                    dispatchUi(JSONObject().put("name", "tapPlacesCard").put("index", idx), "ui: tapPlacesCard $idx")
                }.apply {
                    layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                })
                row.addView(compactButton("Hide", "places_card_hide_$idx") {
                    dispatchUi(JSONObject().put("name", "hidePlacesCard").put("index", idx), "ui: hidePlacesCard $idx")
                })
                container.addView(row)
            }
        }
    }

    private fun renderGamesModule(container: LinearLayout, gamesMod: JSONObject) {
        if (gamesMod.optBoolean("isLoading", false)) {
            container.addView(TextView(this).apply {
                text = "Loading games..."
                textSize = 12f
            })
        }
        val cards = gamesMod.optJSONArray("cards") ?: JSONArray()
        for (idx in 0 until cards.length()) {
            val item = cards.getJSONObject(idx)
            val type = item.optString("type", "")
            if (type == "wikiGame") {
                val gameState = item.optString("gameState", "")
                val summary = buildString {
                    append("${item.optString("game")} · ${item.optString("date")} · $gameState")
                    if (item.has("currentQuestion")) append(" · Q${item.optInt("currentQuestion")}")
                    if (item.has("score")) append(" · ${item.optInt("score")}/${item.optInt("totalQuestions")} (streak ${item.optInt("currentStreak")})")
                }
                container.addView(TextView(this).apply {
                    text = summary
                    textSize = 12f
                    setPadding(0, 4, 0, 4)
                })
                val ev1 = item.optJSONObject("event1")
                if (ev1 != null) {
                    container.addView(compactButton(ev1.optString("text", ""), "game_event_card_${idx}_0") {
                        dispatchUi(
                            JSONObject().put("name", "tapGameEventCard").put("cardIndex", idx).put("eventIndex", 0),
                            "ui: tapGameEventCard $idx 0"
                        )
                    })
                }
                val ev2 = item.optJSONObject("event2")
                if (ev2 != null) {
                    container.addView(compactButton(ev2.optString("text", ""), "game_event_card_${idx}_1") {
                        dispatchUi(
                            JSONObject().put("name", "tapGameEventCard").put("cardIndex", idx).put("eventIndex", 1),
                            "ui: tapGameEventCard $idx 1"
                        )
                    })
                }
                val btnRow = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    setPadding(0, 4, 0, 4)
                }
                btnRow.addView(compactButton(item.optString("buttonText", "Play"), "game_action_btn_$idx") {
                    dispatchUi(JSONObject().put("name", "tapGameActionButton").put("cardIndex", idx), "ui: tapGameActionButton $idx")
                })
                btnRow.addView(compactButton("Hide", "game_card_hide_$idx") {
                    dispatchUi(JSONObject().put("name", "hideGameCard").put("index", idx), "ui: hideGameCard $idx")
                })
                container.addView(btnRow)
            } else if (type == "gamesPrompt") {
                container.addView(TextView(this).apply {
                    text = item.optString("title", "")
                    textSize = 12f
                    setPadding(0, 4, 0, 4)
                })
                container.addView(compactButton(item.optString("buttonText", "Games hub"), "games_hub_prompt_btn") {
                    dispatchUi(JSONObject().put("name", "tapGamesHubPrompt"), "ui: tapGamesHubPrompt")
                })
            }
        }
    }

    /** targetSdk 37 lays out edge-to-edge, so the root must inset itself below the status bar. */
    private fun View.padForSystemBars() {
        val left = paddingLeft
        val top = paddingTop
        val right = paddingRight
        val bottom = paddingBottom
        setOnApplyWindowInsetsListener { v, insets ->
            val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
            v.setPadding(left + bars.left, top + bars.top, right + bars.right, bottom + bars.bottom)
            insets
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        owner = PlacesGamesFeedOwner(this)
        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            owner.mount(JSONObject())
        }
        stepView = TextView(this).apply {
            text = "Wikipedia For You"
            textSize = 15f
            setPadding(0, 0, 0, 6)
        }
        topBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 6)
        }
        snackbarBanner = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(12, 8, 12, 8)
            setBackgroundColor(Color.parseColor("#323232"))
            visibility = View.GONE
        }
        contentContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        val scroll = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
            addView(contentContainer)
        }
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(24, 36, 24, 24)
            addView(stepView)
            addView(topBar)
            addView(snackbarBanner)
            addView(scroll)
        }
        root.padForSystemBars()
        setContentView(root)
        if (!managed) {
            currentStepLabel = "preview"
            refreshUi()
        }
    }
}
