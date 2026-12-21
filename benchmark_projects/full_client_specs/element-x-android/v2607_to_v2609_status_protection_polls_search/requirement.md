# element-x-android Product Specification: User Status Presence, Timeline Protection, Multi-Select Polls & Recent Search History (`v26.07.0 -> v26.09.3`)

## Product Context

Over the `v26.07.0 -> v26.09.3` release span, `element-x-android` introduces multiple interconnected user-facing capabilities on top of the full client architecture. All capabilities must integrate cleanly across navigation, persistent storage, permissions, error recovery, and active session/context switching.

---

## 1. User Status & Presence

Set, clear, and expire custom user status messages gated by server capability and synced across sessions.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 2. Timeline Protection & Rich Events

Mask or gate unverified/rich timeline events per protection policy, supporting safe reveal/collapse and crash-free malformed event handling.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 3. Multi-Select Polls

Create, vote on, update, and end multi-selection polls with live tally aggregation and end-poll permission checks.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 4. Recent Search History

Record, deduplicate, reorder, delete, and cold-restart persist recent room/message search queries.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## Engineering & Reliability Expectations

- **Cross-Module Consistency**: Switching active rooms/sites/accounts or logging out must invalidate in-flight callbacks and clean up scoped caches/preferences.
- **Concurrency & Reentrancy**: Guard async user actions against double-submission and discard stale responses from superseded navigation contexts.
- **No Test Scaffolding**: Keep server/SDK state authoritative; never add test-only switches, probe hooks, or hardcoded stub responses.
- **Full-Client Preservation**: Preserve all unrelated features across the full client repository.
