# Sticker favorites and sticker pack hiding

Signal-Android `v8.30.3` → `v8.33.2`.

In `v8.30.3`, stickers can only be used from installed packs or recents, and sticker management can only install or remove installed packs. Add support for **favorite stickers** across the media keyboard, the single-sticker preview sheet, `StickerTables` / `StickerFavoriteRepository`, and **hiding non-blessed sticker packs** in Sticker Management.

## Feature gating

- Favorite stickers and hiding sticker packs in Sticker Management are gated behind `RemoteConfig.internalUser`.
- When `internalUser` is `false`, the keyboard omits the favorites section (`favoritesEnabled == false`), the preview sheet hides its favorite row (`shownFavorite == null`), and `StickerManagementActivity.menuItems` omits `StickerManagement_menu_hide_pack`.

## Sticker favorites storage & limit

- Non-cover sticker rows support `favorited_at`, `unfavorited_at`, and `storage_service_id`.
- Up to `StickerTables.MAX_FAVORITES = 500` favorite stickers can be saved. Adding a new favorite when 500 favorites already exist returns `LIMIT_REACHED` without inserting, while moving an existing favorite to the top (`favorited_at = now`) still succeeds.
- Favoriting a sticker that exists in `sticker` with a file updates `favorited_at = now`, `unfavorited_at = 0`, generates a `storage_service_id`, schedules storage sync, and notifies sticker observers.
- Favoriting a sticker missing from `sticker` (or missing its file on disk) reads the downloaded sticker attachment from `AttachmentTable.getDownloadedStickerAttachment`, writes its bytes to the blob store via `insertFavorite`, schedules `StickerPackDownloadJob.forReference` if the pack has no cover yet and `StickerDownloadJob.forFavorite` if no file existed previously, and notifies sticker observers.
- Favorited stickers keep their files and rows when a pack is uninstalled or orphaned cleanup runs (`deletePack` and `deleteStickersInPackExceptCoverAndFavorites` never delete favorited or storage-synced rows), and appear in emoji search (`getStickersByEmoji`) and recent stickers (`getRecentlyUsedStickers`) even if their pack is no longer installed.

## Media keyboard

- When `favoritesEnabled` is `true`, `SignalStickerKeyboardRepository` prepends `media-keyboard-favorites` (sorted by `favorited_at` descending) before recents and installed packs.
- If the favorites section is empty (`isEmptyFavorites == true`), initial selection skips it and selects the first non-empty-favorites pack instead; tapping an empty favorites tab emits `EmptyFavoritesClicked` (showing `ConversationFragment__press_and_hold_a_sticker_to_add_to_favorites` snackbar) without changing `selectedPackId`.
- Keyboard actions: add to favorites (immediately), move favorite to top (`setFavorite(..., true)`), and remove from favorites (opens `confirmRemoveFavorite` dialog, confirmed/canceled before mutating). Result snackbars: `StickerFavorites__added_to_favorites`, `StickerFavorites__removed_from_favorites`, `StickerFavorites__favorites_limit_reached` (`[500]`), or `StickerFavorites__unknown_error`.
- Search results put emoji matches under `media-keyboard-search-results` (`StickerKeyboardRepository.SEARCH_RESULTS_PACK_ID`) with each sticker's `isFavorite` populated, followed by installed packs matching query by title/author.

## Preview bottom sheet

- For internal users, `StickerPreviewBottomSheet.shownFavorite` reflects whether the sticker is favorited.
- Clicking favorite when unfavorited adds it (`StickerFavorites__added_to_favorites`) and dismisses the sheet; when at limit shows `StickerFavorites__favorites_limit_reached` (`[500]`) and dismisses.
- Clicking favorite when already favorited shows `showRemoveFavoriteDialog = true`; confirming removes the favorite (`StickerFavorites__removed_from_favorites`) and dismisses, while denying clears `showRemoveFavoriteDialog` and keeps the sheet open.

## Sticker management & hiding packs

- Non-blessed packs whose download status is not `InProgress` offer `StickerManagement_menu_hide_pack` when `RemoteConfig.internalUser` is `true`. Blessed packs never offer hide.
- Clicking hide prompts `ConfirmHidePack` (`title = StickerManagement_hide_pack_confirmation`, `body = StickerManagement_hide_installed_pack_confirmation_body` when installed else `StickerManagement_hide_pack_confirmation_body`, `confirm = StickerManagement_menu_hide_pack`).
- Confirming calls `StickerManagementRepository.hideStickerPack`: sets `installed = 0` (via `uninstallPacks`/`hidePack`, deleting non-cover, non-favorite, non-synced sticker rows and their blob files first, then calling `StorageSyncHelper.scheduleSyncForDataChange()`, and then in `StickerManagementRepository` enqueueing `MultiDeviceStickerPackOperationJob(..., REMOVE)` when multi-device and newly uninstalled), sets `hidden = 1`, `unhidden_timestamp_ms = 0`, `hidden_storage_service_id`, excludes the pack from `availablePacks` (`notBlessedPacks` drops it once uninstalled), and shows `StickerManagement_hidden_pack` snackbar with `StickerManagement_undo` action. (Keyboard pack removal calls `StickerManagementRepository.uninstallStickerPacks` with the same effect order: `blobDelete`, then `scheduleStorageSync`, then `MultiDeviceStickerPackOperationJob`.)
- Tapping the snackbar action calls `unhideStickerPack`, clearing `hidden = 0`, setting `unhidden_timestamp_ms = now`, regenerating `hidden_storage_service_id`, scheduling sync, and restoring it to `notBlessedPacks`.
- `deleteOrphanedPacks` preserves packs with `hidden_storage_service_id`, packs referenced by attachments or synced stickers, and blessed packs.

## Subtask Checkpoints

Each benchmark task is decomposed into independent functional subtasks (`checkpoints`). A checkpoint is marked passed only when every scenario assigned to that subtask succeeds without regressions:

1. **`cp1_keyboard_favorites` — Keyboard favorites browsing & toggling**: Open keyboard Favorites section with internal flag gating, add/reorder favorites, and confirm removal.
2. **`cp2_preview_sheet_favorites` — Sticker preview sheet favorites**: Favorite and remove-favorite downloaded or pack stickers from the preview bottom sheet.
3. **`cp3_favorites_storage_and_limit` — Favorites storage, 500-cap & blob safety**: Enforce 500-favorite limit, allow in-place reorder at cap, handle missing blobs, and reuse existing pack cover refs.
4. **`cp4_keyboard_search_and_recents` — Keyboard search & recents integration**: Include uninstalled favorited stickers in search and recents and refresh live search results on favorite changes.
5. **`cp5_pack_hiding_and_uninstall` — Pack hiding & uninstall preservation**: Hide/unhide packs with confirmation dialogs, distinguish installed vs available copy, and preserve favorites across uninstall/orphan cleanup.
