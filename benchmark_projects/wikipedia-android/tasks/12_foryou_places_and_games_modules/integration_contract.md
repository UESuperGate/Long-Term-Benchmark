# Integration contract: PlacesGamesFeedOwner

The benchmark observes the app only through the feed owner that already exists in the base project. Keep its
class name, location, constructor and method signatures. Extend its event handling and snapshot as described
here, by wiring them to the real production classes; do not compute snapshot values in the owner itself.

| Platform | Owner | Location |
|---|---|---|
| Android | `org.wikipedia.benchmark.PlacesGamesFeedOwner(context: Context)` | `app/src/main/kotlin/org/wikipedia/benchmark/PlacesGamesFeedOwner.kt` |
| ArkTS | `PlacesGamesFeedOwner(context: common.UIAbilityContext)` | `entry/src/main/ets/benchmark/PlacesGamesFeedOwner.ets` |

Methods (Android / ArkTS): `mount(given)`; `dispatch(event)` / `async dispatch(event): Promise<void>`;
`snapshot()`; `effects()`; `invokedMethods()`.

`mount(given)` sets up `WikipediaApp` over the fixture leaves: `language`, `languages`, `selectedTab`,
`today` (`year`, `month`, `day`), `locationPermission`, `localeCountry`, `prefs` (`placesLastLocation`,
`hiddenModules`, `hiddenCards`, `legacyHiddenCards`, `otdGameQuestionsPerDay`), `db` (`topicInterests`,
`readingHistory`, `dailyGameHistory`), `server` (`geoPages`, `onThisDay`, `topicArticles`, `moreLike`,
`deferred`, `failGeoSearch`, `failGeoSearchCalls`, `failOnThisDay`), and `openFeed`. Effects recorded during
`mount` are discarded.

The fixture leaves under `benchmark/sdk` (ArkTS: `benchmark/sdk`) stand in for the network, preferences,
permissions, daily game history store, analytics, snackbars, and activities. Do not change them or the
`sdk` interfaces. Timing must use `MainScheduler`. After every event the owner lets the main thread run until idle.

## Events (`name` field)

| Event | Fields | Meaning |
|---|---|---|
| `feedSequence` | `steps` | Execute a sequence of events in order |
| `openFeed` | – | Launch/resume the Home feed screen |
| `selectTab` | `tab` | Switch between `FOR_YOU` and `COMMUNITY` tabs |
| `selectFeedLanguage` | `language` | Switch the active feed language |
| `refreshForYou` | – | Refresh the For You tab (and retry reactive modules) |
| `grantLocationPermission` | `granted` | Update runtime location permission and re-evaluate Places |
| `updateLocation` | `latitude`, `longitude`, `zoom?` | Save `Prefs.placesLastLocationAndZoomLevel` |
| `clearLocation` | – | Clear `Prefs.placesLastLocationAndZoomLevel` |
| `tapPlacesPromptCta` | – | Tap "Go to Places" on `PlacesOfInterestLocationPromptCard` |
| `tapPlacesCard` | `index` | Tap a `PlacesOfInterestCard` item |
| `hidePlacesCard` | `index` | Overflow-hide a `PlacesOfInterestCard` item |
| `tapGameEventCard` | `cardIndex?`, `eventIndex?` | Tap a `GameEventCard` inside `WikiGameCard` |
| `tapGameActionButton` | `cardIndex?` | Tap the primary play/continue/review button on `WikiGameCard` |
| `tapGamesHubPrompt` | – | Tap "Games hub" on `GamesModulePromptCard` |
| `hideGameCard` | `index?` | Overflow-hide a `WikiGameCard` item |
| `recordGameProgress` | `language?`, `status`, `score`, `currentQuestionIndex`, `gameData?`, `playType?` | Upsert today's `DailyGameHistory` record in `DailyGameHistoryDao` |
| `hideModule` | `moduleKey` | Overflow-hide a For You module |
| `tapSnackbarAction` | – | Tap the undo action on the active snackbar |
| `openForYouModulesSettings` | – | Open `ForYouModulesScreen` in `HomeFeedSettingsActivity` |
| `openFeedConfiguration` | – | Switch to `FeedConfigurationScreen` in `HomeFeedSettingsActivity` |
| `toggleForYouModule` | `moduleKey`, `visible` | Toggle a module switch in `ForYouModulesScreen` |
| `confirmAllModulesOff` / `cancelAllModulesOff` | – | Confirm or cancel the all-modules-disabled dialog |
| `tapFeedConfigLocation` | – | Tap the `LOCATION` entry in `FeedConfigurationScreen` |
| `returnToFeed` | – | Return from settings to `HomeActivity` |
| `recreateFeed` | – | Recreate `HomeActivity` / `HomeViewModel` keeping persisted state |
| `serverRespond` | `api` | Deliver the oldest deferred response for `api` |
| `clockAdvance` | `ms` | Advance the main-thread virtual clock |

## Snapshot

```text
{
  "activity": string | null,
  "lastLaunchedExtras": object | null,
  "selectedTab": "FOR_YOU" | "COMMUNITY",
  "wikiSiteLanguage": string,
  "forYou": {
    "isInitialLoading": boolean,
    "error": string | null,
    "emptyState": "ALL_MODULES_HIDDEN" | "NO_DATA" | null,
    "moduleKeys": [string],
    "placesModule": null | {
      "isLoading": boolean,
      "hasLocationPermission": boolean,
      "mode": "loading" | "location_prompt" | "cards",
      "promptCard": null | { "title": string, "buttonText": string },
      "cards": [ { "title": string, "displayText": string, "distance": string, "footerText": string, "languageCode": string } ]
    },
    "gamesModule": null | {
      "isLoading": boolean,
      "cards": [
        {
          "type": "wikiGame", "game": string, "date": string, "langCode": string,
          "gameState": "preview" | "in_progress" | "completed",
          "buttonText": string, "currentQuestion": number, "score": number,
          "totalQuestions": number, "currentStreak": number,
          "event1": { "text": string, "year": number },
          "event2": { "text": string, "year": number }
        }
        | { "type": "gamesPrompt", "title": string, "buttonText": string }
      ]
    }
  },
  "settings": null | {
    "screen": "forYouModules" | "feedConfiguration",
    "availableModuleKeys": [string],
    "visibleModuleKeys": [string],
    "hiddenModuleKeys": [string],
    "allOffDialogVisible": boolean,
    "feedConfigTypes": [string]
  },
  "prefs": {
    "homeLanguageCode": string,
    "placesLastLocation": null | { "latitude": number, "longitude": number, "zoom": number },
    "hiddenModules": [string],
    "hiddenCards": [string]
  }
}
```

## Effects

Written by the fixture leaves: `request` (`api`, `language`, `coordinates?`, `month?`, `day?`, `topic?`),
`interaction` (`instrument`, `action`, `actionSource`, `actionSubtype`, `elementId`, `pageData`, `actionContext`),
`snackbar` (`message`, `actionLabel`), and `startActivity` (`activity`, `extras?`).

## Build

Run only the build command given in the prompt. The evaluator builds and runs its own instrumentation
separately; do not add tests, probes or evaluator code to the project.
