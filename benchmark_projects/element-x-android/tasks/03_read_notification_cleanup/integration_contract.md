# Integration contract: logged in session page owner

The benchmark observes the app only through the logged in session page owner that already exists in
the base project. Keep its class name, location, constructor and method signatures. Extend its wiring
and snapshot as described here, by connecting them to the real production classes (flow, event
processor, home presenter, notification drawer manager); do not compute snapshot values in the owner.

| Platform | Owner | Location |
|---|---|---|
| Android | `io.element.android.benchmark.LoggedInSessionOwner(context: Context)` | `app/src/main/kotlin/io/element/android/benchmark/LoggedInSessionOwner.kt` |
| ArkTS | `LoggedInSessionOwner(context: common.UIAbilityContext)` | `entry/src/main/ets/benchmark/LoggedInSessionOwner.ets` |

Methods (Android / ArkTS): `mount(given)` builds the session from a fixture with the fixture fields listed here (see the example scenarios in `public_transitions.json`) (`sessionId`, `rooms` with unread counts, `notifications` displayed in the
shade, `totalUnreadCount` — a number, or a string when it cannot be read — and
`clientRestoreFailures`, the number of upcoming failed session restorations); `dispatch(event)` /
`async dispatch(event): Promise<void>`; `snapshot()`; `effects()`; `invokedMethods()`.

The fixture-backed leaves under `benchmark/sdk` stand in for the Matrix SDK and the system
notification manager. Do not change them. Production code must reach them through the
`libraries/matrix/api` and `libraries/push` (ArkTS: `matrix/MatrixApi`, `push/Notifications`) interfaces.

## Events (`name` field)

| Event | Fields | Meaning |
|---|---|---|
| `flowCreated` | – | The logged in flow node is created |
| `flowDestroyed` | – | The logged in flow node is destroyed |
| `syncResponse` | optional `rooms` (room info updates), optional `totalUnreadCount` | The SDK applied a sync response, then emits a sync heartbeat |
| `roomListStateChanged` | `state` | The SDK room list service state changed |
| `membershipChanged` | `roomId`, `isSpace`, `isUserInRoom`, `change` | The SDK reports a membership change of the current user |
| `openRoom` | `roomId` | The user navigated to a room |
| `openThread` | `roomId`, `threadId` | The user navigated to a thread |

## Snapshot

```text
{
  "activeNotifications": [ { "kind": "message" | "summary" | "fallback" | "event" | "invite", "tag": string | null }, ... ],
  "home": {
    "hasNetworkConnection": boolean,
    "totalUnreadCount": number,
    "chatsCounter": number | null        // the counter on the Chats navigation item, null when hidden
  }
}
```

## Effects

The effect log is written by the existing leaves only: `cancelNotification` (fields `kind`, `tag`;
logged when a displayed notification is removed) and `snackbar` (field `message`).

## Build

Run only the build command given in the prompt. The evaluator builds and runs its own instrumentation
separately; do not add tests, probes or evaluator code to the project.
