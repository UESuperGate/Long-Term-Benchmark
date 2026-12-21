# element-x-android Product Specification: Room Address Resolution, User Verification, Moderation Reporting & Room Upgrade Navigation (`v25.02.0 -> v25.06.3`)

## Product Context

Over the `v25.02.0 -> v25.06.3` release span, `element-x-android` introduces multiple interconnected user-facing capabilities on top of the full client architecture. All capabilities must integrate cleanly across navigation, persistent storage, permissions, error recovery, and active session/context switching.

---

## 1. Join Room by Address

Resolve room aliases/IDs, knock or join with server routing, and recover from invalid or unreachable addresses.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 2. User Identity Verification

Initiate emoji/SAS or QR verification flows with room members, handle decline/cancel transitions, and reflect verified trust badges across room views.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 3. Room & Content Moderation Reporting

Submit room abuse reports with optional block-user action and reason validation, preserving draft state on transient failures.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 4. Room Tombstone & Upgrade Navigation

Detect tombstoned rooms, guide users to the successor room with clean backstack replacement, and preserve timeline context.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## Engineering & Reliability Expectations

- **Cross-Module Consistency**: Switching active rooms/sites/accounts or logging out must invalidate in-flight callbacks and clean up scoped caches/preferences.
- **Concurrency & Reentrancy**: Guard async user actions against double-submission and discard stale responses from superseded navigation contexts.
- **No Test Scaffolding**: Keep server/SDK state authoritative; never add test-only switches, probe hooks, or hardcoded stub responses.
- **Full-Client Preservation**: Preserve all unrelated features across the full client repository.
