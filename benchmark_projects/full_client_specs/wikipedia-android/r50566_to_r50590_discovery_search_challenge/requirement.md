# wikipedia-android Product Specification: Hybrid Search, Multi-Day Reading Challenge & Explore Feed Personalization (`r/50566-r-2026-02-04 -> r/50590-r-2026-05-28`)

## Product Context

Over the `r/50566-r-2026-02-04 -> r/50590-r-2026-05-28` release span, `wikipedia-android` introduces multiple interconnected user-facing capabilities on top of the full client architecture. All capabilities must integrate cleanly across navigation, persistent storage, permissions, error recovery, and active session/context switching.

---

## 1. Hybrid Full-Text & Semantic Search

Execute local+remote hybrid article search with language switching, debounced cancellation, and empty/error recovery.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 2. Multi-Day Reading Challenge

Opt into reading goals, track unique daily article completions without double-counting, and persist milestone badges across restarts.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 3. Explore Feed Cards & Customization

Render, reorder, hide, and refresh Explore feed cards while respecting language and personalization preferences.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## Engineering & Reliability Expectations

- **Cross-Module Consistency**: Switching active rooms/sites/accounts or logging out must invalidate in-flight callbacks and clean up scoped caches/preferences.
- **Concurrency & Reentrancy**: Guard async user actions against double-submission and discard stale responses from superseded navigation contexts.
- **No Test Scaffolding**: Keep server/SDK state authoritative; never add test-only switches, probe hooks, or hardcoded stub responses.
- **Full-Client Preservation**: Preserve all unrelated features across the full client repository.
