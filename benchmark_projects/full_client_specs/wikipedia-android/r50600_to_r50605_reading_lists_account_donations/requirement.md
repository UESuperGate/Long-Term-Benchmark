# wikipedia-android Product Specification: Reading Lists Sync, Evergreen Account Lifecycle & Donation Reminder v3 (`r/50600-r-2026-07-28 -> r/50605-r-2026-09-08`)

## Product Context

Over the `r/50600-r-2026-07-28 -> r/50605-r-2026-09-08` release span, `wikipedia-android` introduces multiple interconnected user-facing capabilities on top of the full client architecture. All capabilities must integrate cleanly across navigation, persistent storage, permissions, error recovery, and active session/context switching.

---

## 1. Reading Lists & Offline Sync

Create, rename, merge, and offline-sync reading lists with conflict handling and article deduplication.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 2. Evergreen Account & Session Continuity

Manage persistent logged-in account state, token refresh, and clean logout cache clearing.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 3. Donation Reminder v3

Evaluate eligibility rules, present reminder prompts, record snooze/dismiss/donated states, and persist suppression across restarts.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## Engineering & Reliability Expectations

- **Cross-Module Consistency**: Switching active rooms/sites/accounts or logging out must invalidate in-flight callbacks and clean up scoped caches/preferences.
- **Concurrency & Reentrancy**: Guard async user actions against double-submission and discard stale responses from superseded navigation contexts.
- **No Test Scaffolding**: Keep server/SDK state authoritative; never add test-only switches, probe hooks, or hardcoded stub responses.
- **Full-Client Preservation**: Preserve all unrelated features across the full client repository.
