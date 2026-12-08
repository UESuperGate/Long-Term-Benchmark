# Multi-account announcements, switcher, and account management

Element X Android `v26.09.4` → `v26.10.1`.

With multi-account support available, users need clear onboarding announcements, smooth account switching from both Home and Settings, live visibility into their other signed-in accounts, and account-aware sign-out and verification screens. This release introduces the multi-account announcement bottom sheet and swipe-avatar room list banner, routes account switching through the root flow, enriches Settings with other accounts' live status and unread counts, and ensures sign-out and verification clearly display which account is targeted.

## Announcements and onboarding

- `Announcement` gains `MultiAccount` and `SwipeAvatarToSwitchAccount`, both defaulting to `NeverShown` in `DefaultAnnouncementStore` (which means pending in `DefaultAnnouncementService.announcementsToShowFlow()` until dismissed with `Shown`).
- In `HomePresenter`, the multi-account announcement sheet (`showMultiAccountAnnouncement`) is shown only when `FeatureFlags.MultiAccount` is enabled, `sessions.size == 1`, and `Announcement.MultiAccount` is in `announcementsToShow`.
- Whenever `sessions.size > 1` while `Announcement.MultiAccount` is pending, `HomePresenter` automatically dismisses `Announcement.MultiAccount` (`Shown`), so it stays dismissed even if extra accounts are later removed.
- Dismissing the sheet or tapping **Add account** from the sheet marks `Announcement.MultiAccount` as `Shown`; tapping **Add account** also opens `NotLoggedInFlow`.
- Entering `NotLoggedInFlow` (either at first launch or when adding another account) marks `Announcement.MultiAccount` as `Shown` if `FeatureFlags.MultiAccount` is enabled; if the flag is disabled, `MultiAccount` remains `NeverShown`.
- `ConfirmAccountProvider` supports navigating back out of adding an account (`loginCancel`) back to `LoggedInFlow`.

## Swipe avatar banner and Home account switcher

- In `RoomListPresenter`, `showSwipeAvatarBanner` is `true` when `sessions.size >= 2` and `Announcement.SwipeAvatarToSwitchAccount` is pending.
- `RoomListBanner` priority (highest to lowest) on non-empty room lists is:
  `SetUpRecovery` / `RecoveryKeyConfirmation` > `FullScreenIntentPermission` > `BatteryOptimization` > `NewNotificationSound` > `SwipeAvatar`.
  When the room list is empty, only security banners are rendered (never `SwipeAvatar`).
- Dismissing the swipe banner marks `Announcement.SwipeAvatarToSwitchAccount` as `Shown`.
- In `HomeTopBar`, `CurrentUserWithNeighborsBuilder` exposes a single user when 1 session exists, or a 3-element cyclic `[prev, current, next]` window when 2 or more sessions exist. Settling the avatar pager on `page == 1` (the current account) is filtered out and does nothing; settling on `page == 0` or `page == 2` dismisses `Announcement.SwipeAvatarToSwitchAccount` and switches via `RootFlow.navigateToSession(sessionId)`.

## Root-level account switching and Settings

- Account switching from both Home and Settings is handled by `RootFlow.navigateToSession(sessionId)` rather than inside presenters. Switching from Settings does not dismiss `Announcement.SwipeAvatarToSwitchAccount`.
- In `PreferencesRootPresenter`, `otherSessions` maps each other stored session to `OtherAccount(user, unreadCount)`:
  - Stored `displayName`, `avatarUrl`, and `avatarThumbnail` are preserved from `SessionData`.
  - If `MatrixClientProvider.getOrNull(sessionId)` returns a restored client, `user` updates `displayedStatus` and `rawStatus` from the client's live `userProfile` (without overwriting stored `displayName` or `avatarThumbnail`), and `unreadCount` reflects `client.totalUnreadCount()`.
  - If no client is available (e.g. restoration failed or invalid token), `displayedStatus` is `null` and `unreadCount` is `0`.

## Sign-out and identity confirmation

- Direct sign-out from Home and Settings is removed: tapping Sign out in Settings always opens the `Logout` screen inside `LoggedInFlow`, with `LogoutState.currentUser` populated from `matrixClient.userProfile` and a **Cancel** action that returns to Settings.
- Confirming logout calls `matrixClient.logout(userInitiated = true, ignoreSdkError = false)`, removing the session from the store and cache and switching to the next latest session (or `NotLoggedInFlow` if none remain).
- `ChooseSelfVerificationModeState` exposes `currentUser` from `matrixClient.userProfile` on the identity confirmation screen.

## Subtask Checkpoints

Each benchmark task is decomposed into independent functional subtasks (`checkpoints`). A checkpoint is marked passed only when every scenario assigned to that subtask succeeds without regressions:

1. **`cp1_release_announcement_lifecycle` — Multi-account release announcement & gating**: Gate release announcement by single-account state and flag, persist dismissal, auto-dismiss on second account, and open login flow on CTA.
2. **`cp2_login_and_onboarding_routing` — Add-account login entry & cancellation**: Handle login onboarding announcement flag interaction and clean cancellation back to Home without re-showing announcement.
3. **`cp3_room_list_and_swipe_banners` — Swipe avatar banner & RoomList banner priority**: Show swipe-avatar banner when multiple accounts exist, yield to higher-priority banners, hide on empty room list, and persist dismissal.
4. **`cp4_home_switcher_and_settings_accounts` — Home avatar swipe switcher & Settings account list**: Switch active sessions via Home avatar pager (including wrap/settle), render live status/unread/thumbnail for other accounts, and switch from Settings.
5. **`cp5_logout_and_verification_resilience` — Sign-out & identity confirmation across accounts**: Route Settings sign-out to confirmation screen, preserve session on cancel, switch remaining session on confirm, and show current user on identity confirm.
