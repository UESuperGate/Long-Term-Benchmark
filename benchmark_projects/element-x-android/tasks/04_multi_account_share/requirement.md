# Share to any signed-in account

Element X Android `v26.09.4` → `v26.10.1`.

The app can hold several accounts (sessions). Today, content shared from another app can only be sent with
the account currently displayed, the share screen lives inside that account's flow, and only that account
is restored. This release lets the user pick which account to share with, makes the share flow survive
account changes, and fixes session handling when several accounts are restored.

## Sessions

- At startup the app displays the latest session as before, and additionally restores **every stored
  session whose token is valid**, so that all accounts are ready to use.
- When the homeserver rejects the access token of one restored client, only **that client's** session is
  marked as having an invalid token. If it is the displayed session, the signed out screen is shown for it.
  Other accounts are unaffected.

## Incoming share at the application root

- An incoming share is displayed on top of the current screen of the application, for the current session.
- If the root changes while the share is displayed (for instance the displayed account is signed out),
  the share stays displayed on top of the new root, so the user can finish sharing with another account.
- When the share completes, the app switches to the account used to share (making it the latest session)
  if it is not the displayed one. If the content was shared to exactly one room, that room is opened.
- Cancelling the share removes the share screen.

## Choosing the account in the room picker

- The share room picker starts on the current account and lists every other stored account. The account
  switch is only shown when sharing and when there is at least one other account. It can be expanded and
  collapsed.
- Selecting another account clears the rooms picked so far, keeps the search query (applied to the new
  account's rooms) and collapses the account list.
- The picker loads the rooms of the selected account from its client, restoring the session if needed.
  If the selected account's token is invalid (including when it becomes invalid while the picker is open),
  or its session cannot be restored, the picker shows an error instead of rooms and the picked rooms are
  cleared. Sessions with an invalid token are never restored.
- Only joined rooms that are not spaces are offered.
- Content cannot be shared with an **unverified** other account: selecting one selects it like any other
  account and also opens that account's session verification on top of the share. When verification is
  done, the user returns to the share, which continues with that account. If the account's session is
  removed (for instance signed out elsewhere) while its verification is displayed, the verification is
  closed; the account stays selected, and since its session can no longer be restored the picker shows the
  error.
- Removed sessions are dropped from the app's in-memory clients.

## Sending

- Confirming sends the text to every picked room with the selected account's client. The share fails if
  any room fails; the share screen stays displayed and the displayed account does not change.

## Out of scope

Sharing media, forwarding from the timeline, incoming verification requests, account settings and
unread counts of other accounts.

## Subtask Checkpoints

Each benchmark task is decomposed into independent functional subtasks (`checkpoints`). A checkpoint is marked passed only when every scenario assigned to that subtask succeeds without regressions:

1. **`cp1_session_restore_and_auth_errors` — Multi-session restore & isolated auth error handling**: Restore all valid sessions at startup, invalidate only the failing session on auth error, keep active share overlay on top, and drop removed sessions.
2. **`cp2_account_picker_and_switching` — Share account picker & switching resilience**: Expose account switcher when multiple sessions exist, reset rooms while keeping search query on switch, exclude spaces, and report account restore/auth errors.
3. **`cp3_session_verification_gate` — Target account verification gate & recovery**: Require verification before sharing to an unverified account and dismiss verification overlay if that session is removed.
4. **`cp4_cross_account_share_delivery` — Cross-account share delivery, cancellation & retry**: Deliver shares via current or switched account with expected navigation/account persistence, handle cancellation, and recover after share failure.
