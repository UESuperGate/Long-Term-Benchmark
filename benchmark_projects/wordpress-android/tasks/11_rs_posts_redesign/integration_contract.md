# Integration contract: Posts screen owner

The benchmark observes the app only through the Posts screen owner that already exists in the base
project. Keep its class name, location, constructor and method signatures. Extend its event handling
and snapshot as described here, by wiring them to the real production classes; do not compute snapshot
values in the owner itself.

| Platform | Owner | Location |
|---|---|---|
| Android | `org.wordpress.benchmark.PostsScreenOwner(context: Context)` | `app/src/main/kotlin/org/wordpress/benchmark/PostsScreenOwner.kt` |
| ArkTS | `PostsScreenOwner(context: common.UIAbilityContext)` | `entry/src/main/ets/benchmark/PostsScreenOwner.ets` |

Methods (Android / ArkTS): `mount(given)` builds the site, account, preferences, feature flags,
network state, clock, and fixture server; `dispatch(event)` / `async dispatch(event): Promise<void>`;
`snapshot()`; `effects()`; `invokedMethods()`.

The fixture-backed leaves under `benchmark/sdk` stand in for the REST API (FluxC and wordpress-rs),
WP.com stats, preferences, feature flags, network state, and the main-thread clock. Do not change them.
Production code must reach them through `org.wordpress.android.sdk` (ArkTS: `sdk/Sdk`) interfaces.

## Events (`name` field)

| Event | Fields | Meaning |
|---|---|---|
| `openPosts` | – | User opens the site's Posts screen |
| `selectTab` | `tab` (`PUBLISHED`/`DRAFTS`/`SCHEDULED`/`TRASHED`) | Pager settles on a tab |
| `scrollToEnd` | `tab` | Tab list reached its end |
| `pullToRefresh` | `tab` | Pull to refresh |
| `settingsSaved` | – | Returning from post settings (`refreshAllTabs`) |
| `openSearch` / `closeSearch` | `closeSearch`: `tab` | Open or close search |
| `typeSearch` | `query`, `tab` | Search query changed |
| `selectAuthorFilter` | `selection` (`EVERYONE`/`ME`), `tab` | Author filter changed |
| `toggleDensity` | `tab` | Toggle comfortable / condensed density |
| `rowsVisible` | `tab`, `postIds` | Visible post IDs reported by list viewport |
| `openPost` | `postId`, `tab` | Tap a post row |
| `cancelOpeningPost` | – | Back press cancels opening/bridging a post |
| `postMenuAction` | `postId`, `action` | Trigger post action (`VIEW`, `STATS`, `TRASH`, `DELETE_PERMANENTLY`, etc.) |
| `confirmPendingAction` / `dismissPendingAction` | – | Confirm or dismiss pending dialog |
| `createNewPost` | – | Tap create post button |
| `screenVisible` / `screenHidden` | – | Screen visibility lifecycle |
| `fluxcPostChanged` | `localPostId`, `localSiteId`, `isPage`, `cause`, `isLocalUpdate` | FluxC `OnPostChanged` |
| `fluxcPostUploaded` | `remotePostId`, `localSiteId`, `isPage`, `status` | FluxC `OnPostUploaded` |
| `snackbarAction` | – | Tap the action of the last snackbar |
| `serverRespond` / `serverRespondAll` | `index` (default 0) | Server answers pending async request(s) |
| `serverFailNextList` | optional `message`, `reason`, `errorCode` | Next list request fails |
| `serverInsertPost` | `post` | Insert a post on the server |
| `networkChanged` | `available` | Network connectivity changed |
| `clockAdvance` | `ms` | Advance main-thread clock |
| `postsSequence` | `steps` | Multi-step event sequence |

## Snapshot

```text
{
  "screen": "legacy" | "rs" | null,
  "preferences": { "postListAuthorSelection": "EVERYONE" | "ME", "isContentListCondensed": boolean },
  "legacy": { "postIds": [number, ...], "isLoading": boolean, "hasMore": boolean, "error": string | null },
  "rs": {
    "density": "COMFORTABLE" | "CONDENSED" | null,
    "authorFilter": "EVERYONE" | "ME",
    "isAuthorFilterSupported": boolean,
    "isSearchActive": boolean,
    "searchQuery": string,
    "isOpeningPost": boolean,
    "pendingConfirmation": null | { "type": "TRASH" | "DELETE" | "MOVE_TO_DRAFT", "postId": number },
    "revealRequests": [ { "tab": string, "remoteId": number }, ... ],
    "tabs": {
      "<TAB>": {
        "isLoading": boolean, "isRefreshing": boolean, "isLoadingMore": boolean,
        "canLoadMore": boolean, "error": string | null, "isAuthError": boolean,
        "items": [
          {
            "remoteId": number, "title": string, "excerpt": string, "date": string,
            "authorId": number, "authorDisplayName": string | null,
            "featuredImageId": number, "thumbnailUrl": string | null, "heroUrl": string | null,
            "isFeaturedImageUnresolvable": boolean, "isHero": boolean,
            "viewCount": number | null, "commentCount": number | null, "areMetricsPending": boolean,
            "badges": [string, ...], "statusLabel": string | null,
            "quickActions": [string, ...], "menuActions": [string, ...]
          }
        ]
      }
    }
  }
}
```

## Interactive UI Controls

The launcher `Activity` (Android) and `pages/Index` (ArkTS) must render real interactive controls bound directly to `PostsScreenOwner` (`contentDescription` + `tag` on Android / `.id(...)` on ArkTS) so the evaluator drives every user action via real on-screen touch/input events:

| Control ID | Action | Notes |
|---|---|---|
| `wp_open_posts` | Open Posts screen (`openPosts`) | Always available |
| `tab_{tab}` | Switch active tab (`selectTab`: `PUBLISHED`, `DRAFTS`, `SCHEDULED`, `TRASHED`) | Shown when `screen != null` |
| `refresh_tab_{tab}` | Pull-to-refresh tab (`pullToRefresh`) without switching tabs | Shown when `screen != null` |
| `load_more_btn` | Load next page (`scrollToEnd`) | List footer when `screen != null` |
| `search_open_btn` | Open search (`openSearch`) | RS toolbar when search inactive |
| `search_tab_{tab}` | Select search target tab (`PUBLISHED`, `DRAFTS`, `SCHEDULED`, `TRASHED`) | Shown in search panel |
| `search_input` | Search query input (`typeSearch`) | `EditText` / `TextInput` in search panel |
| `search_clear_btn` | Clear search query (`typeSearch` `""`) | Shown in search panel |
| `search_close_btn` | Close search (`closeSearch`) | Shown in search panel |
| `density_toggle_btn` | Toggle comfortable / condensed density (`toggleDensity`) | RS toolbar |
| `author_filter_{selection}` | Select author filter (`selectAuthorFilter`: `EVERYONE`, `ME`) | RS toolbar when `isAuthorFilterSupported` |
| `post_row_{postId}` | Open post (`openPost`) | Each visible post row |
| `cancel_opening_post_btn` | Cancel opening post (`cancelOpeningPost`) | Shown while `isOpeningPost` |
| `confirm_pending_action_btn` | Confirm pending dialog (`confirmPendingAction`) | Shown when `pendingConfirmation != null` |
| `dismiss_pending_action_btn` | Dismiss pending dialog (`dismissPendingAction`) | Shown when `pendingConfirmation != null` |
| `snackbar_action_btn` | Tap snackbar action (`snackbarAction`) | Shown when `lastSnackbar.actionLabel != null` |
| `create_post_btn` | Create new post (`createNewPost`) | RS top bar |
