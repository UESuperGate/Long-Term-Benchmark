# telegram-android Product Specification: Forum Topics, Per-Chat Cache Exceptions, Global Auto-Delete & Priority Billing/Ringtones (`release-8.6.0_2587 -> release-9.3.0_3021`)

## Product Context

Over the `release-8.6.0_2587 -> release-9.3.0_3021` release cycle of Telegram, four interconnected product subsystems are introduced across messaging, storage/media, protocol handling, and UI navigation. Implement all capabilities cleanly in the full client codebase without test switches or stub shortcuts.

---

## 1. Forum Topics Lifecycle & Navigation

Support forum-enabled supergroups with topic creation, pinning, closing, topic search/sharing, and isolated per-topic unread counters.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 2. Per-Chat Cache Size & Exceptions Management

Provide per-chat cache breakdown charts, media-type storage inspection, and configurable per-chat auto-clean exceptions.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 3. Global Auto-Delete Timer & Notification Facade

Configure global auto-delete timers for new chats and unify notification settings updates across accounts and topics.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 4. In-App Billing, Custom Ringtones & Priority File Loader

Support Premium billing flows, custom notification ringtone upload/storage, and priority file-loading queues.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## Engineering & Reliability Expectations

- **Cross-Module Consistency**: Context switches (chat, topic, account, or mini-app) must invalidate stale callbacks and keep navigation backstacks isolated.
- **Concurrency & Reentrancy**: Guard async network/storage mutations against double-submit and discard stale responses after navigation or cancellation.
- **Full-Client Preservation**: Keep all unrelated Telegram messaging, VoIP, secret chats, and media pipelines working cleanly.
