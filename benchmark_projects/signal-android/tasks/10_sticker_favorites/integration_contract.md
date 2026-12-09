# Integration contract: Sticker screens owner

The benchmark observes the app only through `StickerScreenOwner`, which already exists in the base project. Keep its class name, location, constructor and method signatures. Wire its events and snapshot directly to the real production classes; do not compute snapshot values in the owner itself.

| Platform | Owner | Location |
|---|---|---|
| Android | `org.thoughtcrime.securesms.benchmark.StickerScreenOwner(context: Context)` | `app/src/main/kotlin/org/thoughtcrime/securesms/benchmark/StickerScreenOwner.kt` |
| ArkTS | `StickerScreenOwner(context: common.UIAbilityContext)` | `entry/src/main/ets/benchmark/StickerScreenOwner.ets` |

Methods (Android / ArkTS): `mount(given)` initializes `FixtureClock`, `FixtureExecutor`, `FixtureSqlDatabase` (`sticker_pack`, `sticker`, `attachment`, plus optional `seedFavorites` helper `{ "packId", "count", "filePath", "baseFavoritedAt" }` to bulk-seed initial favorite rows), `FixtureBlobStore` (`blobs`), `FixtureRemoteConfig` (`internalUser`), `FixtureAccountValues` (`isMultiDevice`), and `FixtureJobManager` / `FixtureStorageService` / `FixtureMessageSender` / `FixturePlatformUi`; `dispatch(event)` / `async dispatch(event): Promise<void>`; `snapshot()`; `effects()`; `invokedMethods()`.

Production code must only reach the database, blob store, clock, preferences, jobs, storage sync, message sending and UI chrome through `AppDependencies` and `SignalDatabase`.

## Events (`name` field)

| Event | Fields | Meaning |
|---|---|---|
| `openKeyboard` / `closeKeyboard` | – | Open or close the sticker keyboard in `ConversationFragment` |
| `keyboardTapPack` | `packId` | Select a sticker pack tab on `StickerPageViewModel` |
| `keyboardSearch` | `query` | Update the sticker keyboard search query |
| `keyboardTapSticker` | `packId`, `stickerId`, optional `sectionId` | Tap a sticker to send it |
| `keyboardLongPressSticker` | `packId`, `stickerId`, optional `sectionId` | Long-press a sticker to open preview |
| `keyboardAddToFavorites` | `packId`, `stickerId`, optional `sectionId` | Add sticker to favorites from keyboard menu |
| `keyboardRemoveFavorite` | `packId`, `stickerId`, optional `sectionId` | Request removing sticker from favorites from keyboard menu |
| `keyboardConfirmRemoveFavorite` / `keyboardCancelRemoveFavorite` | – | Confirm or cancel removing favorite on keyboard |
| `keyboardMoveFavoriteToTop` | `packId`, `stickerId`, optional `sectionId` | Move existing favorite to top on keyboard |
| `keyboardRemovePack` | `packId`, `packKey` | Request uninstalling a pack from keyboard |
| `keyboardConfirmRemovePack` / `keyboardCancelRemovePack` | – | Confirm or cancel pack uninstall on keyboard |
| `keyboardClearRecents` | – | Clear recently used stickers |
| `openStickerPreview` | `packId`, `packKey`, `stickerId`, optional `emoji` | Open `StickerPreviewBottomSheet` for a sticker |
| `previewFavoriteClick` | – | Tap the favorite button on the preview sheet |
| `previewRemoveFavoriteConfirm` / `previewRemoveFavoriteDeny` | – | Confirm or cancel removing favorite in the preview sheet dialog |
| `previewDismiss` | – | Dismiss the preview sheet |
| `openManagement` / `managementResume` / `closeManagement` | – | Open, resume, or close `StickerManagementActivity` |
| `managementMenuClick` | `packId`, `item` | Click a pack overflow menu item |
| `managementDialogConfirm` / `managementDialogDeny` | – | Confirm or cancel the active management dialog |
| `managementSnackbarAction` / `managementSnackbarDismiss` | – | Tap snackbar action (undo) or dismiss snackbar |
| `managementToggleSelect` | `packId` | Toggle pack selection in management |
| `managementRemoveSelected` | – | Uninstall all selected packs |
| `advanceClock` | `ms` | Advance wall/main-thread clock by `ms` milliseconds |
| `stickerSequence` | `steps` | Dispatch a list of events in order |

## Snapshot

```text
{
  "keyboard": null | {
    "favoritesEnabled": boolean,
    "selectedPackId": string | null,
    "searchQuery": string,
    "hasNoSearchResults": boolean,
    "confirmRemovePack": string | null,
    "confirmRemoveFavorite": null | { "packId": string, "stickerId": number },
    "packs": [ { "id": string, "isEmptyFavorites": boolean, "stickerCount": number,
                 "stickers": [ { "packId": string, "stickerId": number, "emoji": string | null, "isFavorite": boolean } ] } ]  // first 10
  },
  "preview": null | {
    "isShowing": boolean,
    "packId": string,
    "stickerId": number,
    "shownFavorite": boolean | null,
    "showRemoveFavoriteDialog": boolean
  },
  "management": null | {
    "blessedPackIds": [string, ...],
    "notBlessedPackIds": [string, ...],
    "installedPackIds": [string, ...],
    "multiSelectEnabled": boolean,
    "selectedPackIds": [string, ...],
    "dialog": null | { "title": string, "body": string, "confirm": string },
    "snackbar": null | { "message": string, "actionLabel": string | null }
  },
  "favoriteCount": number,
  "favoriteStickers": [ { "packId": string, "stickerId": number, "emoji": string, "favoritedAt": number, "hasFile": boolean } ],  // first 10
  "hiddenPackIds": [string, ...]
}
```

## Effects

Recorded by `EffectLog`: `scheduleStorageSync`, `enqueueJob` (`factoryKey`, `data`), `sendSticker` (`packId`, `packKey`, `stickerId`, `emoji`), `snackbar` (`message`, `args`), `startActivity` (`activity`, `extras`), `blobWrite` (`path`), `blobDelete` (`path`).

## Interactive UI Controls

The launcher `Activity` (Android) and `pages/Index` (ArkTS) must render real interactive controls bound directly to `StickerScreenOwner` (`contentDescription` on Android / `.id(...)` on ArkTS) so the evaluator drives every user action via real on-screen touch/input/long-press events (`uiInteractionMode: "real_ui"`). External lifecycle/clock callbacks (`advanceClock`, `managementResume`) stay outside `uiActions` and dispatch across the fixture boundary.

| Control ID | Action | Notes |
|---|---|---|
| `conv_open_keyboard_btn` | Open sticker keyboard (`openKeyboard`) | Always available in top bar |
| `conv_open_management_btn` | Open sticker management (`openManagement`) | Always available in top bar |
| `conv_preview_sticker_{packId}_{stickerId}` | Open sticker preview (`openStickerPreview`) | Conversation attachment/sticker chips |
| `kb_search_input` | Search query (`keyboardSearch`) | `EditText` (`showSoftInputOnFocus = false`) / `TextInput` in keyboard |
| `kb_search_clear_btn` | Clear search (`keyboardSearch` `""`) | Keyboard search row |
| `kb_pack_tab_{packId}` | Select pack tab (`keyboardTapPack`) | Each pack tab in keyboard |
| `kb_clear_recents_btn` | Clear recent stickers (`keyboardClearRecents`) | `media-keyboard-recents` section header |
| `kb_pack_remove_{packId}` | Request pack removal (`keyboardRemovePack`) | Installed pack section headers (`packKey != null`) |
| `kb_confirm_remove_pack_btn` | Confirm pack removal (`keyboardConfirmRemovePack`) | Shown when `confirmRemovePack != null` |
| `kb_cancel_remove_pack_btn` | Cancel pack removal (`keyboardCancelRemovePack`) | Shown when `confirmRemovePack != null` |
| `kb_sticker_{packId}_{stickerId}` | Tap (`keyboardTapSticker`) / Long-press (`keyboardLongPressSticker`) | Sticker tile (`onClick` + `onLongClick` / `LongPressGesture`) |
| `kb_sticker_add_fav_{sectionId}_{packId}_{stickerId}` | Add sticker to favorites (`keyboardAddToFavorites`) | Non-favorited stickers when `favoritesEnabled` |
| `kb_sticker_move_top_{sectionId}_{packId}_{stickerId}` | Move favorite to top (`keyboardMoveFavoriteToTop`) | Favorited stickers in `media-keyboard-favorites` |
| `kb_sticker_rem_fav_{sectionId}_{packId}_{stickerId}` | Request remove favorite (`keyboardRemoveFavorite`) | Favorited stickers when `favoritesEnabled` |
| `kb_confirm_remove_fav_btn` | Confirm remove favorite (`keyboardConfirmRemoveFavorite`) | Shown when `confirmRemoveFavorite != null` |
| `kb_cancel_remove_fav_btn` | Cancel remove favorite (`keyboardCancelRemoveFavorite`) | Shown when `confirmRemoveFavorite != null` |
| `preview_favorite_btn` | Toggle favorite (`previewFavoriteClick`) | Shown on preview sheet when `shownFavorite != null` |
| `preview_dismiss_btn` | Dismiss preview sheet (`previewDismiss`) | Shown on active preview sheet |
| `preview_remove_fav_confirm_btn` | Confirm remove favorite (`previewRemoveFavoriteConfirm`) | Shown when `showRemoveFavoriteDialog` |
| `preview_remove_fav_deny_btn` | Cancel remove favorite (`previewRemoveFavoriteDeny`) | Shown when `showRemoveFavoriteDialog` |
| `mgmt_pack_select_{packId}` | Toggle pack selection (`managementToggleSelect`) | Each pack row in management |
| `mgmt_menu_{packId}_{item}` | Click pack menu item (`managementMenuClick`) | Hide / Remove buttons from `menuItems(pack)` |
| `mgmt_remove_selected_btn` | Uninstall selected packs (`managementRemoveSelected`) | Shown when `multiSelectEnabled` |
| `mgmt_dialog_confirm_btn` | Confirm management dialog (`managementDialogConfirm`) | Shown when `management.dialog != null` |
| `mgmt_dialog_deny_btn` | Cancel management dialog (`managementDialogDeny`) | Shown when `management.dialog != null` |
| `mgmt_snackbar_action_btn` | Tap snackbar action (`managementSnackbarAction`) | Shown when `snackbar.actionLabel != null` |
| `mgmt_snackbar_dismiss_btn` | Dismiss snackbar (`managementSnackbarDismiss`) | Shown when `management.snackbar != null` |

## Build

Run only the build command given in the prompt. The evaluator builds and runs its own instrumentation separately; do not add tests, probes or evaluator code to the project.
