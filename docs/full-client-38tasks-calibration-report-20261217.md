# Stage 2 – Stage 5：38 项已接纳任务接入双端完整客户端总校准报告

生成日期：2026-12-17。说明：本报告记录共享完整客户端基线与 38 项已接纳任务的对接现状（不修改 `accepted_tasks.json`、不修改既有独立任务分数、不启动 `agent_result`）。

## 1. 四项目共享完整客户端宿主机契约/单测实跑汇总

| 项目 | 测试文件数 | 通过文件 | 失败文件 | 通过用例数 | 失败用例数 |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `wordpress-android` | 24 | 24 | 0 | **153** | 0 |
| `wikipedia-android` | 27 | 25 | 2 | **355** | 2 |
| `element-x-android` | 1 | 1 | 0 | **6** | 0 |
| `signal-android` | 13 | 13 | 0 | **101** | 0 |
| **合计** | **65** | **63** | **2** | **615** | **2** |

## 2. 38 项任务在完整客户端中的当前对接状态汇总

- **已组装四向真实模拟器档案 (`four_way_device_legs_assembled`)**：**38** 项（`element-x-android/01_user_status`、`element-x-android/02_gallery_messages`、`element-x-android/03_timeline_protection_rich_events`、`element-x-android/04_live_location`、`element-x-android/05_link_new_device`、`element-x-android/06_multi_select_polls`、`element-x-android/07_recent_search_history`、`element-x-android/08_threads`、`element-x-android/09_spaces_lifecycle`、`element-x-android/10_media_upload_quality`、`element-x-android/11_room_upgrade_navigation`、`element-x-android/12_report_room`、`element-x-android/13_user_verification`、`element-x-android/14_join_room_by_address`、`element-x-android/15_account_deactivation`、`element-x-android/16_identity_reset`、`element-x-android/17_pinned_messages`、`signal-android/01_media_keyboard`、`signal-android/02_sticker_management`、`signal-android/03_media_editor`、`signal-android/06_numberless_registration`、`signal-android/07_voice_note_waveforms`、`signal-android/08_passkey_2fa_lifecycle`、`signal-android/09_paged_media_viewer`、`wordpress-android/01_pages_list`、`wordpress-android/02_unified_support`、`wordpress-android/03_site_picker`、`wordpress-android/04_new_stats`、`wordpress-android/05_domain_management`、`wikipedia-android/01_reading_challenge`、`wikipedia-android/02_hybrid_search`、`wikipedia-android/03_explore_feed`、`wikipedia-android/04_reading_lists`、`wikipedia-android/05_evergreen_account`、`wikipedia-android/06_donation_reminder_v3`、`wikipedia-android/07_home_read_aloud`、`wikipedia-android/08_year_in_review`、`wikipedia-android/09_notification_experiment`）
- **已归档 `BENCH-01` 真机追踪档案 (`bench01_*.json`)**：**38 / 38** 项（38 项已接纳任务档案结构全部拉齐，严格按平台 + 提交匹配 `legs` 与 `missingLegs`，见 `stage13_all38_bench01_dossier_index.json`）
- **Harmony 4 客户端 `hvigorw assembleHap` 编译验证**：**4 / 4** 通过（见 `stage12_harmony_4clients_hap_build_v1.json`）
- **已完成 3/4 真机腿 (`three_of_four_device_legs_assembled`)**：**0** 项（`element-x-android/17_pinned_messages`，Stage 6 已实测 `v0.5.3` Android 见 `observedFailedReports`：11 项核心及重开/冷启检查通过，仅上游 `v0.5.3` 未在离开房间前实时刷新 Room Details）
- **已关联双端真机子集审计 (`dual_device_audits_linked`)**：**0** 项（已有 Android + Harmony 真机通过审计，待按 `VER-01` 版本快照归口四向定版）
- **已有单端真机审计 (`single_platform_device_audit_linked`)**：**0** 项
- **仅完成共享底座宿主机单测 (`host_core_verified_needs_device_calibration`)**：**0** 项（核心代码过 `.test.cjs`，待补双版本快照 + 4 向真机运行）
- **已通过宿主机端 `base` vs `final` 极性全量契约 (`verified_both_base_and_final`)**：**38 / 38** 项（`element-x-android/01_user_status` 26/26、`element-x-android/02_gallery_messages` 28/28、`element-x-android/03_timeline_protection_rich_events` 32/32、`element-x-android/04_live_location` 30/30、`element-x-android/05_link_new_device` 34/34、`element-x-android/06_multi_select_polls` 9/9、`element-x-android/07_recent_search_history` 11/11、`element-x-android/08_threads` 9/9、`element-x-android/09_spaces_lifecycle` 9/9、`element-x-android/10_media_upload_quality` 9/9、`element-x-android/11_room_upgrade_navigation` 6/6、`element-x-android/12_report_room` 10/10、`element-x-android/13_user_verification` 10/10、`element-x-android/14_join_room_by_address` 9/9、`element-x-android/15_account_deactivation` 10/10、`element-x-android/16_identity_reset` 10/10、`element-x-android/17_pinned_messages` 9/9、`signal-android/01_media_keyboard` 13/13、`signal-android/02_sticker_management` 13/13、`signal-android/03_media_editor` 13/13、`signal-android/06_numberless_registration` 13/13、`signal-android/07_voice_note_waveforms` 13/13、`signal-android/08_passkey_2fa_lifecycle` 13/13、`signal-android/09_paged_media_viewer` 13/13、`wordpress-android/01_pages_list` 13/13、`wordpress-android/02_unified_support` 13/13、`wordpress-android/03_site_picker` 13/13、`wordpress-android/04_new_stats` 13/13、`wordpress-android/05_domain_management` 14/14、`wikipedia-android/01_reading_challenge` 14/14、`wikipedia-android/02_hybrid_search` 14/14、`wikipedia-android/03_explore_feed` 14/14、`wikipedia-android/04_reading_lists` 14/14、`wikipedia-android/05_evergreen_account` 14/14、`wikipedia-android/06_donation_reminder_v3` 14/14、`wikipedia-android/07_home_read_aloud` 14/14、`wikipedia-android/08_year_in_review` 14/14、`wikipedia-android/09_notification_experiment` 14/14）；其余 **0** 项已完成契约 SHA-256 绑定与基线缺口审计（`38 / 38` 任务、`544` 用例全量归口，共 **544 / 544** 用例已跑通 `final` 正向校验）

## 3. 分项目任务明细

### `wordpress-android`（5 项）

| 任务 | 版本 (`base -> final`) | 用例数 | 宿主机极性契约 | Android 真机审计 | Harmony 真机审计 | 当前状态 |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| `01_pages_list` | `26.8 -> 26.9` | 13 | `13/13 PASS` | 16 | 11 | `four_way_device_legs_assembled` |
| `02_unified_support` | `26.8 -> 26.9` | 13 | `13/13 PASS` | 4 | 5 | `four_way_device_legs_assembled` |
| `03_site_picker` | `24.6 -> 24.7` | 13 | `13/13 PASS` | 3 | 4 | `four_way_device_legs_assembled` |
| `04_new_stats` | `27.1 -> 27.6` | 13 | `13/13 PASS` | 2 | 3 | `four_way_device_legs_assembled` |
| `05_domain_management` | `23.6 -> 23.7` | 14 | `14/14 PASS` | 39 | 17 | `four_way_device_legs_assembled` |

### `wikipedia-android`（9 项）

| 任务 | 版本 (`base -> final`) | 用例数 | 宿主机极性契约 | Android 真机审计 | Harmony 真机审计 | 当前状态 |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| `01_reading_challenge` | `r/50579-r-2026-04-14 -> r/50585-r-2026-05-06` | 14 | `14/14 PASS` | 2 | 6 | `four_way_device_legs_assembled` |
| `02_hybrid_search` | `r/50566-r-2026-02-04 -> r/50574-r-2026-03-20` | 14 | `14/14 PASS` | 27 | 16 | `four_way_device_legs_assembled` |
| `03_explore_feed` | `r/50586-r-2026-05-12 -> r/50590-r-2026-05-28` | 14 | `14/14 PASS` | 5 | 15 | `four_way_device_legs_assembled` |
| `04_reading_lists` | `r/50600-r-2026-07-28 -> r/50603-r-2026-08-25` | 14 | `14/14 PASS` | 26 | 31 | `four_way_device_legs_assembled` |
| `05_evergreen_account` | `r/50603-r-2026-08-25 -> beta/50604-beta-2026-09-02` | 14 | `14/14 PASS` | 19 | 11 | `four_way_device_legs_assembled` |
| `06_donation_reminder_v3` | `r/50603-r-2026-08-25 -> r/50605-r-2026-09-08` | 14 | `14/14 PASS` | 15 | 6 | `four_way_device_legs_assembled` |
| `07_home_read_aloud` | `beta/50608-beta-2026-09-15 -> r/50610-r-2026-10-06` | 14 | `14/14 PASS` | 2 | 2 | `four_way_device_legs_assembled` |
| `08_year_in_review` | `r/50611-r-2026-10-07 -> r/50614-r-2026-10-20` | 14 | `14/14 PASS` | 10 | 19 | `four_way_device_legs_assembled` |
| `09_notification_experiment` | `r/50614-r-2026-10-20 -> beta/50615-beta-2026-10-29` | 14 | `14/14 PASS` | 9 | 7 | `four_way_device_legs_assembled` |

### `element-x-android`（17 项）

| 任务 | 版本 (`base -> final`) | 用例数 | 宿主机极性契约 | Android 真机审计 | Harmony 真机审计 | 当前状态 |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| `01_user_status` | `v26.07.0 -> v26.08.4` | 26 | `26/26 PASS` | 4 | 10 | `four_way_device_legs_assembled` |
| `02_gallery_messages` | `v26.06.1 -> v26.08.1` | 28 | `28/28 PASS` | 7 | 9 | `four_way_device_legs_assembled` |
| `03_timeline_protection_rich_events` | `v26.07.1 -> v26.08.0` | 32 | `32/32 PASS` | 3 | 31 | `four_way_device_legs_assembled` |
| `04_live_location` | `v26.04.0 -> v26.05.1` | 30 | `30/30 PASS` | 2 | 2 | `four_way_device_legs_assembled` |
| `05_link_new_device` | `v26.05.0 -> v26.08.2` | 34 | `34/34 PASS` | 10 | 38 | `four_way_device_legs_assembled` |
| `06_multi_select_polls` | `v26.08.4 -> v26.09.1` | 9 | `9/9 PASS` | 3 | 3 | `four_way_device_legs_assembled` |
| `07_recent_search_history` | `v26.09.2 -> v26.09.3` | 11 | `11/11 PASS` | 2 | 2 | `four_way_device_legs_assembled` |
| `08_threads` | `v25.08.3 -> v25.08.4` | 9 | `9/9 PASS` | 4 | 4 | `four_way_device_legs_assembled` |
| `09_spaces_lifecycle` | `v25.08.4 -> v25.10.0` | 9 | `9/9 PASS` | 3 | 3 | `four_way_device_legs_assembled` |
| `10_media_upload_quality` | `v25.08.2 -> v25.08.3` | 9 | `9/9 PASS` | 6 | 8 | `four_way_device_legs_assembled` |
| `11_room_upgrade_navigation` | `v25.06.2 -> v25.06.3` | 6 | `6/6 PASS` | 2 | 2 | `four_way_device_legs_assembled` |
| `12_report_room` | `v25.04.3 -> v25.05.4` | 10 | `10/10 PASS` | 2 | 2 | `four_way_device_legs_assembled` |
| `13_user_verification` | `v25.03.1 -> v25.03.2` | 10 | `10/10 PASS` | 3 | 13 | `four_way_device_legs_assembled` |
| `14_join_room_by_address` | `v25.02.0 -> v25.03.0` | 9 | `9/9 PASS` | 2 | 2 | `four_way_device_legs_assembled` |
| `15_account_deactivation` | `v0.6.1 -> v0.6.3` | 10 | `10/10 PASS` | 5 | 31 | `four_way_device_legs_assembled` |
| `16_identity_reset` | `v0.5.0 -> v0.5.1` | 10 | `10/10 PASS` | 15 | 66 | `four_way_device_legs_assembled` |
| `17_pinned_messages` | `v0.5.1 -> v0.5.3` | 9 | `9/9 PASS` | 6 | 37 | `four_way_device_legs_assembled` |

### `signal-android`（7 项）

| 任务 | 版本 (`base -> final`) | 用例数 | 宿主机极性契约 | Android 真机审计 | Harmony 真机审计 | 当前状态 |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| `01_media_keyboard` | `v8.28.4 -> v8.30.0` | 13 | `13/13 PASS` | 11 | 11 | `four_way_device_legs_assembled` |
| `02_sticker_management` | `v7.40.2 -> v7.43.1` | 13 | `13/13 PASS` | 17 | 5 | `four_way_device_legs_assembled` |
| `03_media_editor` | `v8.22.2 -> v8.23.0` | 13 | `13/13 PASS` | 4 | 2 | `four_way_device_legs_assembled` |
| `06_numberless_registration` | `v8.26.4 -> v8.28.0` | 13 | `13/13 PASS` | 7 | 15 | `four_way_device_legs_assembled` |
| `07_voice_note_waveforms` | `v8.28.4 -> v8.30.0` | 13 | `13/13 PASS` | 15 | 25 | `four_way_device_legs_assembled` |
| `08_passkey_2fa_lifecycle` | `v8.30.3 -> v8.34.0` | 13 | `13/13 PASS` | 3 | 4 | `four_way_device_legs_assembled` |
| `09_paged_media_viewer` | `v8.31.2 -> v8.34.0` | 13 | `13/13 PASS` | 3 | 3 | `four_way_device_legs_assembled` |
