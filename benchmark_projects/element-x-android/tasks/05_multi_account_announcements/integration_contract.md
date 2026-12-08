# Integration contract: application root owner

The benchmark observes the app only through the application root owner in the base project. Keep its class name, location, constructor and method signatures. Extend its event handling and snapshot as described here by wiring them to the production classes (`RootFlow`, `DefaultAnnouncementService`, `DefaultAnnouncementStore`, `HomePresenter`, `RoomListPresenter`, `PreferencesRootPresenter`, `LogoutPresenter`, `ChooseSelfVerificationModePresenter`, `NotLoggedInFlow`); do not compute snapshot values in the owner itself.

| Platform | Owner | Location |
|---|---|---|
| Android | `io.element.android.benchmark.AppRootOwner(context: Context)` | `app/src/main/kotlin/io/element/android/benchmark/AppRootOwner.kt` |
| ArkTS | `AppRootOwner(context: common.UIAbilityContext)` | `entry/src/main/ets/benchmark/AppRootOwner.ets` |

Methods (Android / ArkTS): `mount(given)`, `dispatch(event)` / `async dispatch(event): Promise<void>`, `snapshot()`, `effects()`, `invokedMethods()`.

The fixture-backed leaves under `benchmark/sdk` stand in for the Matrix SDK (FFI clients), `SessionStore`, `FeatureFlagService`, `AppPreferencesStore`, and `AnnouncementStore` preferences backing. Production code must reach them through `libraries/matrix/api` (ArkTS: `matrix/MatrixApi`) interfaces.

## Events (`name` field)

| Event | Fields | Meaning |
|---|---|---|
| `appStarted` | – | Application starts |
| `homeDismissMultiAccountAnnouncement` | – | User dismisses the multi-account announcement bottom sheet |
| `homeClickAddAccountFromAnnouncement` | – | User taps Add account on the multi-account announcement sheet |
| `homeDismissSwipeAvatarBanner` | – | User dismisses the swipe avatar room list banner |
| `homeSwipeAvatar` | `page` | Avatar pager settles on `page` (`0`, `1`, or `2`) |
| `roomListDismissBanner` | – | Dismiss active security banner (`SetUpRecovery` / `RecoveryKeyConfirmation`) |
| `roomListDismissFullScreenIntentBanner` | – | Dismiss full-screen intent permission banner |
| `roomListDismissBatteryOptimizationBanner` | – | Dismiss battery optimization banner |
| `roomListDismissNewNotificationSoundBanner` | – | Dismiss new notification sound banner |
| `openAddAccount` | – | Open `NotLoggedInFlow` to add an account |
| `loginCancel` | – | Tap back on `ConfirmAccountProvider` to cancel adding an account |
| `loginCompleted` | `userId`, `displayName`, optional `rooms`, `avatarUrl`, `avatarThumbnail`, `unreadCount`, `displayedStatus`, `recoveryState` | Complete login in `NotLoggedInFlow` |
| `openSettings` | – | Open Settings (`PreferencesRoot`) |
| `settingsToggleOtherAccountsExpanded` | – | Toggle other accounts section expanded state |
| `settingsSwitchToSession` | `sessionId` | Tap another account in Settings to switch to it |
| `settingsSignOutClick` | – | Tap Sign out in Settings |
| `logoutCancel` | – | Tap Cancel on the Logout screen |
| `logoutConfirm` | – | Confirm sign-out on the Logout screen |
| `openIdentityConfirmation` | – | Open `ChooseSelfVerificationMode` identity confirmation screen |
| `sessionRemoved` | `sessionId` | Remove a session from `SessionStore` |
| `sdkProfileChanged` | `sessionId`, optional `displayName`, `displayedStatus`, `unreadCount` | SDK emits updated profile/status/unread count for a restored client |
| `rootSequence` | `steps` | Dispatch an ordered list of events |

## Snapshot

```text
{
  "backstack": [ { "target": "SplashScreen" | "NotLoggedInFlow" | "LoggedInFlow" | "SignedOutFlow" | "Settings" | "Logout" | "IdentityConfirmation", "sessionId"?: string }, ... ],
  "latestSessionId": string | null,
  "sessions": [ { "sessionId": string, "isTokenValid": boolean }, ... ],
  "cachedSessionIds": [ string, ... ],
  "announcementsToShow": [ string, ... ],
  "announcementStatuses": { "<AnnouncementName>": "NeverShown" | "Show" | "Shown", ... },
  "home": null | {
    "showMultiAccountAnnouncement": boolean,
    "currentUserAndNeighbors": [ string, ... ],
    "totalUnreadCount": number
  },
  "roomList": null | {
    "contentType": "Empty" | "Rooms",
    "showSwipeAvatarBanner": boolean,
    "banner": null | "SetUpRecovery" | "RecoveryKeyConfirmation" | "FullScreenIntentPermission" | "BatteryOptimization" | "NewNotificationSound" | "SwipeAvatar"
  },
  "preferences": null | {
    "isMultiAccountEnabled": boolean,
    "isOtherAccountsSectionExpanded": boolean,
    "otherSessions": [ { "userId": string, "displayName": string | null, "avatarThumbnail": string | null, "displayedStatus": object | null, "unreadCount": number }, ... ]
  },
  "logout": null | {
    "currentUser": null | { "userId": string, "displayName": string | null, "avatarUrl": string | null },
    "isLastDevice": boolean
  },
  "identityConfirmation": null | {
    "currentUser": null | { "userId": string, "displayName": string | null, "avatarUrl": string | null }
  }
}
```

## Effects

`logout` (`{ "name": "logout", "sessionId": string }`), emitted by the SDK leaf when `FfiClient.logout()` executes.

## Build

Run only the build command given in the prompt. Do not add evaluator code or tests to the project.
