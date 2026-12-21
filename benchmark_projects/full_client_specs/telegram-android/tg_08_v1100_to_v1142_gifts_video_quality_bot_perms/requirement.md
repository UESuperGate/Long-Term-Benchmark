# telegram-android Product Specification: Collectible Star Gifts, Adaptive Video Quality, Mini-App Permissions & Public Stories (`release-11.0.0-5143 -> release-11.4.2-5469`)

## Product Context

Over the `release-11.0.0-5143 -> release-11.4.2-5469` release cycle of Telegram, four interconnected product subsystems are introduced across messaging, storage/media, protocol handling, and UI navigation. Implement all capabilities cleanly in the full client codebase without test switches or stub shortcuts.

---

## 1. Star Gifts & Profile Gifts Showcase

Browse, purchase, send (with optional message/anonymity), and showcase or convert received gifts on user profiles.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 2. Adaptive Video Streaming Quality & Speed/Seek Controls

Select streaming/download video quality tiers, adjust gesture playback speeds, and rewind frames smoothly.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 3. Mini-App Location, Sensors, Downloads & Emoji Status

Gate mini-app access to device location, motion sensors, file downloads, fullscreen mode, and user emoji status.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 4. Public Hashtag/Location Stories & Unified Report Sheet

Browse public stories filtered by hashtag/location and submit structured content reports via ReportBottomSheet.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## Engineering & Reliability Expectations

- **Cross-Module Consistency**: Context switches (chat, topic, account, or mini-app) must invalidate stale callbacks and keep navigation backstacks isolated.
- **Concurrency & Reentrancy**: Guard async network/storage mutations against double-submit and discard stale responses after navigation or cancellation.
- **Full-Client Preservation**: Keep all unrelated Telegram messaging, VoIP, secret chats, and media pipelines working cleanly.
