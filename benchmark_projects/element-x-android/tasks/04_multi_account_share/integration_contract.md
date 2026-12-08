# Integration contract: application root owner

The benchmark observes the app only through the application root owner that already exists in the base
project. Keep its class name, location, constructor and method signatures. Extend its event handling
and snapshot as described here, by wiring them to the real production classes (root flow, session cache,
client factory, share and room select presenters); do not compute snapshot values in the owner itself.

| Platform | Owner | Location |
|---|---|---|
| Android | `io.element.android.benchmark.AppRootOwner(context: Context)` | `app/src/main/kotlin/io/element/android/benchmark/AppRootOwner.kt` |
| ArkTS | `AppRootOwner(context: common.UIAbilityContext)` | `entry/src/main/ets/benchmark/AppRootOwner.ets` |

Methods (Android / ArkTS): `mount(given)` builds the stored sessions and the SDK from a fixture with the
fields listed here (see the example scenarios in `public_transitions.json`): `latestSessionId`, and
`sessions`, each with `userId`, `displayName`, `isTokenValid`, `verification` (`Verified`/`NotVerified`),
`restoreFails`, and `rooms` (`roomId`, `name`, `membership`, `isSpace`, `send`); `dispatch(event)` /
`async dispatch(event): Promise<void>`; `snapshot()`; `effects()`; `invokedMethods()`.

The fixture-backed leaves under `benchmark/sdk` stand in for the Matrix SDK (FFI clients) and the session
store. Do not change them. Production code must reach them through the `libraries/matrix/api`
(ArkTS: `matrix/MatrixApi`) interfaces.

## Events (`name` field)

| Event | Fields | Meaning |
|---|---|---|
| `appStarted` | – | The application starts |
| `incomingShare` | `text` | Another app shares text with Element X |
| `roomSelectToggleRoom` | `roomId` | Tap on a room of the share room picker |
| `roomSelectSearch` | `query` | The room picker search query changed |
| `roomSelectToggleAccountList` | – | Expand or collapse the account switch |
| `roomSelectSelectAccount` | `sessionId` | Pick an account in the account switch |
| `roomSelectConfirm` | – | Confirm the picked rooms (of the selected account) |
| `roomSelectCancel` | – | Leave the room picker |
| `shareClearError` | – | Dismiss the share error dialog |
| `verificationDone` | `sessionId` | The other account's session verification screen finished |
| `sdkAuthError` | `sessionId`, optional `isSoftLogout` | The SDK client of that session received an auth error |
| `sdkVerificationChanged` | `sessionId`, `status` | The SDK reports a new verification state for that session |
| `sessionRemoved` | `sessionId` | The session was removed from the session store |

## Snapshot

```text
{
  "backstack": [ { "target": "SplashScreen" | "NotLoggedInFlow" | "LoggedInFlow" | "SignedOutFlow" | "Room"
                             | "IncomingShare" | "OtherAccountSessionVerification",
                   "sessionId"?: string, "roomId"?: string }, ... ],   // screens from bottom to top; a Room follows its LoggedInFlow
  "latestSessionId": string | null,
  "sessions": [ { "sessionId": string, "isTokenValid": boolean }, ... ],   // stored sessions, in store order
  "cachedSessionIds": [ string, ... ],                                      // sessions with a client in memory, in restoration order
  "share": null | { "status": "uninitialized" | "loading" | "failure" }
                | { "status": "success", "sessionId": string, "roomIds": [string, ...] },
  "roomSelect": null | {
    "selectedAccount": string,
    "otherAccounts": [string, ...],          // every other stored account, in store order
    "showAccountSwitch": boolean,
    "isAccountListExpanded": boolean,
    "hasRoomListError": boolean,
    "selectedRoomIds": [string, ...],
    "query": string,
    "result": { "type": "Initial" } | { "type": "NoResultsFound" } | { "type": "Results", "roomIds": [string, ...] }
  }
}
```

## Effects

The effect log is written by the existing SDK leaf only: `send` (fields `sessionId`, `roomId`, `body`, `result`).

## Interactive UI Controls

The launcher `Activity` (Android) and `pages/Index` (ArkTS) must render interactive controls bound directly to `AppRootOwner` (using `contentDescription` + `tag` on Android and `.id(...)` on ArkTS) so the evaluator can drive every user action via real on-screen touch and text-input events:

| Control ID | Action | Platform visibility |
|---|---|---|
| `room_select_account_toggle` | Expand or collapse account switch (`roomSelectToggleAccountList`) | `final` (`v26.10.1`) when `roomSelect != null && showAccountSwitch == true` |
| `room_select_account_row_{sessionId}` | Select account (`roomSelectSelectAccount`) | `final` (`v26.10.1`) when `roomSelect != null && showAccountSwitch == true` |
| `room_select_search_input` | Search query (`roomSelectSearch`) | `base` & `final` `EditText` / `TextInput` when `roomSelect != null` |
| `room_select_search_clear_btn` | Clear search query (`roomSelectSearch` `""`) | `base` & `final` when `roomSelect != null` |
| `room_select_room_row_{roomId}` | Toggle room selection (`roomSelectToggleRoom`) | `base` & `final` when `roomSelect != null` |
| `room_select_confirm_btn` | Confirm share (`roomSelectConfirm`) | `base` & `final` when `roomSelect != null` |
| `room_select_cancel_btn` | Cancel share (`roomSelectCancel`) | `base` & `final` when `roomSelect != null` |
| `share_clear_error_btn` | Dismiss share failure (`shareClearError`) | `base` & `final` when `share != null && share.status == "failure"` |

## Build

Run only the build command given in the prompt. The evaluator builds and runs its own instrumentation
separately; do not add tests, probes or evaluator code to the project.
