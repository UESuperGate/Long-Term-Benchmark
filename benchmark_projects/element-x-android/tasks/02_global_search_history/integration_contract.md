# Integration contract: global search page owner

The benchmark observes the app only through the global search page owner that already exists in the
base project. Keep its class name, location, constructor and method signatures. Extend its event
handling and its snapshot as described here, by wiring them to the real production presenter and
stores; do not compute snapshot values in the owner itself.

| Platform | Owner | Location |
|---|---|---|
| Android | `io.element.android.benchmark.GlobalSearchOwner(context: Context)` | `app/src/main/kotlin/io/element/android/benchmark/GlobalSearchOwner.kt` |
| ArkTS | `GlobalSearchOwner(context: common.UIAbilityContext)` | `entry/src/main/ets/benchmark/GlobalSearchOwner.ets` |

Methods (Android / ArkTS):

- `mount(given)` builds the session from a fixture with the fixture fields listed here (see the example scenarios in `public_transitions.json`)
  (`featureFlags`, `rooms`, `messageSearch`, `searchBackfill`, optional `persistedSearchHistory`, which
  the fixture writes as the session's `search_history` file before the screen is created).
- `dispatch(event)` / `async dispatch(event): Promise<void>` handles one user or SDK event.
- `snapshot()` returns the rendered state described below.
- `effects()` returns the external effect log; `invokedMethods()` returns the call trace.

The fixture-backed SDK leaves under `benchmark/sdk` stand in for the Matrix SDK and the platform. Do
not change them. Production code must reach the SDK through the `libraries/matrix/api`
(ArkTS: `matrix/MatrixApi`) interfaces, and must use the provided `Poller` to watch long-running tasks.
The session file directory is `MatrixClient.sessionPaths.fileDirectory`.

## Events (`name` field)

| Event | Fields | Meaning |
|---|---|---|
| `toggleSearchVisibility` | – | Open or close the search screen |
| `typeQuery` | `query` | The search field text changed |
| `clearQuery` | – | The clear button of the search field |
| `selectTarget` | `target` (`ROOMS`/`MESSAGES`) | The search target selector |
| `submitSearch` | – | The keyboard search action |
| `openRoomResult` | `roomId` | Tap on a room result |
| `openMessageResult` | `roomId`, `eventId` | Tap on a message result |
| `selectHistoryItem` | `kind` (`query`/`room`), `term` or `roomId` | Tap on a displayed recent search |
| `removeHistoryItem` | `kind`, `term` or `roomId` | The remove button of a displayed recent search |
| `clearHistory` | – | The clear-all button of recent searches |
| `sdkBackfillFinished` | – | The SDK completes running backfills (the fixture then advances the `Poller`) |

## Snapshot

```text
{
  "isEnabled": boolean,                        // message search feature flag
  "isSearchActive": boolean,
  "query": string,
  "target": "ROOMS" | "MESSAGES",
  "results": { "status": "uninitialized" | "loading" }
           | { "status": "success", "type": "rooms", "roomIds": [roomId, ...] }
           | { "status": "success", "type": "messages", "eventIds": [eventId, ...] },
  "history": { "status": "uninitialized" | "loading" }
           | { "status": "success",
               "items": [ { "kind": "query", "term": string }
                        | { "kind": "room", "roomId": string, "name": string }, ... ] },  // displayed, most recent first
  "persistedHistory": null | [...] | string    // the search_history file re-read from disk (already in the base owner)
}
```

## Effects

The effect log is written by the existing leaves only: `startSearchBackfill` (field `strategy`),
`closeSearchBackfill` (closing a backfill handle) and `navigateToRoom` (field `roomId`).

## Build

Run only the build command given in the prompt. The evaluator builds and runs its own instrumentation
separately; do not add tests, probes or evaluator code to the project.
