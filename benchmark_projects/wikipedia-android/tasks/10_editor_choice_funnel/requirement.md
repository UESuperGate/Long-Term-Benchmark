# Choose how to edit: VisualEditor or source editing

Wikipedia Android `r/50600-r-2026-07-28` → `r/50610-r-2026-10-06`.

Today every edit pencil opens the in-app source (wikitext) editor. This release lets readers edit with
**VisualEditor in their browser** instead, brings them back to the app when they finish, and reworks the
editing analytics funnel. The new choice is controlled remotely by `androidv1.visualEditorEnabled` in the
remote configuration; when the flag is missing or `false`, editing works exactly as before.

## Choosing the editor

- Two new preferences: `editorModeChoice` (`0` = visual editing, `1` = source editing; default `0`) and
  `editorModeChoiceShowDialog` (default `true`).
- Whenever a section (or the whole article) is about to be edited and the remote flag is on:
  - if `editorModeChoiceShowDialog` is on, a "Choose how to edit" dialog appears first (title
    `editor_select_dialog_title`, confirm button `editor_select_dialog_continue`). It offers the two editors,
    pre-selected on the saved choice, and an unchecked "Don't show me this again" checkbox. Showing it sends a
    Test Kitchen interaction on the `apps-editing` instrument: action `impression`, source `edit_choice_select`.
    - **Continue** sends `click` / `edit_choice_select` / element `edit_choice_submit` with action context
      `{"edit_choice": "visual" | "source", "is_default": <checkbox>}`, saves the selected editor, sets
      `editorModeChoiceShowDialog` to the opposite of the checkbox, then opens the selected editor.
    - **Cancel** sends `click` / `edit_choice_select` / element `edit_choice_cancel` and changes nothing.
  - otherwise the saved editor opens directly.
- Visual editing opens the article in the external browser at
  `https://<lang>.wikipedia.org/w/index.php?title=<URL-encoded title>&veaction=edit&section=<section id>&returntoapp=1&appinstallid=<app install id>`
  (section id `-1` when the whole article is edited), built via `PageTitle.getWebApiUrl(...)` which replaces spaces with `_` (`prefixedText`) and percent-encodes reserved characters including parentheses via `UriUtil.encodeURL` (e.g. `Ada_(writer)` → `Ada_%28writer%29`). Source editing opens the existing editor.
- With the remote flag off, the dialog never appears and the source editor always opens, whatever is saved.

## Settings

- Settings gain an editing-method preference (key `editorModeChoice`), visible only while the remote flag
  is on (it is re-evaluated when the settings screen resumes). Its summary names the current choice
  (`editor_select_dialog_ve_title` or `editor_select_dialog_source_title`).
- Tapping it sends `click` / `settings` / element `editing_method` and opens the same dialog in settings
  mode: title `editor_select_title_settings_screen`, button `editor_select_save_btn_settings_screen`, no
  "don't show again" checkbox. Saving sends `click` / `settings` / element `visual_editing` or
  `source_editing`, stores the choice and updates the summary; it does not touch
  `editorModeChoiceShowDialog`. Cancelling sends `click` / `settings` / element `cancel_editing_button`.

## Coming back from the browser

- `wikipedia://` links are now delivered to the page screen (the main screen no longer receives them).
  The page screen treats them as `https` links after the steps below.
- Any link carrying `veaction=edit` is sent straight back to the browser in VisualEditor (same URL format as
  above, with the link's title and `section`, default `0`); nothing else happens, not even the usual
  `apps-open` / `app_open` / `external_link` interaction.
- Every other link first sends that `app_open` interaction, as before. Then a `wikipedia://` link with
  `saved=true` confirms a published edit, without holding up the rest of the link handling:
  - with a numeric `revision` and an article on screen, the app starts waiting for that revision in the
    background: every **2 s** it re-fetches the summary of the article that was on screen when the link
    arrived, until the summary reports a revision ≥ the one in the link or **10** summaries have been
    fetched. It then refreshes the page on screen and shows the `edit_saved_successfully` snackbar. If a
    summary request fails, the wait ends silently (no refresh, no snackbar).
  - otherwise the snackbar is posted to the main thread: it appears once the link has been handled (and not
    at all if the page screen has been destroyed by then).
- The link then opens its article in a new tab right away, as before; it does not wait for the revision.

## Editing analytics (EditAttemptStep)

- The event body now carries the wiki database name at the top level, next to the interaction event:
  `{"wiki": "<dbname>", "event": {...}}` (it used to be inside `event`).
- `event.user_editcount` is now the user's edit count (it used to be always `0`):
  - in the source editor, the edit count from the user info returned with the section text (`0` when
    there is none); `saveSuccess` reports that count **+ 1**;
  - for the page's edit menu, the edit count from the user info returned with the page metadata (`0`
    when there is none).
- `init` is logged when the section text has loaded or failed to load (no longer when the editor opens).
- A new `abort` action is logged when:
  - loading the section text fails (right after `init`);
  - the user confirms leaving the editor with unsaved changes;
  - the lead-section edit menu of the page (edit description / edit article) is closed without choosing
    an item.
- `saveIntent`, `saveAttempt`, `saveFailure` also carry the edit count.
- Every step above, including the edit-menu `abort`, uses the `wikitext` editor interface.

## Out of scope

The VisualEditor web page itself, the Compose layout of the dialog, developer settings, the temporary
account and edit-notice dialogs, and the other analytics instruments.

## Subtask Checkpoints

Each benchmark task is decomposed into independent functional subtasks (`checkpoints`). A checkpoint is marked passed only when every scenario assigned to that subtask succeeds without regressions:

1. **`cp1_editor_choice_dialog_and_routing` — Editor choice dialog, defaults & URL routing**: Gate on remote flag, display editor picker with remember-choice, launch VisualEditor URL or source editor, and handle whole-article/cancel flows.
2. **`cp2_article_edit_menu_entrypoints` — Article edit menu & funnel abort tracking**: Route lead-section edit menu selections through editor choice and log anonymous vs authenticated abort edit counts.
3. **`cp3_preferred_editor_settings` — Preferred editor settings management**: Show/hide preferred-editor preference by remote flag, persist choice without don't-show-again, preserve cancel, and apply to edits.
4. **`cp4_external_edit_links_and_browser_roundtrip` — External VisualEditor links & browser return polling**: Handle veaction links (with/without section), confirm immediate saves, poll up to 10 revisions on return, and stay silent on poll failure.
5. **`cp5_edit_attempt_analytics_funnel` — Source editor save/abort lifecycle & EditAttemptStep funnel**: Track init waiting/failure, back-exit prompt, save/revision-wait completion, whole-article edits, and network save errors in funnel.
