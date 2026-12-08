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

## Build

Run only the build command given in the prompt. The evaluator builds and runs its own instrumentation separately; do not add tests, probes or evaluator code to the project.
