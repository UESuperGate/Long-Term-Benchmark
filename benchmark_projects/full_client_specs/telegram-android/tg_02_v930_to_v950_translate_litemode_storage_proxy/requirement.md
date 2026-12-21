# telegram-android Product Specification: Real-Time Chat Translation, Lite Mode, Save-to-Gallery 2.0 & Proxy Rotation (`release-9.3.0_3021 -> release-9.5.0_3195`)

## Product Context

Over the `release-9.3.0_3021 -> release-9.5.0_3195` release cycle of Telegram, four interconnected product subsystems are introduced across messaging, storage/media, protocol handling, and UI navigation. Implement all capabilities cleanly in the full client codebase without test switches or stub shortcuts.

---

## 1. Real-Time Chat & Message Translation

Translate incoming chat timelines in real time with language exclusions, translate-bar toggle, and metadata caching.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 2. Power-Saving Lite Mode & Animation Throttling

Provide granular Lite Mode toggles and battery-threshold automation to disable heavy stickers, chat animations, and autoplay.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 3. Save-to-Gallery Exceptions & Data Usage 2.0

Support per-source Save-to-Gallery rules, redesigned network usage breakdown, and auto-delete media tasks.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 4. Proxy Rotation, Auth Tokens & Backup Agent

Support automatic proxy rotation on stall/disconnect, auth token persistence, and secure backup handling.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## Engineering & Reliability Expectations

- **Cross-Module Consistency**: Context switches (chat, topic, account, or mini-app) must invalidate stale callbacks and keep navigation backstacks isolated.
- **Concurrency & Reentrancy**: Guard async network/storage mutations against double-submit and discard stale responses after navigation or cancellation.
- **Full-Client Preservation**: Keep all unrelated Telegram messaging, VoIP, secret chats, and media pipelines working cleanly.
