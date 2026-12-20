# 38 项已接纳任务接入双端完整客户端实施清单（MOCK-01 / VER-01 / BENCH-01）

生成日期：2026-12-17。本文件汇总全部 **38 项**已接纳 benchmark 任务接入迁后双端共享完整客户端（`clients/<project>/`）所需的版本快照映射、受控服务边界（`MOCK-01`）及四向校准顺序。**冻结约束保持不变**：不修改 `accepted_tasks.json`、不修改既有独立任务校准成绩、不启动 `agent_result`。

## 1. 总体分布与推进顺序

| 顺序 | 项目 | 任务数 | 检查点 / 用例 | 首版 P0 收口进度 | 样板/批次定位 |
| :---: | :--- | :---: | :---: | :---: | :--- |
| 1（样板） | `wordpress-android` | 5 | 15 / 66 | 89/97 (91.8%) | 任务最少、本地 XML-RPC/REST 服务最轻 |
| 2 | `wikipedia-android` | 9 | 27 / 126 | 92/137 (67.2%) | 本地 MediaWiki + Echo/ReadingLists 服务成熟 |
| 3 | `element-x-android` | 17 | 58 / 261 | 92/105 (87.6%) | 本地 Dendrite + Sync v3 栈成熟，跨多版本快照 |
| 4 | `signal-android` | 7 | 22 / 91 | 118/124 (95.2%) | 依赖有状态 Cipher/Prekey 服务与 libsignal 原生库 |

## 2. 四向校准准入标准（每条任务必须满足）
1. **Android `base`**：在完整客户端 `base` 版本快照下运行真实 UI/状态契约断言，确认目标增量特性 **FAIL（semantic_fail）** 且基础运行正常。
2. **Harmony `base`**：在完整 ArkTS `base` 版本快照下运行相同契约，与 Android `base` 失败语义对齐。
3. **Android `final`**：在完整客户端 `final` 版本快照下全量用例 **PASS**，既有底座无回归。
4. **Harmony `final`**：在完整 ArkTS `final` 版本快照下全量用例 **PASS**，并在同契约服务端/持久化存储独立读回验证。

## 3. 全部 38 项任务映射表

### `wordpress-android`（5 项）
- **受控外部服务**：wordpress-loopback-xmlrpc (local); wordpress-rest-auth-mock (:18799); wordpress-domain-directory/purchase mock; wordpress-stats/support/site-picker controlled mock
- **必须保留真机执行考点**：Site/Account state machine & persistence; Classic/Gutenberg editor serialization & draft cold restore; Domain search debounce/generation/cart/navigation gate; Pages/Stats/Support UI transitions and cache/recovery

| 任务 ID | 标题 | Android Base Ref | Android Final Ref | 用例数 | Harmony 快照 | 四向校准 |
| :--- | :--- | :--- | :--- | :---: | :---: | :---: |
| `01_pages_list` | Modern pages list lifecycle and actions | `26.8` | `26.9` | 13 | `待切出` / `待切出` | 待四向验证 |
| `02_unified_support` | Unified bot and Happiness Engineer support | `26.8` | `26.9` | 13 | `待切出` / `待切出` | 待四向验证 |
| `03_site_picker` | Redesigned site picker with pinned and recent sites | `24.6` | `24.7` | 13 | `待切出` / `待切出` | 待四向验证 |
| `04_new_stats` | Interactive and resilient New Stats exploration | `27.1` | `27.6` | 13 | `待切出` / `待切出` | 待四向验证 |
| `05_domain_management` | All Domains management, search, and purchase lifecycle | `23.6` | `23.7` | 14 | `待切出` / `待切出` | 待四向验证 |

### `wikipedia-android`（9 项）
- **受控外部服务**：mediawiki-1.43.13 PHP-CGI (:18765 -> device :80); readinglists / wikibase / explore-feed / yir / donate controlled fixtures
- **必须保留真机执行考点**：ReadingLists DB sync/conflict/export & ReadingChallenge persistence; SavedPages offline cache, TTS/player, Article link/toc/find-in-page; History visit recording, Notifications read/unread/offline cache; Explore feed customization, Talk/Edit/Diff/Undo/Rollback UI

| 任务 ID | 标题 | Android Base Ref | Android Final Ref | 用例数 | Harmony 快照 | 四向校准 |
| :--- | :--- | :--- | :--- | :---: | :---: | :---: |
| `01_reading_challenge` | Reading challenge lifecycle | `r/50579-r-2026-04-14` | `r/50585-r-2026-05-06` | 14 | `待切出` / `待切出` | 待四向验证 |
| `02_hybrid_search` | Concurrent hybrid lexical and semantic search | `r/50566-r-2026-02-04` | `r/50574-r-2026-03-20` | 14 | `待切出` / `待切出` | 待四向验证 |
| `03_explore_feed` | Personalized Home feed lifecycle | `r/50586-r-2026-05-12` | `r/50590-r-2026-05-28` | 14 | `待切出` / `待切出` | 待四向验证 |
| `04_reading_lists` | Saved articles and collections workflow | `r/50600-r-2026-07-28` | `r/50603-r-2026-08-25` | 14 | `待切出` / `待切出` | 待四向验证 |
| `05_evergreen_account` | Evergreen account creation encouragement | `r/50603-r-2026-08-25` | `beta/50604-beta-2026-09-02` | 14 | `待切出` / `待切出` | 待四向验证 |
| `06_donation_reminder_v3` | Donation Reminder V3 lifecycle | `r/50603-r-2026-08-25` | `r/50605-r-2026-09-08` | 14 | `待切出` / `待切出` | 待四向验证 |
| `07_home_read_aloud` | Home feed lead-section read aloud | `beta/50608-beta-2026-09-15` | `r/50610-r-2026-10-06` | 14 | `待切出` / `待切出` | 待四向验证 |
| `08_year_in_review` | Year in Review 2026 experience | `r/50611-r-2026-10-07` | `r/50614-r-2026-10-20` | 14 | `待切出` / `待切出` | 待四向验证 |
| `09_notification_experiment` | Recommended-reading notification experiment V1 | `r/50614-r-2026-10-20` | `beta/50615-beta-2026-10-29` | 14 | `待切出` / `待切出` | 待四向验证 |

### `element-x-android`（17 项）
- **受控外部服务**：local PostgreSQL (:18768) + Dendrite (:18769) + Sync v3 (:18770); OIDC/pushrules/roomdirectory controlled Matrix mocks (:18771 / :18795)
- **必须保留真机执行考点**：Matrix Rust SDK crypto/Megolm/RecoveryKey/Cold session restore; Timeline send/edit/react/reply/redact, media upload/voice/file; Room creation, search, kick/ban/unban, polls/threads/spaces/pins; Account deactivation, identity reset, presence/receipts UI

| 任务 ID | 标题 | Android Base Ref | Android Final Ref | 用例数 | Harmony 快照 | 四向校准 |
| :--- | :--- | :--- | :--- | :---: | :---: | :---: |
| `01_user_status` | 用户状态设置与展示 | `v26.07.0` | `v26.08.4` | 26 | `待切出` / `待切出` | 待四向验证 |
| `02_gallery_messages` | 图库消息渲染与操作 | `v26.06.1` | `v26.08.1` | 28 | `待切出` / `待切出` | 待四向验证 |
| `03_timeline_protection_rich_events` | 时间线安全扫描与富事件渲染升级 | `v26.07.1` | `v26.08.0` | 32 | `待切出` / `待切出` | 待四向验证 |
| `04_live_location` | 实时位置分享 | `v26.04.0` | `v26.05.1` | 30 | `待切出` / `待切出` | 待四向验证 |
| `05_link_new_device` | 新设备登录与二维码超时保护 | `v26.05.0` | `v26.08.2` | 34 | `待切出` / `待切出` | 待四向验证 |
| `06_multi_select_polls` | Create and vote in polls with multiple selections | `v26.08.4` | `v26.09.1` | 9 | `待切出` / `待切出` | 待四向验证 |
| `07_recent_search_history` | Persistent recent queries and rooms in global search | `v26.09.2` | `v26.09.3` | 11 | `待切出` / `待切出` | 待四向验证 |
| `08_threads` | Read and participate in message threads | `v25.08.3` | `v25.08.4` | 9 | `待切出` / `待切出` | 待四向验证 |
| `09_spaces_lifecycle` | Browse, join, and leave Spaces and their rooms | `v25.08.4` | `v25.10.0` | 9 | `待切出` / `待切出` | 待四向验证 |
| `10_media_upload_quality` | Choose upload quality within the homeserver media limit | `v25.08.2` | `v25.08.3` | 9 | `待切出` / `待切出` | 待四向验证 |
| `11_room_upgrade_navigation` | Navigate between predecessor and successor rooms after upgrades | `v25.06.2` | `v25.06.3` | 6 | `待切出` / `待切出` | 待四向验证 |
| `12_report_room` | Report a room with optional leave and retry | `v25.04.3` | `v25.05.4` | 10 | `待切出` / `待切出` | 待四向验证 |
| `13_user_verification` | Verify another user and surface identity violations | `v25.03.1` | `v25.03.2` | 10 | `待切出` / `待切出` | 待四向验证 |
| `14_join_room_by_address` | Resolve and join a room by Matrix address | `v25.02.0` | `v25.03.0` | 9 | `待切出` / `待切出` | 待四向验证 |
| `15_account_deactivation` | Deactivate an account with confirmation and retry | `v0.6.1` | `v0.6.3` | 10 | `待切出` / `待切出` | 待四向验证 |
| `16_identity_reset` | Reset a cryptographic identity when recovery is unavailable | `v0.5.0` | `v0.5.1` | 10 | `待切出` / `待切出` | 待四向验证 |
| `17_pinned_messages` | Browse and manage pinned messages | `v0.5.1` | `v0.5.3` | 9 | `待切出` / `待切出` | 待四向验证 |

### `signal-android`（7 项）
- **受控外部服务**：signal-backend-mock / HTTP2 + WebSocket fixture; prekey/sealed-sender/attachment CDN mock server
- **必须保留真机执行考点**：libsignal SignalProtocol/Session/Group/Identity crypto; SQLCipher/database transitions, message queue, media keyboard/waveform; PIN/safety-number/scheduled-messages/backup-restore client logic

| 任务 ID | 标题 | Android Base Ref | Android Final Ref | 用例数 | Harmony 快照 | 四向校准 |
| :--- | :--- | :--- | :--- | :---: | :---: | :---: |
| `01_media_keyboard` | Unified media keyboard with search, recovery, and sticker confirmation | `v8.28.4` | `v8.30.0` | 13 | `待切出` / `待切出` | 待四向验证 |
| `02_sticker_management` | Tabbed sticker management with installation, ordering, and multi-delete | `v7.40.2` | `v7.43.1` | 13 | `待切出` / `待切出` | 待四向验证 |
| `03_media_editor` | Responsive media editor with per-video audio removal | `v8.22.2` | `v8.23.0` | 13 | `待切出` / `待切出` | 待四向验证 |
| `06_numberless_registration` | Phone-numberless registration with private purchase and credential confirmation | `v8.26.4` | `v8.28.0` | 13 | `待切出` / `待切出` | 待四向验证 |
| `07_voice_note_waveforms` | Portable voice-note waveforms with upload gating and recovery | `v8.28.4` | `v8.30.0` | 13 | `待切出` / `待切出` | 待四向验证 |
| `08_passkey_2fa_lifecycle` | Passkey two-factor setup, verification, and reminder lifecycle | `v8.30.3` | `v8.34.0` | 13 | `待切出` / `待切出` | 待四向验证 |
| `09_paged_media_viewer` | Paged gallery media viewer with resilient refresh and dismissal | `v8.31.2` | `v8.34.0` | 13 | `待切出` / `待切出` | 待四向验证 |
