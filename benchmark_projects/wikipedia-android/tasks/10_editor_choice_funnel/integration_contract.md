# Integration contract: Editing owner

The benchmark observes the app only through the editing owner that already exists in the base project. Keep
its class name, location, constructor and method signatures. Extend its event handling and snapshot as
described here, by wiring them to the real production classes; do not compute snapshot values in the owner
itself.

| Platform | Owner | Location |
|---|---|---|
| Android | `org.wikipedia.benchmark.EditingOwner(context: Context)` | `app/src/main/kotlin/org/wikipedia/benchmark/EditingOwner.kt` |
| ArkTS | `EditingOwner(context: common.UIAbilityContext)` | `entry/src/main/ets/benchmark/EditingOwner.ets` |

Methods (Android / ArkTS): `mount(given)`; `dispatch(event)` / `async dispatch(event): Promise<void>`;
`snapshot()`; `effects()`; `invokedMethods()`.

`mount(given)` sets up the app over the fixture leaves: `language`, `appInstallId`, `account`
(`loggedIn`, `temporary`, `userId`), `remoteConfig` (the remote configuration document), `prefs` (stored
preferences by key), `server` (`pages` by title with `revision`, `sections`, `isArticle`,
`descriptionEditable`, `wikitext`, `summaryRevisions` (successive summary revisions), `failSectionText`;
`userEditCount`; `deferred` APIs; `failSummaryCalls` (1-based); `editResponses`), and `openPage` (the article
on screen). See the example scenarios in `public_transitions.json`. Effects recorded during `mount` are
discarded.

The fixture leaves under `benchmark/sdk` (ArkTS: `benchmark/sdk`) stand in for the network, preferences,
remote config, analytics clients, browser, snackbars, dialogs and activities. Do not change them or the
`sdk` interfaces. Requests are asynchronous; timing must use the `MainScheduler` leaf. After every event the
owner lets the main thread run until idle.

## Events (`name` field)

| Event | Fields | Meaning |
|---|---|---|
| `openPage` | `title` | Open an article in the current tab |
| `tapEditPencil` | `sectionId` | The page's edit pencil of a section (`0` = lead section) |
| `tapEditArticle` | – | The page's "Edit article" action |
| `chooseEditMenuItem` / `dismissEditMenu` | `item` (`editDescription`/`editLeadSection`) | Answer the lead-section edit menu |
| `selectEditor` | `editor` (`visual`/`source`) | Select an option in the editor choice dialog |
| `toggleDontShowAgain` / `confirmEditorChoice` / `cancelEditorChoice` | – | The dialog's checkbox and buttons |
| `openLink` | `uri` | The system delivers a view link to the activity whose intent filter matches it |
| `openSettings` | – | Open (create and resume) the settings screen |
| `tapPreference` | `key` | Tap a visible preference |
| `typeWikitext` | `text` | Change the text in the source editor |
| `editorNext` | – | The source editor's next action (preview → summary → save) |
| `pressBack` | – | Back on the top activity |
| `dialogPositive` / `dialogNegative` | – | Answer the alert dialog on screen |
| `serverRespond` | `api` | The server answers the oldest deferred request of `api` |
| `clockAdvance` | `ms` | Time passes on the main thread |

## Snapshot

```text
{
  "activity": string | null,                 // top activity: PageActivity, EditSectionActivity, ...
  "page": null | { "title": string | null, "tabCount": number, "isLoading": boolean },
  "popup": null | { "items": [string, ...] },
  "dialog": null
          | { "type": "alert", "title", "message", "positive", "negative" }
          | { "type": "editorChoice", "title": string, "confirmButton": string, "selected": "visual" | "source",
              "dontShowAgain": boolean, "showsDontShowAgain": boolean },
  "editor": null | { "title": string, "sectionId": number, "step": "loading" | "editing" | "preview" | "summary" | "saving" | "error" },
  "prefs": { "editorModeChoice": number | null, "editorModeChoiceShowDialog": boolean | null },   // as stored
  "settings": null | { "editorModeChoice": null | { "visible": boolean, "summary": string | null } }
}
```

## Effects

Written by the existing leaves: `request` (`api` `page`/`summary`/`sectionText`/`edit`, `title`, ...),
`interaction` (`instrument`, `action`, `actionSource`, `elementId`, `actionContext`), `event` (`stream`,
`body`), `externalBrowser` (`uri`), `snackbar` (`message`), `startActivity` (`activity`, `extras`) and
`finishActivity` (`activity`, `resultCode`, `data`).

## Interactive UI Controls

The launcher `Activity` (Android `LauncherActivity`, `contentDescription` + `tag`) and `pages/Index` (ArkTS, `.id(...)`) must render real interactive controls bound directly to `EditingOwner` so the evaluator drives every user action via real on-screen touch, text input, and back key events (`uiInteractionMode: "real_ui"`). External environment/fixture callbacks (`openLink`, `clockAdvance`, `serverRespond`, `openPage`) stay outside `uiActions` and dispatch across the fixture boundary.

| Control ID | Action | Notes |
|---|---|---|
| `page_open_settings_btn` | Open settings (`openSettings`) | Header bar |
| `page_edit_article_btn` | Edit whole article (`tapEditArticle`) | Shown when a page is loaded on `PageActivity` |
| `page_edit_pencil_{sectionId}` | Edit section (`tapEditPencil`) | Each section row of the loaded page |
| `edit_menu_item_{item}` | Choose lead-section menu item (`chooseEditMenuItem`: `editDescription`, `editLeadSection`) | Shown when lead-section `PopupMenu` is open |
| `edit_menu_dismiss_btn` | Dismiss lead-section menu (`dismissEditMenu`) | Shown when lead-section `PopupMenu` is open |
| `editor_choice_option_{editor}` | Select editor (`selectEditor`: `visual`, `source`) | Shown in `editorChoice` dialog (`final`) |
| `editor_choice_dont_show_again` | Toggle "don't show again" (`toggleDontShowAgain`) | Shown in `editorChoice` dialog (`final`); disabled when `showsDontShowAgain` is `false` |
| `editor_choice_confirm_btn` | Confirm editor choice (`confirmEditorChoice`) | Shown in `editorChoice` dialog (`final`) |
| `editor_choice_cancel_btn` | Cancel editor choice (`cancelEditorChoice`) | Shown in `editorChoice` dialog (`final`) |
| `editor_wikitext_input` | Edit wikitext (`typeWikitext`, `inputText`) | `EditText` (`showSoftInputOnFocus = false`) / `TextArea` on `EditSectionActivity` `editing` step |
| `editor_wikitext_clear_btn` | Clear wikitext input | Companion clear button for `typeWikitext` |
| `editor_next_btn` | Advance editor step (`editorNext`) | Shown on `EditSectionActivity` (`editing`, `preview`, `summary`) |
| `dialog_positive_btn` | Confirm alert dialog (`dialogPositive`) | Shown when `alert` dialog has a positive button |
| `dialog_negative_btn` | Dismiss/cancel alert dialog (`dialogNegative`) | Shown when `alert` dialog has a negative button |
| `settings_pref_{key}` | Tap preference (`tapPreference`) | Each preference row when settings are open; disabled when `visible` is `false` |

System Back (`pressBack`, `keyCode: "BACK"`) must invoke `EditingOwner` `pressBack` (`onBackInvokedDispatcher` / `dispatchKeyEvent` on Android and `onBackPress()` on ArkTS) without finishing the launcher `Activity`/`Ability`.

## Build

Run only the build command given in the prompt. The evaluator builds and runs its own instrumentation
separately; do not add tests, probes or evaluator code to the project.
