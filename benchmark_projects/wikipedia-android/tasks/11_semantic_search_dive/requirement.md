# Semantic search phase 2 (deep dive)

Wikipedia Android `r/50612-r-2026-10-19` → `r/50616-r-2026-11-03`.

This release introduces **Semantic Search Phase 2 (Dive)**: an A/B-tested deep-dive search experience gated by remote configuration and language eligibility, with an entry card above lexical search results, a dedicated semantic results sheet with attribution metadata, passage highlighting on article navigation, reworked `apps-search` Test Kitchen instrumentation, Settings controls, and a two-stage feedback prompt.

## Gating, cohort & Settings

- `RemoteConfig.config.androidv1` replaces `hybridSearchEnabled` / `hybridSearchLanguages` with `semanticSearchEnabledv2` and `semanticSearchLanguagesv2`.
- `SemanticSearchAbTest` (`name = "semantic-search-phase-2"`, 2 groups: `0` = `"control"`, `1` = `"treatment"`):
  - `isTestActive()` is true when `Prefs.semanticSearchIsTestActive` or `androidv1.semanticSearchEnabledv2` is true.
  - `isLanguageSupported(lang)` is true when `Prefs.semanticSearchLanguageOverride` or `semanticSearchLanguagesv2` contains `lang` (case-insensitive).
  - `isSemanticSearchEligible(lang)` = `isTestActive() && isLanguageSupported(lang)`.
  - `isSemanticSearchEnabled(lang)` = `isSemanticSearchEligible(lang) && group != GROUP_1 && Prefs.isSemanticSearchEnabled`.
  - `isSemanticSearchSettingVisible()` = `isTestActive() && group != GROUP_1`.
  - `runIfEligible(fn)` runs `fn` if any of `appLanguageCodes` is eligible.
- Preferences: `semanticSearchEnabled` (default `true`), `semanticSearchFirstUse` (default `true`), `semanticSearchOverrideSupportedLanguage` (default `false`), `semanticSearchIsTestActive` (default `false`).
- When eligible, `SearchResultsViewModel` sends an experiment exposure (`maybeSendExposureEvent`, capped at **3** total exposures per install via `ab_test_exposure_sent_semantic-search-phase-2`) for both control and treatment when a non-blank search query debounces (except when `invokeSource == PLACES` or `!Prefs.isSemanticSearchEnabled`).
- In Settings, the `semanticSearchSettingsCategory` and `semanticSearchEnabled` switch are visible when `isSemanticSearchSettingVisible()` is true; toggling sends an `apps-search` interaction (`action = "enable" | "disable"`, `actionSource = "settings"`, `actionSubtype = "semantic_search"`) with the experiment attached when eligible.

## Search instrumentation & entry card

- `SearchActivity` attaches the `semantic-search-phase-2` experiment to its `"apps-search"` instrument (`defaultActionSource = "search"`, `funnel = "search"`) when eligible.
- `SearchFragment` removes `search_impression` and instead emits `impression` (`actionSubtype = invokeSource.value`) only when eligible.
- `RecentSearchesFragment` removes the `recent_search` click event.
- `SearchResultsFragment`:
  - Removes `search_init` and emits `init` when eligible (`actionSubtype = "recent_search"` and `elementId = "search_result"` when triggered from a recent search; `actionContext = {"query": query, "query_trunc": query.length > 256}`).
  - On lexical results load, emits `show_search_result` and (when eligible) `impression` (`elementId = "search_result"`, `actionSubtype = "lexical_result"`). Treatment includes `search_id_sem` in `actionContext`; control omits it.
  - On lexical result click, emits `search_result_click` and (when eligible) `click` (`elementId = "search_result"`, `actionSubtype = "lexical_result"`).
  - Changing the search term or language clears `lastXSearchIdSemantic`.
- `SearchResultsScreen`:
  - Shows `SemanticSearchEntryCard` (`betaLabel = "semantic_search_beta_label"`) when `isSemanticSearchEnabled && invokeSource != PLACES && !searchTerm.isNullOrBlank() && !isError`.
  - Suppresses the `NoResults` placeholder whenever semantic search is effectively enabled.
  - Tapping the entry card clears `isSemanticSearchFirstUse`, emits `click` (`elementId = "enter_semantic_search"`) plus `try_now_button` if first use, and opens `SemanticSearchResultsDialog`.
  - Tapping close disables `Prefs.isSemanticSearchEnabled`, emits `click` (`elementId = "close_semantic_button"`), and shows snackbar `semantic_search_snackbar_message` with action `semantic_search_snackbar_action_label` opening `SettingsActivity`.
  - Tapping info emits `click` (`elementId = "info_button"`) and opens `SemanticSearchInfoDialog`, which logs `impression` (`actionSubtype = "feature_info"`, `elementId = "feature_info"`). Tapping **Learn more** logs `click` (`actionSubtype = "feature_info"`, `elementId = "learn_more_button"`), opens `https://www.mediawiki.org/wiki/Readers/Information_Retrieval/Phase_2`, and dismisses the dialog; tapping **Close** logs `click` (`actionSubtype = "feature_info"`, `elementId = "close_info_button"`) and dismisses the dialog.

## Semantic results, attribution & highlighting

- `SemanticSearchResultsViewModel` queries `fullTextSearch(..., semanticSearchType = "hl")`, reads `x-search-id` into `lastXSearchIdSemantic`, sorts pages by `index`, emits `impression` (`semantic_result` with `search_id_sem`, or `semantic_result_empty` with `null` context), and notifies `SearchResultsFragment` of `lastXSearchIdSemantic`.
- For each result, `loadAttribution` fetches Core REST attribution (`totalUnique`, `referenceCount`, `lastUpdated`) and merges it into the result item; attribution failures are ignored safely.
- Quotation marks: `"ja"` → `"『"`, `"ar"` → `"❞"`, `"fr"` / others → `"«"`. `"ar"` uses RTL layout and shows `lastUpdated` instead of reference count.
- Tapping a semantic result extracts and HTML-decodes `<span class="searchmatch">...</span>` via `StringUtil.extractStringFromStyle`, logs `click` (`actionSubtype = "semantic_result"`, `elementId = "search_result"`), and opens `PageActivity` which executes `pcs.c1.Highlight.jumpToHighlightOrSection(...)` on load. Navigating to a section on an already-loaded page runs `pcs.c1.Highlight.clearHighlight()` before `prepareToScrollTo`.

## Feedback lifecycle & suppressions

- When `showFeedback` is true (first time semantic results load non-empty in the search session), `SemanticSearchResultsViewModel` schedules a **3 s** timer:
  - If the host `SearchActivity` is resumed when it fires, inline feedback becomes visible (`isFeedbackPending` clears, `isSemanticSearchFeedbackShown = true`).
  - If not resumed, feedback is suppressed (`error`, `actionSubtype = "cardview_result"`, `elementId = "feedback_prompt"`, `error_type = "screen_covered"`).
  - If the sheet is destroyed while `isFeedbackPending` (and not changing configs), emits `error_type = "left_article"`.
  - Submitting inline feedback emits `click` (`cardview_result`, `feedback_submit`, `score = "1"|"0"`, `text` capped at 230 chars, `search_id_sem`, `type = "SEMANTIC"`) and shows snackbar `semantic_search_results_feedback_submitted_message`.
- If the user taps a semantic result while inline feedback is visible, `deferFeedbackToArticle()` hides inline feedback and passes `showFeedback = true`, `searchId`, and the `apps-search` funnel to `PageActivity`.
- On `PageActivity`, after the page finishes loading, a **5 s** timer runs:
  - If valid and unobstructed, opens `SemanticSearchFeedbackDialog` continuing the `apps-search` funnel (`actionSubtype = "article_result"`).
  - Suppresses as `left_article` (title changed or `onDestroy` with `isFinishing`), `screen_covered` (not resumed, covered by bottom sheet, or `onDestroy` without `isFinishing`), or `started_activity` (`isCabOpen || sidePanelHandler.isVisible`).

## Subtask Checkpoints

Each benchmark task is decomposed into independent functional subtasks (`checkpoints`). A checkpoint is marked passed only when every scenario assigned to that subtask succeeds without regressions:

1. **`cp1_experiment_gating_and_settings` — Experiment cohort gating, impression cap & Settings toggle**: Assign treatment/control cohorts by language, cap exposures at three, and expose Settings toggle with analytics events.
2. **`cp2_entry_card_and_lexical_search` — Entry card, info dialog, recent search & lexical error gating**: Render entry card suppressing empty-lexical placeholder, support close-to-Settings and info dialog, and log recent searches accurately.
3. **`cp3_semantic_results_and_fallback` — Semantic results fetch, RTL formatting & error recovery**: Load semantic results with attribution, render Arabic RTL formatting, log empty states, and recover gracefully on errors.
4. **`cp4_article_navigation_and_highlight` — Article highlight navigation & searchId tracking**: Open articles with extracted highlights, attach semantic_search_id on treatment clicks until query changes, and clear highlights on scroll.
5. **`cp5_feedback_sheet_lifecycle` — Timed cardview & deferred article feedback lifecycle**: Trigger cardview feedback at 3s when visible, defer and fire article feedback at 5s, and suppress on overlay/side-panel/back navigation.
