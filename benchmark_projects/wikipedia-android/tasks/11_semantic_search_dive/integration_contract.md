# Integration contract: Search owner

The benchmark observes the app only through the search owner that already exists in the base project. Keep its
class name, location, constructor and method signatures. Extend its event handling and snapshot as described
here, by wiring them to the real production classes; do not compute snapshot values in the owner itself.

| Platform | Owner | Location |
|---|---|---|
| Android | `org.wikipedia.benchmark.SearchOwner(context: Context)` | `app/src/main/kotlin/org/wikipedia/benchmark/SearchOwner.kt` |
| ArkTS | `SearchOwner(context: common.UIAbilityContext)` | `entry/src/main/ets/benchmark/SearchOwner.ets` |

Methods (Android / ArkTS): `mount(given)`; `dispatch(event)` / `async dispatch(event): Promise<void>`;
`snapshot()`; `effects()`; `invokedMethods()`.

`mount(given)` sets up `WikipediaApp` over the fixture leaves: `language`, `languages`, `appInstallId`,
`remoteConfig` (`androidv1`), `prefs`, `server` (`pages`, `lexicalPages`, `prefixPages`, `fullTextPages`,
`semanticResults`, `attributions`, `prefixSearchId`, `fullTextSearchId`, `semanticSearchId`, `deferred`,
`failPrefixSearch`, `failFullTextSearch`, `failSemanticSearch`, `failSemanticCalls`, `failAttributionTitles`),
and optional `openSearch` / `invokeSource` / `query`. Effects recorded during `mount` are discarded.

The fixture leaves under `benchmark/sdk` (ArkTS: `benchmark/sdk`) stand in for the network, preferences,
remote config, Test Kitchen analytics, browser, snackbars, dialogs and activities. Do not change them or the
`sdk` interfaces. Timing must use `MainScheduler`. After every event the owner lets the main thread run until idle.

## Events (`name` field)

| Event | Fields | Meaning |
|---|---|---|
| `searchSequence` | `steps` | Execute a sequence of events in order |
| `openSearch` | `invokeSource?`, `query?` | Launch `SearchActivity` |
| `openSettings` | – | Create and resume `SettingsFragment` |
| `togglePreference` | `key`, `value` | Toggle a visible switch preference |
| `typeQuery` | `query` | Update the search query text |
| `tapRecentSearch` | `query` | Tap a recent search item |
| `selectSearchLanguage` | `language` | Switch search language tab |
| `tapLexicalResult` | `index` | Tap a lexical search result |
| `tapSemanticSearchEntryCard` | – | Tap the semantic search entry card |
| `tapSemanticSearchInfo` | – | Tap the entry card info icon |
| `tapSemanticSearchClose` | – | Tap the entry card close icon |
| `tapSnackbarAction` | – | Tap the action button on the active snackbar |
| `tapInfoLearnMore` / `closeInfoDialog` | – | Actions in `SemanticSearchInfoDialog` |
| `retrySemanticSearch` / `closeSemanticResults` | – | Retry or close `SemanticSearchResultsDialog` |
| `tapSemanticResult` | `index` | Tap a result card in `SemanticSearchResultsDialog` |
| `rateSemanticFeedback` / `submitSemanticFeedback` | `isPositive` / `text` | Rate and submit inline cardview feedback |
| `rateFeedbackDialog` / `submitFeedbackDialog` / `closeFeedbackDialog` | `isPositive` / `text` | Rate, submit, or close `SemanticSearchFeedbackDialog` |
| `openPage` | `title`, `fragment?` | Load a page or section in the active `PageActivity` |
| `openSidePanel` / `closeSidePanel` | – | Toggle `PageFragment.sidePanelHandler.isVisible` |
| `openTextSelection` / `closeTextSelection` | – | Toggle `PageActivity.isCabOpen` |
| `backgroundApp` / `resumeApp` | – | Pause / resume the top activity |
| `pressBack` | – | Back on the top activity |
| `serverRespond` | `api` | Deliver the oldest deferred response for `api` |
| `clockAdvance` | `ms` | Advance the main-thread virtual clock |

## Snapshot

```text
{
  "activity": string | null,
  "search": null | {
    "query": string | null,
    "languageCode": string,
    "semanticEnabled": boolean,
    "isFirstUse": boolean,
    "entryCard": null | { "searchTerm": string | null, "isFirstUse": boolean, "betaLabel": string },  // "semantic_search_beta_label"
    "lexicalResults": [ { "title": string, "type": string } ],
    "noResultsVisible": boolean,
    "lexicalError": boolean,
    "searchIdSemantic": string
  },
  "dialog": null
    | { "type": "semanticResults", "languageCode": string, "layoutDirection": "ltr" | "rtl",
        "quotationMark": string, "showLastUpdatedTime": boolean,
        "status": "loading" | "empty" | "success" | "error", "searchIdSemantic": string,
        "results": [ { "title", "sectionTitle", "snippet", "editCounts", "referenceCounts", "lastUpdated" } ],
        "feedback": { "isVisible": boolean, "isPositive": boolean | null } }
    | { "type": "semanticInfo", "languageCode": string, "layoutDirection": "ltr" | "rtl",
        "sampleTitle": string, "quotationMark": string, "showLastUpdatedTime": boolean }
    | { "type": "semanticFeedback", "languageCode": string, "searchIdSemantic": string, "selectedRating": boolean | null },
  "page": null | { "title": string | null, "fragment": string | null, "isLoading": boolean,
                   "lastJsCommand": string | null, "executedJsCommands": [string] },
  "settings": null | { "semanticSearch": null | { "visible": boolean, "enabled": boolean } },
  "prefs": {
    "semanticSearchEnabled": boolean | null,
    "semanticSearchFirstUse": boolean | null,
    "ab_test_semantic-search-phase-2": number | null,
    "ab_test_exposure_sent_semantic-search-phase-2": number | null
  }
}
```

## Effects

Written by the fixture leaves: `request` (`api`, `language`, `query`/`title`, `semanticSearchType`),
`interaction` (`instrument`, `action`, `actionSource`, `actionSubtype`, `elementId`, `wiki`, `experiment`, `funnel`, `pageData`, `actionContext`),
`experimentExposure` (`experiment`, `group`, `subjectId`), `externalBrowser` (`uri`), `snackbar` (`message`, `actionLabel`),
`startActivity` (`activity`, `extras`), and `finishActivity` (`activity`, `resultCode`, `data`).

## Interactive UI Controls

The launcher `Activity` (Android, `contentDescription` + `tag`) and `pages/Index` (ArkTS, `.id(...)`) must render real interactive controls bound directly to `SearchOwner` so the evaluator drives every user UI action via real on-screen touch, text input, and back key events (`uiInteractionMode: "real_ui"`). External environment/fixture callbacks (`clockAdvance`, `backgroundApp`, `openPage`) stay outside `uiActions` and dispatch across the fixture boundary.

| Control ID | Action | Notes |
|---|---|---|
| `open_search_{invokeSource}` | Open `SearchActivity` (`openSearch`) | Top action bar for `feed_bar`, `search`, `places` |
| `open_settings_btn` | Open `SettingsFragment` (`openSettings`) | Top action bar |
| `pref_toggle_{key}` | Toggle preference (`togglePreference`) | Shown in `final` Settings when `semanticSearch.visible == true` (`semanticSearchEnabled`) |
| `search_lang_tab_{language}` | Switch search language (`selectSearchLanguage`) | Search language tabs for `languageCodes` |
| `search_query_input` / `search_query_clear_btn` | Type/clear query (`typeQuery`) | `EditText` / `TextInput` + clear button in Search |
| `recent_search_{query}` / `recent_search_input` + `recent_search_submit_btn` | Tap recent search (`tapRecentSearch`) | `clickOrInputThenClick` with compact single-line ellipsized label |
| `semantic_entry_card_btn` | Open semantic results (`tapSemanticSearchEntryCard`) | `final` Search entry card |
| `semantic_entry_info_btn` | Open semantic info dialog (`tapSemanticSearchInfo`) | `final` Search entry card |
| `semantic_entry_close_btn` | Close semantic entry card (`tapSemanticSearchClose`) | `final` Search entry card |
| `snackbar_action_btn` | Tap snackbar action (`tapSnackbarAction`) | Active snackbar banner when `actionLabel` is present |
| `lexical_result_{index}` | Open lexical result (`tapLexicalResult`) | Each visible lexical search result |
| `semantic_results_retry_btn` | Retry semantic search (`retrySemanticSearch`) | `semanticResults` dialog when `status == "error"` |
| `semantic_results_close_btn` | Close semantic results (`closeSemanticResults`) | `semanticResults` dialog |
| `semantic_result_{index}` | Open semantic result (`tapSemanticResult`) | Each result card in `semanticResults` dialog |
| `semantic_feedback_rate_{isPositive}` | Rate inline feedback (`rateSemanticFeedback`) | `semanticResults` dialog when `feedback.isVisible == true` |
| `semantic_feedback_input` + `semantic_feedback_submit_btn` | Submit inline feedback (`submitSemanticFeedback`) | `sequence` `[inputText, click]` in `semanticResults` dialog |
| `info_learn_more_btn` | Open learn-more URL (`tapInfoLearnMore`) | `semanticInfo` dialog |
| `info_close_btn` | Close info dialog (`closeInfoDialog`) | `semanticInfo` dialog |
| `feedback_dialog_rate_{isPositive}` | Rate article feedback (`rateFeedbackDialog`) | `semanticFeedback` dialog |
| `feedback_dialog_input` + `feedback_dialog_submit_btn` | Submit article feedback (`submitFeedbackDialog`) | `sequence` `[inputText, click]` in `semanticFeedback` dialog |
| `page_open_side_panel_btn` | Open side panel (`openSidePanel`) | `PageActivity` card |
| `page_open_text_selection_btn` | Open text selection (`openTextSelection`) | `PageActivity` card |
| system `BACK` | Navigate back (`pressBack`) | `onBackInvokedDispatcher` / `dispatchKeyEvent` / `onBackPressed` (Android) and `onBackPress()` (ArkTS) |

## Build

Run only the build command given in the prompt. The evaluator builds and runs its own instrumentation
separately; do not add tests, probes or evaluator code to the project.
