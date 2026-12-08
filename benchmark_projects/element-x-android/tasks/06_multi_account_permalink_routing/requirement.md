# Multi-account permalink session resolution and account selection

Element X Android `v26.10.1` → `v26.11.0`.

When multiple accounts are signed in, opening a Matrix permalink (`matrix.to`, `app.element.io`, `matrix:` links to rooms, messages, threads, or users) should automatically route to an account that has already joined the target room or a direct message room with the target user, and only ask the user to choose an account when none of the accounts has joined yet. The account selection screen should display the permalink as a pill, explain why selection is needed for room links, let the user preview and switch between accounts with live status and avatar details before confirming, and handle cancellation, errors, malformed links, and sequential intents cleanly.

## Permalink session resolution (`RootFlow` and `PermalinkSessionResolver`)

- When `sessionIds` is empty (0 sessions), opening a permalink switches to `NotLoggedInFlow`.
- `FallbackLink` (malformed or unsupported URIs) and `RoomEmailInviteLink` links are ignored for permalink routing: if `AccountSelect` or an existing destination is open, it stays undisturbed.
- When `sessions.size == 1`, `RootFlow` routes directly to the single session and attaches the room/thread/user destination without opening `AccountSelect`.
- When `sessions.size > 1`, `RootFlow` delegates to `PermalinkSessionResolver` with all stored session IDs ordered from most recently used to least recently used:
  - **Room / message / thread links (`PermalinkData.RoomLink`)**: restore available clients (skipping sessions that fail to restore). For a room alias (`#alias:server`), resolve the alias across restored clients in MRU order. Return the first restored client whose `hasJoined(roomId)` (`getRoomInfo(roomId)` with `CurrentUserMembership.JOINED`) is true. Errors from `getRoomInfo` or `resolveRoomAlias` are treated as not resolved/not joined rather than crashing.
  - **User links (`PermalinkData.UserLink`)**: restore available clients (skipping failures) and return the first client where `findDM(userId)` yields a room ID `dmRoomId` and `hasJoined(dmRoomId)` is true (`INVITED` and `LEFT` DMs do not qualify). Errors from `findDM` are absorbed per client.
  - If a session ID is resolved, `RootFlow` attaches that session (switching `latestSessionId` if needed) and attaches the permalink target (`Room`, optional `Thread`, or `UserProfile`), preserving `viaParameters`, `eventId`, and `threadId`.
  - If `resolveSessionId` returns `null`, `RootFlow` attaches `latestSessionId` and opens `AccountSelect` with `permalinkData` on top of the backstack.
- If a new permalink intent arrives while `AccountSelect` is already open:
  - If the new permalink resolves directly to a session, the pending `AccountSelect` is cleared/replaced and the new destination opens directly.
  - If the new permalink also requires `AccountSelect`, the pending `AccountSelect` entry is replaced in place rather than stacking duplicate sheets.

## Account selection screen (`AccountSelect`)

- `AccountSelect` receives `permalinkData` and derives:
  - `linkPillText` via `PermalinkData.toPillText()`:
    - Room link without `eventId` or `threadId`: `roomIdOrAlias.identifier` (`!roomId:server` or `#alias:server`).
    - Room link with `eventId` or `threadId`: `"💬 > ${roomIdOrAlias.identifier}"`.
    - User link: `userId.value` (`@user:server`).
    - `FallbackLink` or `RoomEmailInviteLink`: `null`.
  - `isRoomLink`: `true` for `PermalinkData.RoomLink`, `false` otherwise. Only room links display the room explanation subtitle (`showRoomSubtitle`).
- `AccountSelectPresenter` keeps a local `currentSessionId` initialized to the current latest session. Selecting another account in the list updates only the screen's `currentAccount` and `otherAccounts` without collapsing `isAccountListExpanded` (initially `true`) and without changing the application's `latestSessionId`.
- `AccountSelectPresenter` snapshots stored sessions so selection does not re-order them, preserves stored `displayName`, `avatarUrl`, and `avatarThumbnail`, observes live `displayedStatus` and `rawStatus` from in-memory clients via `MatrixClientProvider.getOrNull`, sets `unreadCount = 0` on `OtherAccount` rows, and supports toggling `isAccountListExpanded`.

## Confirmation, switching, cancellation, and failure recovery

- Confirming `AccountSelect` with the currently active session pops `AccountSelect` and attaches the permalink target in that session.
- Confirming with an inactive session verifies restoration via `MatrixSessionCache.getOrRestore(sessionId)` before switching:
  - If restoration succeeds, any switch error is cleared, the root switches to the selected session (dismissing `AccountSelect` without premature collapse/flicker), `latestSessionId` updates, and the permalink destination opens.
  - If restoration fails, `AccountSelect` stays open with `switchError` set and `latestSessionId` unchanged, allowing the user to select another account or retry after recovery.
- Dismissing `AccountSelect` pops it without changing `latestSessionId` or opening the permalink.

## Subtask Checkpoints

Each benchmark task is decomposed into independent functional subtasks (`checkpoints`). A checkpoint is marked passed only when every scenario assigned to that subtask succeeds without regressions:

1. **`cp1_permalink_session_resolution` — Permalink session resolution across accounts**: Resolve room (`!roomId`, `#alias:server`, `via` params) and user (`@user:server`) permalinks across 0, 1, or multiple signed-in sessions directly to the single or most-recently-used joined session.
2. **`cp2_account_selection_sheet_and_pill` — Account selection sheet, permalink pill, and account rows**: Open `AccountSelect` when no account has joined the room or user DM, format `PermalinkDataPillText` for room/message/thread/user links, gate the room explanation banner, and render user status, unread indicator, and avatar.
3. **`cp3_session_switch_and_target_routing` — Account selection, session switching, and target routing**: Preview another account without prematurely collapsing the sheet or changing app session, confirm with active or switched account, complete session switch, route to room/thread/user target, and dismiss `AccountSelect`.
4. **`cp4_cancellation_errors_and_malformed_links` — Cancellation, malformed links, and lookup/switch recovery**: Dismiss `AccountSelect` without switching session, ignore malformed/unsupported `matrix.to` URIs, fall back to manual selection on `hasJoined`/DM lookup errors, and recover/retry after session-switch restoration failure.
5. **`cp5_multi_intent_session_lifecycle` — Multi-intent routing across membership and session lifecycle**: Handle sequential permalink intents across room join/leave membership updates, account sign-out shrinking sessions to 1, and pending permalink replacement.
