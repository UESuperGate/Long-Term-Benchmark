# telegram-android Product Specification: Shareable Chat Folders, Archive Privacy, Custom Chat Wallpapers & Downloads (`release-9.5.0_3195 -> release-9.7.6_3721`)

## Product Context

Over the `release-9.5.0_3195 -> release-9.7.6_3721` release cycle of Telegram, four interconnected product subsystems are introduced across messaging, storage/media, protocol handling, and UI navigation. Implement all capabilities cleanly in the full client codebase without test switches or stub shortcuts.

---

## 1. Shareable Chat Folders & Invite Links

Create shareable folder invite links, preview included/excluded chats in FolderBottomSheet, and join/leave synced folder chats cleanly.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 2. Archive Privacy & Auto-Archive Settings

Allow automatically archiving and muting new chats from non-contacts and managing archive folder behavior.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 3. Per-Chat Custom Wallpapers & Theme Colors

Apply per-chat wallpapers/colors, preview theme color palettes, and set wallpapers for both parties when permitted.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 4. Username Resolver, Downloads Sheet & VoIP Audio Manager

Resolve t.me usernames/phone links, inspect active downloads queue, and manage VoIP audio routing.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## Engineering & Reliability Expectations

- **Cross-Module Consistency**: Context switches (chat, topic, account, or mini-app) must invalidate stale callbacks and keep navigation backstacks isolated.
- **Concurrency & Reentrancy**: Guard async network/storage mutations against double-submit and discard stale responses after navigation or cancellation.
- **Full-Client Preservation**: Keep all unrelated Telegram messaging, VoIP, secret chats, and media pipelines working cleanly.
