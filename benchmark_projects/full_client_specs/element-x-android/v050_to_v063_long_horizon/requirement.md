# Element X Product Specification: Identity Lifecycle, Pinned Messages & Account Deactivation (`v0.5.0 -> v0.6.3`)

## Product Context

Over the `v0.5.0 -> v0.6.3` product cycle, Element X introduces three tightly coupled user-facing capabilities on top of the existing Matrix client architecture. All features must share consistent navigation, concurrency safety, disk-backed user preferences, error recovery, and session lifecycle cleanup across the full application.

---

## 1. Cryptographic Identity Reset (Security)

When an active session cannot be verified against an existing device or recovery backup, users in Security settings need a safe way to reset their cryptographic identity:
- Initiating a reset must guard against accidental triggers with an explicit confirmation prompt, and dismissing or canceling at any stage must cleanly abort any pending reset handle without leaving stale credentials or partially mutated state.
- Depending on server capabilities, confirming a reset proceeds either through in-app password re-authentication or browser-based OIDC approval, followed by post-reset verification polling until the session becomes verified.
- Handle acquisition errors, wrong passwords, or canceling while an OIDC verification wait is active must recover cleanly without leaving the UI locked or allowing stale polling callbacks to overwrite the cancelled state.

---

## 2. Room Pinned Messages (Timeline & Room Details)

Authorized room members should be able to pin, inspect, navigate, forward, and manage pinned messages in encrypted and unencrypted rooms:
- Rooms with pinned messages display a live preview banner in the conversation view and allow opening the dedicated pinned collection from both the conversation banner and Room details. Feature availability and debug event-source inspection preferences should persist across cold restarts.
- Opening the pinned collection creates a scoped pinned timeline that cleanly distinguishes loading, empty, populated (preserving server order without duplicate items across pagination), and load-failure states with retry recovery.
- Selecting a pinned item jumps to that event in the room timeline—loading a focused historical timeline if the event is outside the live window, suppressing live tail auto-scroll and visible read-receipts while focused on history, and allowing a clean return to the live timeline.
- Message actions (pin, unpin, redact, forward, view source) must respect live server-authoritative permissions; if permissions are revoked while viewing, destructive actions disappear and rejected mutations preserve the item with recoverable feedback. Forwarding a pinned message to multiple chats must handle partial failures by retaining only the failed targets for retry without resending to chats that already succeeded.
- Switching rooms while pinned requests are in flight must discard stale responses from the previous room, and redacted/unavailable events must render safely without crashing.

---

## 3. Account Deactivation (Settings)

Eligible users can permanently deactivate their account from Settings:
- Entry visibility is governed by server/client capability, and submission requires a non-empty password plus an explicit confirmation step, with an optional toggle to erase user message history.
- Network or password failures must preserve the user's entered form state and allow direct retry without repeating the confirmation modal; closing or backing out resets all form and confirmation state.
- Successful deactivation must wipe the signed-in session, encryption/identity-reset state, and all room/pinned caches and preferences so subsequent logins start completely clean.

---

## Engineering & Reliability Expectations

- Guard all async user actions against double-submit / in-flight reentrancy and stale room/session callbacks.
- Keep server state authoritative; never add test-only switches, probe APIs, or hardcoded stub responses.
- Preserve all unrelated Element X features (sync, media, reactions, read receipts, verification, members, pushers, and migration bench).
