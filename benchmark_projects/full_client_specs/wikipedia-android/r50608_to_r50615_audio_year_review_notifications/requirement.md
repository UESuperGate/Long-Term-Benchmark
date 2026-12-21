# wikipedia-android Product Specification: Home Read-Aloud Player, Year in Review & Notification Experiment (`beta/50608-beta-2026-09-15 -> beta/50615-beta-2026-10-29`)

## Product Context

Over the `beta/50608-beta-2026-09-15 -> beta/50615-beta-2026-10-29` release span, `wikipedia-android` introduces multiple interconnected user-facing capabilities on top of the full client architecture. All capabilities must integrate cleanly across navigation, persistent storage, permissions, error recovery, and active session/context switching.

---

## 1. Home Read-Aloud Audio Player

Play, pause, seek, adjust speed, and manage queue state for article read-aloud playback across navigation.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 2. Personalized Year in Review

Compute and display multi-slide reading/editing highlights, handle unauthenticated vs. authenticated states, and persist dismissal.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 3. Notification Experiment & Preferences

Enroll/opt-out of notification experiment cohorts, persist channel settings, and suppress prompts after explicit opt-out.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## Engineering & Reliability Expectations

- **Cross-Module Consistency**: Switching active rooms/sites/accounts or logging out must invalidate in-flight callbacks and clean up scoped caches/preferences.
- **Concurrency & Reentrancy**: Guard async user actions against double-submission and discard stale responses from superseded navigation contexts.
- **No Test Scaffolding**: Keep server/SDK state authoritative; never add test-only switches, probe hooks, or hardcoded stub responses.
- **Full-Client Preservation**: Preserve all unrelated features across the full client repository.
