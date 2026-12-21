# element-x-android Product Specification: Media Upload Quality, Threaded Conversations & Spaces Hierarchy Lifecycle (`v25.08.2 -> v25.10.0`)

## Product Context

Over the `v25.08.2 -> v25.10.0` release span, `element-x-android` introduces multiple interconnected user-facing capabilities on top of the full client architecture. All capabilities must integrate cleanly across navigation, persistent storage, permissions, error recovery, and active session/context switching.

---

## 1. Media Upload Quality Selection

Choose standard vs. original-quality media uploads, persist user preference across restarts, and apply compression policies consistently.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 2. Threaded Conversations

Open thread timelines from root events, send thread replies without polluting main-room tail ordering, and synchronize thread summary counters.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 3. Spaces Hierarchy & Navigation

Browse joined spaces, filter room lists by active space, join/leave child rooms, and preserve active space selection across navigation.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## Engineering & Reliability Expectations

- **Cross-Module Consistency**: Switching active rooms/sites/accounts or logging out must invalidate in-flight callbacks and clean up scoped caches/preferences.
- **Concurrency & Reentrancy**: Guard async user actions against double-submission and discard stale responses from superseded navigation contexts.
- **No Test Scaffolding**: Keep server/SDK state authoritative; never add test-only switches, probe hooks, or hardcoded stub responses.
- **Full-Client Preservation**: Preserve all unrelated features across the full client repository.
