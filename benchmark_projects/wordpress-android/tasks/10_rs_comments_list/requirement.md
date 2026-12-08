# Comments list on wordpress-rs (experimental)

WordPress Android `26.9` → `27.0`.

The site's Comments screen uses the legacy FluxC-backed list. This release adds a new comments list
backed by wordpress-rs, shown instead of the legacy one when the **`rs_unified_comments`**
experimental feature is on. The legacy list stays unchanged for everyone else.

## Tabs and loading

- Tabs: All (approved + pending), Pending, Approved, Spam, Trash. Each tab queries `/wp/v2/comments`
  through wordpress-rs with its own `status` (`all`, `hold`, `approve`, `spam`, `trash`), newest first,
  30 per page.
- Opening the screen shows the All tab. A tab is loaded the first time it is shown and keeps its
  rows afterwards.
- Scrolling to the end loads the next page with the cursor returned by the previous page; there is
  no next page after the last one. Only one first-page or next-page request runs per tab at a time.
- Comments can move between pages server-side between requests: appended pages never list a comment
  twice. When an appended page adds no new rows the list cannot trigger another load by scrolling, so
  the next page is loaded right away (at most 3 pages in a row).
- Pull to refresh reloads the first page and ends selection mode. A refresh requested while the tab's
  first page is still loading does nothing. A next page that was requested before a refresh replaced
  the list is dropped when it arrives.
- Errors: if a tab with comments fails to (re)load, the comments stay on screen and a snackbar shows
  the server message (or a generic/offline message) with a **retry** action; a failed next page also
  offers a retry. An empty tab that fails to load shows an error state instead. Silent refreshes
  (after moderation) never show error snackbars.

## Search

- Search filters comments by text. While search is open, the list is emptied and shows nothing
  until the query has at least **3** characters (whitespace is ignored); the search runs **250 ms**
  after the last change, on the tab being viewed.
- Any change of the trimmed query clears the results immediately; changes of whitespace only do
  nothing.
- Closing search clears the query and reloads the tab being viewed immediately, unfiltered.

## Selection and batch moderation

- Long-pressing a comment starts selection mode; while selecting, tapping toggles comments. Changing
  tab, opening or closing search, and a user refresh end selection mode.
- Actions offered for the selection depend on the tab: All — approve, unapprove, spam, trash;
  Pending — approve, spam, trash; Approved — unapprove, spam, trash; Spam — not spam, trash;
  Trash — restore (untrash), delete permanently. Approve is only enabled when a pending comment is
  selected, unapprove only when an approved one is.
- Trash and delete permanently ask for confirmation first; dismissing it changes nothing.
- Without network nothing is sent: a "no network" snackbar is shown and the selection is kept.
- Moderation sends one request per selected comment (delete for delete permanently, otherwise a status
  update) and ends selection mode. When all have answered, any failures are reported in one snackbar
  ("failed" when only one comment was moderated, "N of M failed" otherwise) and the failed comments are selected
  again so the action can be retried — unless the list was cleared in the meantime. Then every loaded
  tab is refreshed silently.

## Opening a comment

- Outside selection mode, tapping a comment opens its detail. The detail can swipe through the tab's
  loaded comments and keep paging from the tab's cursor, so the list hands over the loaded comment
  ids and its next-page cursor before navigating.

## Out of scope

The comment detail and editor screens, post titles of comments, analytics, and the legacy list.

## Subtask Checkpoints

Each benchmark task is decomposed into independent functional subtasks (`checkpoints`). A checkpoint is marked passed only when every scenario assigned to that subtask succeeds without regressions:

1. **`cp1_initial_load_errors_and_detail` — Initial tab load, error retry & comment detail**: Load first page of comments, surface first-load/refresh errors with retry, and seed detail navigation.
2. **`cp2_pagination_and_concurrency` — Pagination, shifted-page dedupe & concurrency**: Append pages, deduplicate shifted server inserts, auto-advance empty deltas, and drop stale in-flight pages on refresh.
3. **`cp3_comment_search` — Debounced comment search & search paging**: Enforce 3-char minimum and debounce, preserve whitespace edits, query across tab switches, paginate search, and restore tab on close.
4. **`cp4_multi_selection_state` — Multi-selection mode & tab isolation**: Compute tab/status-specific bulk actions, toggle on tap during selection, clear selection on tab switch, and exit cleanly.
5. **`cp5_batch_moderation_and_recovery` — Batch moderation, confirmation & partial-failure recovery**: Confirm trash/delete actions, synchronize loaded tabs, block offline moderation, and reselect failed items on partial failures.
