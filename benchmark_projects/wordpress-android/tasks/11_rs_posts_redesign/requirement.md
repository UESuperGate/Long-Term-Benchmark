# Posts list redesign on wordpress-rs

WordPress Android `27.0` → `27.7`.

The base app already includes an early wordpress-rs posts list (`ui/postsrs`) gated strictly to sites with an application password. This release redesigns the posts list and consolidates shared RS infrastructure into `ui/rs`.

## Routing

- `WpRsRouting.canUseWpRs(site)` routes a site to the wordpress-rs posts list when it has an application password, **or** when it is accessed over the WP.com REST API (WP.com or Jetpack-connected) and the `android_wp_rs_wpcom` feature flag is enabled. XML-RPC-only sites without an application password stay on the legacy list even when the flag is on.

## Tabs, loading, and refresh coordination

- Tabs: Published (`publish`, `private`), Drafts (`draft`, `pending`), Scheduled (`future`, ascending by date), Trashed (`trash`).
- `RsTabLoading` prevents empty tabs from leaving the loading state before the first fetch finishes, and avoids re-showing placeholders on later background refreshes once a tab has completed a fetch.
- Retrying (`refreshTab`) on a tab whose initial setup failed re-initializes the tab instead of ignoring the request.
- Offline refreshes fail immediately without issuing a network request, keep cached posts, and only show a retry snackbar for user-initiated refreshes. Background refreshes (such as initial tab load) never interrupt the user with an error snackbar when cached items are present.
- `RsTabRefreshJobs` serializes refreshes per tab: a refresh requested while one is already running is deferred and replayed once the running refresh completes (promoting to a user refresh if any deferred request was user-initiated).
- `refreshAllTabs` checks network connectivity up front; when offline, it marks every initialized tab failed without issuing per-tab requests and emits at most one retry snackbar if any tab kept cached posts.
- `initTab` is suppressed for non-active tabs while search mode is open or while the search query is shorter than 3 characters.

## Paging and error mapping

- Scrolling past the last page when the server returns `PostInvalidPageNumber` clears `canLoadMore` and `isLoadingMore` without showing an error snackbar.
- `RsErrorUtils` treats `DeviceIsOfflineError`, `NonExistentSiteError`, and `ConnectionError` as network errors (`error_generic_network`), keeps `HttpTimeoutError` while online as a generic request failure (`request_failed_message`), and maps authentication failures to `post_rs_error_auth` without a retry action.

## Content list density and quick actions

- List density toggles between `COMFORTABLE` and `CONDENSED`, persisted via `isContentListCondensed`.
- In `COMFORTABLE` density, row actions promote `EDIT` (for non-trashed posts), `VIEW`, and `STATS` (when available) to quick action buttons and remove `VIEW`/`STATS` from the overflow menu. In `CONDENSED` density, `quickActions` is empty and all actions stay in the overflow menu.
- Toggling from `CONDENSED` back to `COMFORTABLE` re-maps rows and re-requests metrics for the visible rows recorded on that tab.

## Metrics: view counts and comment counts

- Visible published rows in `COMFORTABLE` density (outside search) report `areMetricsPending = true` until comment counts and (when eligible) view counts arrive.
- `RsCommentCountFetcher` batches comment counts for all sites (including self-hosted). When a batch overflows (`total > comments.size`), it falls back to per-post `total` queries.
- `RsViewCounts` fetches WP.com stats only when the site has a positive `siteId`, uses WP.com REST with `hasCapabilityViewStats`, and has a non-empty `accessToken`. Requests are capped at 4 in flight, and queued rows that scrolled off screen are skipped.
- Drafts, condensed rows, and search results never fetch metrics and report `areMetricsPending = false`.

## Author names and featured images

- `RsAuthorNames` resolves author display names on multi-author sites regardless of whether the WP.com author filter is supported (including self-hosted sites, falling back to `listPublishedAuthorIds` when `isSingleUserSite` is null), unless `authorFilter == ME`.
- `RsFeaturedImages` resolves both `thumbnail` and `hero` URLs (`MediaDisplayUrl`) and marks failed media IDs as `isFeaturedImageUnresolvable` until refresh. Rows are hero-shaped (`isHero`) only in `COMFORTABLE` density when date grouping is active (`tab != SCHEDULED` and not searching) and the featured image is present and resolvable.

## Post actions, cancellation, and FluxC sync

- Opening a trashed post during search (even when invoked from a non-`TRASHED` tab) checks the post's own status (`isTrashed`) and prompts `MOVE_TO_DRAFT` confirmation instead of bridging directly to the editor.
- `cancelOpeningPost` cancels an in-flight post bridge request, clears `isOpeningPost`, and suppresses navigation.
- `RsPostChangeListener` observes remote FluxC post changes (ignoring local-only updates and errors) and uploads. Changes arriving while the screen is hidden or offline are deferred and refreshed once when the screen becomes visible online; uploaded posts emit `revealRequests` once visible.

## Subtask Checkpoints

Each benchmark task is decomposed into independent functional subtasks (`checkpoints`). A checkpoint is marked passed only when every scenario assigned to that subtask succeeds without regressions:

1. **`cp1_routing_and_tabs_loading` — RS routing, tabs loading & refresh coordination**: Route eligible WP.com/Jetpack sites to RS Posts, lazily init tabs, queue overlapping refreshes, and handle offline errors.
2. **`cp2_paging_errors_and_sync` — Paging, network errors & FluxC change sync**: Stop at end of pages, map non-existent site errors, defer hidden FluxC updates, and emit reveal for uploaded posts.
3. **`cp3_list_density_and_cards` — Condensed density, author names & featured images**: Read/persist condensed preference, retry metrics on expansion, resolve multi-author names, and render featured image fallbacks.
4. **`cp4_post_metrics_display` — Visible-row comment & view count metrics**: Fetch WP.com views and site comments for visible published rows, handle batch overflow fallback, and skip drafts/search/offscreen rows.
5. **`cp5_quick_and_post_actions` — Quick actions & opening-post cancellation**: Promote quick actions in comfortable mode, confirm restoring trashed posts on open, and cancel in-flight open spinner cleanly.
