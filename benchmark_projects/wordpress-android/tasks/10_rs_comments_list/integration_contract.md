# Integration contract: Comments screen owner

The benchmark observes the app only through the Comments screen owner that already exists in the base
project. Keep its class name, location, constructor and method signatures. Extend its event handling
and snapshot as described here, by wiring them to the real production classes; do not compute snapshot
values in the owner itself.

| Platform | Owner | Location |
|---|---|---|
| Android | `org.wordpress.benchmark.CommentsScreenOwner(context: Context)` | `app/src/main/kotlin/org/wordpress/benchmark/CommentsScreenOwner.kt` |
| ArkTS | `CommentsScreenOwner(context: common.UIAbilityContext)` | `entry/src/main/ets/benchmark/CommentsScreenOwner.ets` |

Methods (Android / ArkTS): `mount(given)` builds the site, the experimental features (`experimentalFeatures`,
a list of preference keys), the network state (`network`) and the fixture server (`server`: `pageSize`,
`deferResponses`, `failingCommentIds`, `comments` with `id`, `author`, `content`, `status`, `postId`) — see
the example scenarios in `public_transitions.json`; `dispatch(event)` / `async dispatch(event): Promise<void>`;
`snapshot()`; `effects()`; `invokedMethods()`.

The fixture-backed leaves under `benchmark/sdk` stand in for the REST API (reached through FluxC and
wordpress-rs), the network and the main-thread clock. Do not change them. Production code must reach
them through the `org.wordpress.android.sdk` (ArkTS: `sdk/Sdk`) interfaces; in particular network
requests are asynchronous and timing must use `MainScheduler`.

## Events (`name` field)

| Event | Fields | Meaning |
|---|---|---|
| `openComments` | – | The user opens the site's Comments screen |
| `selectTab` | `tab` (`ALL`/`PENDING`/`APPROVED`/`SPAM`/`TRASHED`) | The pager settles on a tab |
| `scrollToEnd` | `tab` | The list reached its end |
| `pullToRefresh` | `tab` | Pull to refresh |
| `openSearch` / `closeSearch` | `closeSearch`: `tab` | Open or close search |
| `typeSearch` | `query` | The search field text changed |
| `tapComment` / `longPressComment` | `commentId` | Tap or long press on a comment row |
| `clearSelection` | – | Leave selection mode |
| `batchAction` | `action` (`APPROVE`/`UNAPPROVE`/`SPAM`/`NOT_SPAM`/`TRASH`/`UNTRASH`/`DELETE`), `tab` | A selection action |
| `confirmPendingAction` / `dismissPendingAction` | `confirmPendingAction`: `tab` | Answer the confirmation dialog |
| `snackbarAction` | – | Tap the action of the last snackbar |
| `serverRespond` | `index` (0 = oldest) | The server answers a pending request (when `deferResponses`) |
| `serverRespondAll` | – | The server answers every pending request |
| `serverFailNextList` | optional `message` | The next comment list request fails |
| `serverInsertComment` | `comment` | A new comment appears server-side |
| `networkChanged` | `available` | Network connectivity changed |
| `clockAdvance` | `ms` | Time passes on the main thread |

## Snapshot

```text
{
  "screen": "legacy" | "rs" | null,
  "legacy": { ... },                        // legacy list state, as in the base project
  "rs": {
    "currentTab": "ALL" | "PENDING" | "APPROVED" | "SPAM" | "TRASHED",
    "tabs": { "<TAB>": { "commentIds": [number, ...], "isLoading": boolean, "isRefreshing": boolean,
                         "isLoadingMore": boolean, "canLoadMore": boolean, "error": string | null }, ... },  // loaded tabs only
    "isSearchActive": boolean,
    "searchQuery": string,                  // as typed
    "selectedIds": [number, ...],           // ascending
    "selectionActions": [ { "action": string, "enabled": boolean }, ... ],  // for the current tab; empty without selection
    "pendingConfirmation": null | { "action": string, "commentIds": [number, ...] },
    "browsingSession": null | { "commentIds": [number, ...], "hasNextPage": boolean }
  }
}
```

## Effects

Written by the existing leaves: `listComments` (`status`, `search`, `page`), `updateComment` (`commentId`,
`status` as sent: `approved`/`hold`/`spam`/`trash`), `deleteComment` (`commentId`), the FluxC requests of the
legacy list, and by the owner: `snackbar` (`message` key — `no_network_message`, `error_generic`,
`comments_rs_moderation_failed_single`, `comments_rs_moderation_failed_multiple` or the server message —
`args`, `actionLabel` `retry` or null) and `openCommentDetail` (`commentId`).

## Build

Run only the build command given in the prompt. The evaluator builds and runs its own instrumentation
separately; do not add tests, probes or evaluator code to the project.
