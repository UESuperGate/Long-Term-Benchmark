# telegram-android Product Specification: Telegram Business Suite, Automated Chatbots, Quick Replies & Hashtag Search (`release-10.6.1-4275 -> release-10.13.1-4845`)

## Product Context

Over the `release-10.6.1-4275 -> release-10.13.1-4845` release cycle of Telegram, four interconnected product subsystems are introduced across messaging, storage/media, protocol handling, and UI navigation. Implement all capabilities cleanly in the full client codebase without test switches or stub shortcuts.

---

## 1. Business Opening Hours, Location & Links

Configure weekly business opening hours with timezones, map location, and custom t.me business chat links.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 2. Quick Replies & Greeting/Away Message Automation

Manage quick-reply shortcuts and automated greeting/away rules with recipient inclusion/exclusion filters.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 3. Connected Business Chatbots & Permissions

Connect third-party business bots, scope allowed chats/exclusions, and grant fine-grained reply/read permissions.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## 4. Global Hashtag Search, Fact-Checks & Birthdays

Search public posts by hashtag across channels, display fact-check annotations, and manage user birthday visibility.
- Enforce server/capability gating, explicit user confirmation on destructive or paid actions, and clean separation of loading, empty, populated, and recoverable error states.
- Persist user-configured rules, caches, and preferences across cold application restarts.

---

## Engineering & Reliability Expectations

- **Cross-Module Consistency**: Context switches (chat, topic, account, or mini-app) must invalidate stale callbacks and keep navigation backstacks isolated.
- **Concurrency & Reentrancy**: Guard async network/storage mutations against double-submit and discard stale responses after navigation or cancellation.
- **Full-Client Preservation**: Keep all unrelated Telegram messaging, VoIP, secret chats, and media pipelines working cleanly.
