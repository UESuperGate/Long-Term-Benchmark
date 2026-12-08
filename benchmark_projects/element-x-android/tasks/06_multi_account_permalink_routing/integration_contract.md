# Integration contract: application root owner

The benchmark observes the app only through the application root owner in the base project. Keep its class name, location, constructor and method signatures. Extend its event handling and snapshot as described here by wiring them to the production classes (`RootFlow`, `IntentResolver`, `DefaultPermalinkParser`, `DefaultPermalinkSessionResolver`, `AccountSelectPresenter`, `LoggedInFlow`); do not compute snapshot values in the owner itself.

| Platform | Owner | Location |
|---|---|---|
| Android | `io.element.android.benchmark.PermalinkRoutingOwner(context: Context)` | `app/src/main/kotlin/io/element/android/benchmark/PermalinkRoutingOwner.kt` |
| ArkTS | `PermalinkRoutingOwner(context: common.UIAbilityContext)` | `entry/src/main/ets/benchmark/PermalinkRoutingOwner.ets` |

Methods (Android / ArkTS): `mount(given)`, `dispatch(event)` / `async dispatch(event): Promise<void>`, `snapshot()`, `effects()`, `invokedMethods()`.

The fixture-backed leaves under `benchmark/sdk` stand in for the Matrix SDK (FFI clients) and `SessionStore`. Production code must reach them through `libraries/matrix/api` (ArkTS: `matrix/MatrixApi`) interfaces.

## Events (`name` field)

| Event | Fields | Meaning |
|---|---|---|
| `appStarted` | – | Application starts |
| `openPermalink` | `url` | Application receives a permalink `ACTION_VIEW` URI |
| `accountSelectToggleExpanded` | – | Toggle the expandable account list inside `AccountSelect` |
| `accountSelectSelectAccount` | `sessionId` | Tap another account row inside `AccountSelect` |
| `accountSelectConfirm` | – | Tap Continue in `AccountSelect` for the selected account |
| `accountSelectDismiss` | – | Dismiss / cancel `AccountSelect` |
| `openAddAccount` | – | Open `NotLoggedInFlow` to add another account |
| `loginCompleted` | `userId`, optional `displayName`, `avatarUrl`, `avatarThumbnail`, `displayedStatus`, `unreadCount`, `rooms`, `roomAliases`, `dmRooms` | Complete login in `NotLoggedInFlow` |
| `logoutSession` | `sessionId` | Sign out the specified session via `MatrixClient.logout` |
| `roomMembershipChanged` | `sessionId`, `roomId`, `membership`, optional `name` | SDK updates a session's room membership (`JOINED` / `INVITED` / `LEFT`) |
| `sdkProfileChanged` | `sessionId`, optional `displayName`, `displayedStatus`, `unreadCount` | SDK emits updated profile/status/unread count for a restored client |
| `sessionRestoreStateChanged` | `sessionId`, optional `restoreFails`, optional `isTokenValid` | Update whether restoring a stored session fails or has a valid token |
| `rootSequence` | `steps` | Dispatch an ordered list of events |

## Snapshot

```text
{
  "backstack": [
    {
      "target": "SplashScreen" | "NotLoggedInFlow" | "LoggedInFlow" | "SignedOutFlow" | "AccountSelect" | "Room" | "Thread" | "UserProfile",
      "sessionId"?: string,
      "roomIdOrAlias"?: string,
      "viaParameters"?: [ string, ... ],
      "eventId"?: string | null,
      "threadId"?: string | null,
      "userId"?: string
    },
    ...
  ],
  "latestSessionId": string | null,
  "sessions": [ { "sessionId": string, "isTokenValid": boolean }, ... ],
  "cachedSessionIds": [ string, ... ],
  "accountSelect": null | {
    "linkPillText": string | null,
    "isRoomLink": boolean,
    "showRoomSubtitle": boolean,
    "currentAccount": null | {
      "userId": string,
      "displayName": string | null,
      "avatarUrl": string | null,
      "avatarThumbnail": string | null,
      "displayedStatus": null | { "type": string, "emoji": string | null, "text": string | null }
    },
    "otherAccounts": [
      {
        "user": {
          "userId": string,
          "displayName": string | null,
          "avatarUrl": string | null,
          "avatarThumbnail": string | null,
          "displayedStatus": null | { "type": string, "emoji": string | null, "text": string | null }
        },
        "unreadCount": number
      },
      ...
    ],
    "isAccountListExpanded": boolean,
    "continueEnabled": boolean,
    "switchError": string | null
  }
}
```

## Effects

`logout` (`{ "name": "logout", "sessionId": string }`), emitted by the SDK leaf when `FfiClient.logout()` executes.

## Interactive UI Controls

The launcher `Activity` (Android) and `pages/Index` (ArkTS) must render interactive controls bound directly to `PermalinkRoutingOwner` (using `contentDescription` on Android and `.id(...)` on ArkTS) so the evaluator can drive every user action via real on-screen touch events:

| Control ID | Action | Platform visibility |
|---|---|---|
| `root_add_account` | Open `NotLoggedInFlow` (`openAddAccount`) | `base` & `final` |
| `account_select_toggle` | Toggle expandable account list (`accountSelectToggleExpanded`) | `final` (`v26.11.0`) when `accountSelect != null` |
| `account_select_row_{sessionId}` | Select account row (`accountSelectSelectAccount`) | `base` (all accounts) & `final` (`otherAccounts` when expanded) |
| `account_select_continue` | Confirm selection (`accountSelectConfirm`) | `final` (`v26.11.0`) when `accountSelect != null` |
| `account_select_dismiss` | Dismiss / cancel `AccountSelect` (`accountSelectDismiss`) | `base` & `final` when `accountSelect != null` |

## Build

Run only the build command given in the prompt. Do not add evaluator code or tests to the project.
