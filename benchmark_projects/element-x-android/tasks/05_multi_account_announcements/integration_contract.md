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

## Interactive UI Controls

The launcher `Activity` (Android) and `pages/Index` (ArkTS) must render interactive controls bound directly to `AppRootOwner` (`contentDescription` + `tag` on Android and `.id(...)` on ArkTS) so the evaluator can drive every user action via real on-screen touch events:

| Control ID | Action | Platform visibility |
|---|---|---|
| `home_open_add_account` | Open `NotLoggedInFlow` (`openAddAccount`) | `base` & `final` when on Home (`LoggedInFlow`) |
| `home_open_settings` | Open Settings (`openSettings`) | `base` & `final` when on Home (`LoggedInFlow`) |
| `home_open_identity_confirmation` | Open identity confirmation (`openIdentityConfirmation`) | `base` & `final` when on Home (`LoggedInFlow`) |
| `home_avatar_page_{page}` | Settle avatar pager on `page` (`homeSwipeAvatar`) | `base` & `final` when on Home (`currentUserAndNeighbors` pages `0..N-1`) |
| `home_announcement_add_account` | Tap Add account CTA on announcement sheet (`homeClickAddAccountFromAnnouncement`) | `final` (`v26.10.1`) when `home.showMultiAccountAnnouncement == true` |
| `home_announcement_dismiss` | Dismiss multi-account announcement sheet (`homeDismissMultiAccountAnnouncement`) | `final` (`v26.10.1`) when `home.showMultiAccountAnnouncement == true` |
| `home_dismiss_swipe_avatar_banner` | Dismiss swipe avatar banner (`homeDismissSwipeAvatarBanner`) | `final` (`v26.10.1`) when `roomList.banner == "SwipeAvatar"` |
| `room_list_dismiss_banner` | Dismiss security banner (`roomListDismissBanner`) | `base` & `final` when `roomList.banner` is `"SetUpRecovery"` or `"RecoveryKeyConfirmation"` |
| `room_list_dismiss_full_screen_intent_banner` | Dismiss full-screen intent banner (`roomListDismissFullScreenIntentBanner`) | `base` & `final` when `roomList.banner == "FullScreenIntentPermission"` |
| `room_list_dismiss_battery_optimization_banner` | Dismiss battery optimization banner (`roomListDismissBatteryOptimizationBanner`) | `base` & `final` when `roomList.banner == "BatteryOptimization"` |
| `room_list_dismiss_new_notification_sound_banner` | Dismiss new notification sound banner (`roomListDismissNewNotificationSoundBanner`) | `base` & `final` when `roomList.banner == "NewNotificationSound"` |
| `login_cancel_btn` | Cancel adding account on `ConfirmAccountProvider` (`loginCancel`) | `final` (`v26.10.1`) when on `NotLoggedInFlow` |
| `settings_toggle_other_accounts` | Toggle other accounts section (`settingsToggleOtherAccountsExpanded`) | `base` & `final` on `Settings` when `isMultiAccountEnabled == true` |
| `settings_account_row_{sessionId}` | Switch to another account in Settings (`settingsSwitchToSession`) | `base` & `final` on `Settings` when `isMultiAccountEnabled && isOtherAccountsSectionExpanded` |
| `settings_sign_out_btn` | Tap Sign out in Settings (`settingsSignOutClick`) | `base` & `final` when on `Settings` |
| `logout_cancel_btn` | Cancel sign-out on Logout screen (`logoutCancel`) | `base` & `final` when on `Logout` |
| `logout_confirm_btn` | Confirm sign-out on Logout screen (`logoutConfirm`) | `base` & `final` when on `Logout` |

## Build

Run only the build command given in the prompt. Do not add evaluator code or tests to the project.
