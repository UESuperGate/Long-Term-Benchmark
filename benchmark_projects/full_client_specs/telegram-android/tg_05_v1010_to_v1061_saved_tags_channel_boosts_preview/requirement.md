# telegram-android Product Specification: Saved Messages Tags, Channel Colors/Wallpapers, Boost Giveaways & Code Highlighting (`release-10.1.0_3919 -> release-10.6.1-4275`)

## Product Context

Over the `release-10.1.0_3919 -> release-10.6.1-4275` release cycle of Telegram, four interconnected product subsystems are introduced across messaging, storage/media, protocol handling, and UI navigation. Implement all capabilities cleanly in the full client codebase without test switches or stub shortcuts.

---

## 1. Saved Messages Sub-Chats & Reaction Tags

Organize Saved Messages by source chat and custom emoji tags, supporting tag filtering and preview customization.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 2. Channel Accent Colors, Wallpapers & Recommendations

Configure channel accent colors/emoji patterns, per-channel wallpapers, and browse similar recommended channels.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 3. Boost Giveaways & Private Read-Time Visibility

Launch channel boost giveaways via gifts, manage boost repository state, and display exact read-time in private chats.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 4. Syntax Code Highlighting & Chatlist/Story TL Protocol

Render syntax-highlighted code blocks in messages and process chatlist/story TL protocol structures.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## Engineering & Reliability Expectations

- **Cross-Module Consistency**: Context switches (chat, topic, account, or mini-app) must invalidate stale callbacks and keep navigation backstacks isolated.
- **Concurrency & Reentrancy**: Guard async network/storage mutations against double-submit and discard stale responses after navigation or cancellation.
- **Full-Client Preservation**: Keep all unrelated Telegram messaging, VoIP, secret chats, and media pipelines working cleanly.
