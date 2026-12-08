# For You Feed: Places of Interest & WikiGames Modules

Wikipedia Android `r/50590-r-2026-05-28` → `r/50598-r-2026-07-13`.

This task extends the personalized **For You** Home feed with two reactive modules — **Places of Interest** (`PLACES_OF_INTEREST`) and **Wikipedia Games** (`GAMES`) — along with reactive card/module hiding in `SettingsRepository`, feed language reload and error isolation for Places, reactive `DailyGameHistoryDao` synchronization for daily games, and corresponding controls in `ForYouModulesScreen` and `FeedConfigurationScreen`.

## Places of Interest Module

- **Location prompt vs nearby cards**:
  - `HomeViewModel` observes `Prefs.placesLastLocationFlow` (distinct on `latitude` and `longitude`, ignoring zoom-only updates) combined with the active feed `WikiSite`.
  - When location permission is not granted OR `Prefs.placesLastLocationAndZoomLevel` is `null`, the module renders `PlacesOfInterestLocationPromptCard` (`"Stories from places you love"` / `"Go to Places"`) without making a geosearch network request.
  - Tapping **Go to Places** emits `interaction(action = "click", actionSource = "PlacesOfInterestLocationPromptCard", elementId = "go_to_places")` and launches `PlacesActivity`.
  - When location permission and a saved coordinate are both present, `HomeViewModel` emits a loading state (`isLoading = true`) and fetches nearby geotagged pages via `getGeoSearchWithExtracts(coordinates, 10000, 10)`. Pages without coordinates are filtered out, results are sorted ascending by distance from the saved location, formatted with units (`GeoUtil.getDistanceWithUnit`), and displayed as `PlacesOfInterestCard` items with footer `"<distance> • Based on your location in Places"`.
  - Tapping a `PlacesOfInterestCard` emits `interaction(action = "click", actionSource = "PlacesOfInterestCard", elementId = "article_open", pageData = ...)` and opens `PageActivity` with `HistoryEntry.SOURCE_FEED_PLACES`.
- **Language reload, empty handling & error isolation**:
  - Switching the For You feed language (`_wikiSite`) reactively reloads Places cards for the new language using the saved location.
  - If geosearch returns no geotagged pages, the Places module is omitted (`null`) without showing an error.
  - Exceptions in the Places flow are caught locally so `forYouState.error` stays `null` and other `For You` modules remain visible; refreshing/retrying For You recovers the Places module when the request succeeds.

## Wikipedia Games Module

- **Supported-language gating**:
  - `HomeViewModel.gameModule` evaluates `getSupportedGames(site.languageCode)` for the **current feed language** only (not across all `appLanguageCodes`), expanding base language variants via `LanguageUtil.getSupportedLanguageCodes` (e.g., `"zh"` supports `"zh-hans"`).
  - If no games are supported for the active feed language, `gameModule` short-circuits immediately with `null` without querying `DailyGameHistoryDao` or `getOnThisDay`.
- **Daily game states & reactive sync**:
  - For supported languages, `gameModule` observes `DailyGameHistoryDao.findGameHistoryByDateFlow(WHICH_CAME_FIRST.ordinal, lang, year, month, day)`.
  - `OnThisDayGameProvider.getGameEvents` filters out events with invalid years or 1–4 digit years in their text, deduplicates by year, deterministically pairs questions, and `getGameState` populates `event1` and `event2` across all three states:
    - `Preview` (no record today): button `"Play today's game"`
    - `InProgress` (`status = GAME_IN_PROGRESS`): button `"Continue today's game"`, `currentQuestion`
    - `Completed` (`status = GAME_COMPLETED`): button `"Review results"`, `score`, `totalQuestions`, `currentStreak` (from `DailyGameHistoryDao.getCurrentStreak`)
  - Any insert/upsert to `DailyGameHistoryDao` for today's game triggers `findGameHistoryByDateFlow` and rebuilds `GamesModule` reactively without a manual feed refresh.
  - `GamesModule` appends a trailing `GamesModulePromptCard` (`"Want to play more games?"` / `"Games hub"`). Hiding `WikiGameCard` keeps `GamesModulePromptCard` visible.
- **Game card actions**:
  - Tapping either `GameEventCard` or the primary CTA button invokes `HomeAction.GameActionClick`, emitting `interaction(action = "click", actionSource = "WikiGameCard", elementId = "play_click" | "continue_click" | "review_click", actionContext = {"game": "WHICH_CAME_FIRST"})` and launching `OnThisDayGameActivity` with `invokeSource = FEED`, `wikiSite`, and `gameStatus`.
  - Tapping the `GamesModulePromptCard` CTA emits `interaction(action = "click", actionSource = "GamesModulePromptCard", elementId = "go_to_games_hub")` and opens `GamesHubActivity`.

## Module Visibility, Settings & Persistence

- `ForYouModuleType` adds `PLACES_OF_INTEREST` and `GAMES` alongside `BASED_ON_INTEREST`, `BECAUSE_YOU_READ`, and `CONTINUE_READING`, and orders `forYouState.modules` by `ForYouModuleType` enum ordinal.
- `FeedConfigurationType` adds `LOCATION` in `ModulesViewModel` / `FeedConfigurationScreen`, routing clicks to `PlacesActivity`.
- `SettingsRepository` persists both `hiddenModules` and `hiddenCards` (migrating legacy `Prefs.hiddenCards`).
- Toggling modules in `ForYouModulesScreen` emits `"enable"` / `"disable"` interactions (`actionSubtype = "feed_for_you"`, `elementId = moduleKey`), triggers the empty-feed confirmation dialog when all modules are disabled (`modules_off_confirm` / `modules_off_cancel`, where cancel re-enables the last toggled module), and preserves visibility, hidden cards, and `Prefs.placesLastLocationAndZoomLevel` across feed reloads.
- Overflow card/module hiding emits `card_hide` / `module_hide` interactions and a snackbar whose undo action restores the card/module (`undo_card_hide` / `undo_module_hide`).

## Subtask Checkpoints

1. **`cp1_places_location_prompt_and_nearby_cards`**: Render location prompt CTA when permission or saved location is unavailable, fetch and sort nearby geotagged Places cards when available, and route Places CTA and article clicks.
2. **`cp2_places_language_reload_and_error_recovery`**: Reload Places cards on feed language or coordinate changes while ignoring zoom-only updates, isolate Places geosearch failures so other For You modules remain intact, and recover on retry.
3. **`cp3_wikigames_language_gating_and_daily_states`**: Gate GamesModule strictly on supported feed languages including variants, and render WikiGameCard plus GamesModulePromptCard across unplayed preview, in-progress, and completed states.
4. **`cp4_game_card_actions_and_history_sync`**: Route GameEventCard, play CTA, and GamesHub prompt clicks with game status metadata, observe DailyGameHistoryDao updates reactively in For You, and support hiding WikiGameCard while retaining the prompt card.
5. **`cp5_module_visibility_settings_and_persistence`**: Expose PLACES_OF_INTEREST and GAMES toggles in ForYouModulesScreen and LOCATION in FeedConfigurationScreen, handle all-off confirmation, support overflow hide/undo, and persist visibility and location across reloads.
