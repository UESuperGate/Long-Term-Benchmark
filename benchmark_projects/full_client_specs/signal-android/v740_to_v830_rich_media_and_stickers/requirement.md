# signal-android Product Specification: Sticker Pack Management, Media Editor, Media Keyboard & Voice Note Waveforms (`v7.40.2 -> v8.30.0`)

## Product Context

Over the `v7.40.2 -> v8.30.0` release span, `signal-android` introduces multiple interconnected user-facing capabilities on top of the full client architecture. All capabilities must integrate cleanly across navigation, persistent storage, permissions, error recovery, and active session/context switching.

---

## 1. Sticker Pack Lifecycle

Install, reorder, preview, and uninstall sticker packs with offline-safe local cache persistence.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 2. In-App Media Editor

Crop, rotate, annotate, and export edited images/videos while preserving undo history and discarding edits cleanly on cancel.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 3. Unified Media Keyboard

Switch between emoji, GIF, and sticker tabs with recent-item synchronization and search filtering.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## 4. Voice Note Recording & Waveforms

Record, visualize amplitude waveforms, seek, pause/resume, and send voice notes with lifecycle interruption recovery.
- Enforce server/capability gating, explicit confirmation on destructive or irreversible actions, and clean empty vs. error state separation with retry recovery.
- Ensure state changes reflect immediately in the UI and survive cold app restarts where persistence applies.

---

## Engineering & Reliability Expectations

- **Cross-Module Consistency**: Switching active rooms/sites/accounts or logging out must invalidate in-flight callbacks and clean up scoped caches/preferences.
- **Concurrency & Reentrancy**: Guard async user actions against double-submission and discard stale responses from superseded navigation contexts.
- **No Test Scaffolding**: Keep server/SDK state authoritative; never add test-only switches, probe hooks, or hardcoded stub responses.
- **Full-Client Preservation**: Preserve all unrelated features across the full client repository.
