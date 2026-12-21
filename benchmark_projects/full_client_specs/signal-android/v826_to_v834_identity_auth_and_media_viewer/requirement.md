# signal-android Product Specification: Numberless Registration, Passkey 2FA Lifecycle & Paged Media Viewer (`v8.26.4 -> v8.34.0`)

## Product Context

Over the `v8.26.4 -> v8.34.0` release span, `signal-android` introduces multiple interconnected user-facing capabilities on top of the full client architecture. All capabilities must integrate cleanly across navigation, persistent storage, permissions, error recovery, and active session/context switching.

---

## 1. Username / Numberless Onboarding & Recovery

Register and discover contacts via username/privacy-preserving flows without exposing phone numbers.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 2. Passkey & 2FA Lifecycle

Enroll, verify, rotate, and revoke passkey/2FA credentials with server challenge validation and lockout recovery.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 3. Paged Media Viewer

Swipe across conversation media items, zoom/inspect metadata, delete/save items, and keep index synchronized on live deletions.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## Engineering & Reliability Expectations

- **Cross-Module Consistency**: Switching active rooms/sites/accounts or logging out must invalidate in-flight callbacks and clean up scoped caches/preferences.
- **Concurrency & Reentrancy**: Guard async user actions against double-submission and discard stale responses from superseded navigation contexts.
- **No Test Scaffolding**: Keep server/SDK state authoritative; never add test-only switches, probe hooks, or hardcoded stub responses.
- **Full-Client Preservation**: Preserve all unrelated features across the full client repository.
