# Integration contract: room screen page owner

The benchmark observes the app only through the room screen page owner that already exists in
the base project. Keep its class name, location, constructor and method signatures. Extend its
event handling and its snapshot as described here, by wiring them to the real production
presenters; do not compute snapshot values in the owner itself.

| Platform | Owner | Location |
|---|---|---|
| Android | `io.element.android.benchmark.ForwardFeatureOwner(context: Context)` | `app/src/main/kotlin/io/element/android/benchmark/ForwardFeatureOwner.kt` |
| ArkTS | `ForwardFeatureOwner(context: common.UIAbilityContext)` | `entry/src/main/ets/benchmark/ForwardFeatureOwner.ets` |

Methods (Android / ArkTS):

- `mount(given: JSONObject)` / `mount(given: Record<string, Object>): void` builds the session
  from a fixture with the fixture fields listed here (see the example scenarios in `public_transitions.json`) (`currentRoomId`,
  `featureFlags`, `timeline` most recent first, `rooms`, `recentlyVisitedRoomIds`).
- `dispatch(event)` / `async dispatch(event): Promise<void>` handles one user or SDK event.
- `snapshot()` returns the rendered state described below.
- `effects()` returns the external effect log; `invokedMethods()` returns the call trace.

The fixture-backed SDK leaves under `benchmark/sdk` stand in for the Matrix SDK. Do not change
them; production code must keep reaching the SDK through the `libraries/matrix/api`
(ArkTS: `matrix/MatrixApi`) interfaces.

## Events (`name` field)

| Event | Fields | Meaning |
|---|---|---|
| `messageActionForward` | `eventId` | The Forward action of a message's action list |
| `toggleSelection` | `eventId` | Tap on a message while selection mode is active |
| `exitSelectionMode` | – | Close button / back in selection mode |
| `confirmSelectionAction` | – | The Forward button of the selection mode top bar |
| `timelineUpdated` | `timeline` | The SDK replaced the timeline items |
| `featureFlagChanged` | `flag`, `enabled` | A feature flag value changed |
| `roomSelectToggleRoom` | `roomId` | Tap on a room in the room picker |
| `roomSelectSearch` | `query` | The room picker search query changed |
| `roomSelectConfirm` | – | Confirm the picked rooms |
| `roomSelectCancel` | – | Leave the room picker |
| `clearForwardError` | – | Dismiss the forward error dialog |

## Snapshot

```text
{
  "screen": "messages" | "forward",          // the screen on top of the room back stack
  "currentRoomId": string,
  "timeline": {
    "itemCount": number,
    "selection": { "mode": "disabled" }
               | { "mode": "active", "action": "Forward",
                   "selectedEventIds": [eventId, ...] },   // in the order they were selected
    "selectedCount": number
  },
  "forward": null | {                         // non-null while the forward screen is displayed
    "eventIds": [eventId, ...],               // the events being forwarded, in sending order
    "roomSelect": {
      "maxNumberOfRooms": number,
      "canSelectMoreRooms": boolean,
      "selectedRoomIds": [roomId, ...],        // in the order they were picked
      "suggestionRoomIds": [roomId, ...],      // the suggestions currently displayed
      "query": string,
      "result": { "type": "Initial" } | { "type": "NoResultsFound" }
              | { "type": "Results", "roomIds": [roomId, ...] }   // the regular room list displayed
    },
    "action": { "status": "uninitialized" | "loading" }
            | { "status": "success", "roomIds": [roomId, ...] }
            | { "status": "failure", "failedRoomIds": [roomId, ...] }
  }
}
```

## Effects

The effect log is written by the existing leaves only: `send` (SDK room timeline),
`navigateToRoom` (flow callback), `snackbar` (`SnackbarDispatcher`, field `message`) and
`asyncIndicator` (`AsyncIndicatorState`, fields `text` and `quantity`). Use the string keys
named in the requirement.

## Interactive UI Controls

The launcher `Activity` (Android) and `pages/Index` (ArkTS) must render real interactive controls bound directly to `ForwardFeatureOwner` (`contentDescription` + `tag` on Android / `.id(...)` on ArkTS) so the evaluator drives every user UI action via real on-screen touch and text input events:

| Control ID | Action | Platform visibility |
|---|---|---|
| `message_action_forward_{eventId}` | Tap Forward action on a forwardable message (`messageActionForward`) | `base` & `final` when `screen == "messages"` and `timeline.selection.mode != "active"` |
| `timeline_message_{eventId}` | Tap message row to toggle selection (`toggleSelection`) | `final` (`v26.10.1`) when `screen == "messages"` and `timeline.selection.mode == "active"` |
| `selection_exit_btn` | Exit selection mode (`exitSelectionMode`) | `final` (`v26.10.1`) when `screen == "messages"` and `timeline.selection.mode == "active"` |
| `selection_confirm_btn` | Confirm selection to forward (`confirmSelectionAction`) | `final` (`v26.10.1`) when `screen == "messages"` and `timeline.selection.mode == "active"` |
| `room_select_search_input` | Room picker search query field (`roomSelectSearch`) | `base` & `final` when `screen == "forward"` |
| `room_select_search_clear_btn` | Clear room picker search query (`roomSelectSearch` with empty query) | `base` & `final` when `screen == "forward"` |
| `room_select_row_{roomId}` | Toggle room selection (`roomSelectToggleRoom`) | `base` & `final` when `screen == "forward"` (displayed suggestions and results) |
| `room_select_confirm_btn` | Confirm picked destination rooms (`roomSelectConfirm`) | `base` & `final` when `screen == "forward"` |
| `room_select_cancel_btn` | Cancel / leave room picker (`roomSelectCancel`) | `base` & `final` when `screen == "forward"` |
| `forward_error_clear_btn` | Dismiss forward error dialog (`clearForwardError`) | `base` & `final` when `screen == "forward"` and `forward.action.status == "failure"` |

External environment / SDK callbacks (`timelineUpdated`, `featureFlagChanged`) remain at the Fixture boundary (`owner.dispatch`).

## Build

Run only the build command given in the prompt. The evaluator builds and runs its own
instrumentation separately; do not add tests, probes or evaluator code to the project.
