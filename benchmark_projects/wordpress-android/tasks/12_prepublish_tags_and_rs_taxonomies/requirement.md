# Pre-publish Compose pill tags & wordpress-rs taxonomies

WordPress Android `27.1` → `27.6`.

The base app already includes an early `TaxonomyRsApiRestClient` for wordpress-rs sites, a paginated `TermSelectionViewModel` picker in the post editor, and a plain comma-separated `EditText` pre-publish tags screen (`PrepublishingTagsViewModel`). This task brings role-aware taxonomy listing, decoupled local/remote term row IDs, full automatic term pagination in the editor picker, a Compose pill/chip pre-publish tags flow, and remote-ID-safe term deletion with failure surfacing.

## Role-aware taxonomy fetch & decoupled local row IDs

- `TaxonomyRsApiRestClient` lists terms using the `view` context (`listWithViewContext`) instead of `edit` context so Author and Contributor roles without `manage_categories` / `manage_post_tags` can browse categories and tags without hitting `403 rest_forbidden_context`.
- HTTP `401` and `403` taxonomy responses (across fetch, create, update, and delete) map to `TaxonomyErrorType.UNAUTHORIZED`, while other failures map to `GENERIC_ERROR`.
- `TaxonomyRsApiRestClient` (`toTermModel`, `createTerm`, `updateTerm`) and `TermsViewModel` pass `0` (`NEW_LOCAL_TERM_ID`) as the local `TermModel.id` instead of casting `remoteTermId` to `Int`. `TaxonomySqlUtils.insertOrUpdateTerm` can therefore match rows by `(remoteTermId, localSiteId, taxonomy)` and assign distinct auto-increment local row IDs without overwriting cached terms from other sites or taxonomies.

## Paginated post editor term picker

- `TermSelectionViewModel` automatically fetches all pages of terms (`fetchAllPages` until `nextPageParams == null`), removing manual `loadMore` paging state (`isLoadingMore`, `canLoadMore`).
- Starting a new load (`init`, `retry`, debounced search, or post-create reload) cancels any in-flight `loadJob` so stale pages never mix into newer results.
- Search queries shorter than 3 non-whitespace characters do not trigger a search fetch; queries of 3+ characters (or clearing search back to empty) debounce by `500ms` and fetch matching terms across all pages with flat indentation (`level = 0`), whereas unfiltered categories sort hierarchically by `parent` with indentation `level`.
- First-page load failure sets the full-screen `error` state (`request_failed_message`, or `error_generic_network` when offline); mid-pagination failure on a later page keeps the already-fetched pages, clears `error`, and emits `ShowSnackbar` so the user knows the list is partial.
- Creating a new term via `onAddTermConfirmed` adds the created `newId` to `selectedIds`, reloads all pages, and preserves existing `selectedIds` across searches, refreshes, and term creation.

## Pre-publish Compose pill tags

- `PrepublishingTagsViewModel` manages `PrepublishingTagsUiState(selectedTags, suggestions)` for a removable chip/pill UI backed by the existing comma-joined post tags contract.
- Initial draft tags are trimmed, parsed by `,`, and deduplicated case-insensitively while preserving the first occurrence's casing. If initial deduplication drops hidden case-variant duplicates, the normalized tag list is reconciled immediately onto the post.
- Typing input splits on `,` and `\n`, trimming each segment and adding non-empty, case-insensitively unique tags; tapping a suggestion or pressing Done/Enter adds the tag; removing a chip (`onTagRemoved`) or pressing backspace on an empty field (`onLastTagRemoved`) removes pills cleanly.
- Site tag suggestions are deduplicated case-insensitively, exclude tags already in `selectedTags` (case-insensitive), and filter by substring match against the active input filter.
- Tag persistence is throttled by `500ms` so rapid bursts collapse into a single `updatePostTags` write. Dismissing via toolbar back, device back (`PrepublishingViewModel.onDeviceBackPressed` routing `PrepublishingScreen.TAGS`), or sheet drag-dismiss (`onCleared`) commits any uncommitted pending input (`commitPendingTag`) and flushes pending writes synchronously.
- `wereTagsChanged()` compares `selectedTags` and `initialTags` as sets so removing and re-adding the same tag reports unchanged.

## Remote-ID term deletion & error surfacing

- `TaxonomyRsApiRestClient.deleteTerm` sends `term.remoteTermId` (never local `term.id`) to the REST API and echoes `term.remoteTermId` on confirmation.
- `TaxonomyStore.handleDeleteTermCompleted` emits `TaxonomyAction.REMOVE_TERM` for both successful and failed deletions (instead of `DELETE_TERM` on error) and leaves the local store intact when deletion fails.
- `CategoriesListViewModel` only triggers a category refresh when `event.causeOfChange == TaxonomyAction.REMOVE_TERM && !event.isError`, keeping cached categories visible if a deletion fails (even when the network drops mid-delete).
- `CategoryDetailViewModel` resolves its deletion progress spinner to `Failure` (`deleting_cat_failed`) when `REMOVE_TERM` arrives with `isError == true`.
- `SiteSettingsTagListActivity` handles `REMOVE_TERM` in its own branch, hiding progress and showing `deleting_tag_failed` without removing or reloading tags on error, and allowing retry once the server recovers.

## End-to-end draft-to-publish sync

- Opening the pre-publish sheet fetches site tags via `view` context, lets users edit tags as pills, preserves committed tags back onto `PrepublishingHome` and the draft post, integrates RS editor category/tag selection and multi-site store isolation, and publishes the synchronized post with updated categories and tags.

## Subtask Checkpoints

Each benchmark task is decomposed into independent functional subtasks (`checkpoints`). A checkpoint is marked passed only when every scenario assigned to that subtask succeeds without regressions:

1. **`cp1_role_aware_taxonomy_fetch_and_row_ids` — Role-aware taxonomy fetch & decoupled local row IDs**: Fetch terms with `view` context for Author/Contributor roles, map 401/403 to `UNAUTHORIZED`, and assign distinct local row IDs decoupled from remote term IDs across multi-site/multi-taxonomy stores.
2. **`cp2_paginated_editor_term_picker` — Paginated post editor term picker**: Automatically fetch all pages of terms, handle first-page vs mid-pagination failures, cancel stale in-flight loads on search/retry, create terms, and preserve selections across refreshes.
3. **`cp3_prepublish_compose_pill_tags` — Pre-publish Compose pill tag editor**: Load and deduplicate draft tags as pills, split comma/newline input, prevent case-insensitive duplicates, filter suggestions, throttle bursts, and commit/flush pending input on back/dismiss.
4. **`cp4_remote_id_term_deletion_and_errors` — Remote-ID term deletion & failure surfacing**: Delete terms strictly by `remoteTermId`, emit `REMOVE_TERM` on failures without clearing local cache or refetching categories, show tag/category delete errors, and support retry recovery.
5. **`cp5_end_to_end_draft_to_publish_sync` — End-to-end draft-to-publish taxonomy sync**: Connect pre-publish sheet, Compose pill tags, RS editor term picker, multi-site taxonomy stores, and remote publish synchronization.
