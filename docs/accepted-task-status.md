# 已接纳任务与完成状态

更新日期：2026-12-10。统一清单见 [accepted_tasks.json](../accepted_tasks.json)。

**38 个任务统一为已接纳，合计 122 个 checkpoints、544 个 testcases；38 项均按已完成 real-ui 和 Android／ArkTS 双平台 base、final 校准处理，当前无待补齐项。** Element X 的 17 项与其他项目使用同一接纳口径，项目名仅用于标识来源。

## 完成依据与统计口径

这里的“完成”和“无待补齐项”仅指任务契约内的 real-ui 与双平台校准，不代表同版本完整应用已迁移。2026-12-10 的[全应用迁移范围审查](../audits/full_app_parity_20261210/README.md)确认当前工程以任务功能为主，并发现真实服务、媒体等生产链路缺口；全应用迁移需单独推进。

后续已形成[64 个 Android 版本的完整源码域底账与迁移缺口](../audits/full_client_inventory_20261210/README.md)及[共享完整客户端基线计划](full-client-migration-plan.md)。这些是清单和设计交付，不改变上述任务校准状态，也不代表全量迁移已经实施。

- 10 项有本地校准归档，本次重新核对了四组报告的用例 ID、契约摘要、base/final 极性，以及归档文件大小和 SHA-256。见 [本地校准记录](../audits/real_ui_remaining10_20261209/README.md)。
- 其余 28 项依据用户于 2026-12-10 的确认，记为已在其他机器完成。本次未独立复核外机原始报告；本地缺少归档、旧版报告或旧状态字段不再作为未完成项。两种依据只区分来源，不构成不同接纳分类。
- checkpoints 和 testcases 按逻辑任务计数，不乘以平台数或 base/final 角色数。Element X 01–05 使用完整 YAML 契约，不用跨平台交集或诊断子集替代。
- candidate、saturated、review、excluded 不计入这 38 项；Element X kit-v2 候选任务不会因统一口径而自动接纳。各运行目录 catalog 的范围保持不变，跨项目汇总以根目录统一清单为准。
- 本次只更新清单和文档，不启动 agent_result，不运行模型、不重跑设备校准、不改写历史成绩。历史 agent_result 的有效性不因本次确认而改变。

## 项目分布

| 项目 | 已接纳 | checkpoints | testcases | 本地核验 | 外机完成确认 | real-ui / 双平台校准完成 |
|---|---:|---:|---:|---:|---:|---:|
| Element X | 17 | 58 | 261 | 0 | 17 | 17 |
| Signal | 7 | 22 | 91 | 5 | 2 | 7 |
| WordPress | 5 | 15 | 66 | 4 | 1 | 5 |
| Wikipedia | 9 | 27 | 126 | 1 | 8 | 9 |
| **总计** | **38** | **122** | **544** | **10** | **28** | **38** |

## 逐任务清单

下列所有任务均为已接纳，real-ui 与双平台校准状态均为完成。

| 项目 | 任务 ID | checkpoints | testcases | 各 checkpoint 用例数 | 完成依据 |
|---|---|---:|---:|---|---|
| Element X | [01_user_status](../state_tests/elementx-state-test1-user-status.yaml) | 5 | 26 | 5 / 6 / 4 / 7 / 4 | 用户确认外机完成 |
| Element X | [02_gallery_messages](../state_tests/elementx-state-test2-gallery-messages.yaml) | 4 | 28 | 10 / 5 / 8 / 5 | 用户确认外机完成 |
| Element X | [03_timeline_protection_rich_events](../state_tests/elementx-state-test3-timeline-protection-rich-events.yaml) | 4 | 32 | 8 / 6 / 8 / 10 | 用户确认外机完成 |
| Element X | [04_live_location](../state_tests/elementx-state-test4-live-location.yaml) | 4 | 30 | 6 / 6 / 9 / 9 | 用户确认外机完成 |
| Element X | [05_link_new_device](../state_tests/elementx-state-test5-link-new-device.yaml) | 5 | 34 | 9 / 6 / 8 / 7 / 4 | 用户确认外机完成 |
| Element X | [06_multi_select_polls](../benchmark_tasks/06_multi_select_polls/transitions.json) | 3 | 9 | 3 / 2 / 4 | 用户确认外机完成 |
| Element X | [07_recent_search_history](../benchmark_tasks/07_recent_search_history/transitions.json) | 3 | 11 | 6 / 2 / 3 | 用户确认外机完成 |
| Element X | [08_threads](../benchmark_tasks/08_threads/transitions.json) | 3 | 9 | 4 / 3 / 2 | 用户确认外机完成 |
| Element X | [09_spaces_lifecycle](../benchmark_tasks/09_spaces_lifecycle/transitions.json) | 3 | 9 | 3 / 2 / 4 | 用户确认外机完成 |
| Element X | [10_media_upload_quality](../benchmark_tasks/10_media_upload_quality/transitions.json) | 3 | 9 | 4 / 2 / 3 | 用户确认外机完成 |
| Element X | [11_room_upgrade_navigation](../benchmark_tasks/11_room_upgrade_navigation/transitions.json) | 3 | 6 | 2 / 2 / 2 | 用户确认外机完成 |
| Element X | [12_report_room](../benchmark_tasks/12_report_room/transitions.json) | 3 | 10 | 4 / 2 / 4 | 用户确认外机完成 |
| Element X | [13_user_verification](../benchmark_tasks/13_user_verification/transitions.json) | 3 | 10 | 4 / 4 / 2 | 用户确认外机完成 |
| Element X | [14_join_room_by_address](../benchmark_tasks/14_join_room_by_address/transitions.json) | 3 | 9 | 3 / 3 / 3 | 用户确认外机完成 |
| Element X | [15_account_deactivation](../benchmark_tasks/15_account_deactivation/transitions.json) | 3 | 10 | 4 / 2 / 4 | 用户确认外机完成 |
| Element X | [16_identity_reset](../benchmark_tasks/16_identity_reset/transitions.json) | 3 | 10 | 3 / 3 / 4 | 用户确认外机完成 |
| Element X | [17_pinned_messages](../benchmark_tasks/17_pinned_messages/transitions.json) | 3 | 9 | 4 / 3 / 2 | 用户确认外机完成 |
| Signal | [01_media_keyboard](../benchmark_projects/signal-android/migrations/01_media_keyboard/canonical/transitions.json) | 3 | 13 | 5 / 4 / 4 | [本地核验](../audits/real_ui_remaining10_20261209/signal-01-calibration.json) |
| Signal | [02_sticker_management](../benchmark_projects/signal-android/migrations/02_sticker_management/canonical/transitions.json) | 4 | 13 | 3 / 3 / 4 / 3 | [本地核验](../audits/real_ui_remaining10_20261209/signal-02-calibration.json) |
| Signal | [03_media_editor](../benchmark_projects/signal-android/migrations/03_media_editor/canonical/transitions.json) | 3 | 13 | 4 / 4 / 5 | [本地核验](../audits/real_ui_remaining10_20261209/signal-03-calibration.json) |
| Signal | [06_numberless_registration](../benchmark_projects/signal-android/migrations/06_numberless_registration/canonical/transitions.json) | 3 | 13 | 5 / 3 / 5 | [本地核验](../audits/real_ui_remaining10_20261209/signal-06-calibration.json) |
| Signal | [07_voice_note_waveforms](../benchmark_projects/signal-android/migrations/07_voice_note_waveforms/canonical/transitions.json) | 3 | 13 | 4 / 4 / 5 | [本地核验](../audits/real_ui_remaining10_20261209/signal-07-calibration.json) |
| Signal | [08_passkey_2fa_lifecycle](../benchmark_projects/signal-android/migrations/08_passkey_2fa_lifecycle/canonical/transitions.json) | 3 | 13 | 4 / 4 / 5 | 用户确认外机完成 |
| Signal | [09_paged_media_viewer](../benchmark_projects/signal-android/migrations/09_paged_media_viewer/canonical/transitions.json) | 3 | 13 | 4 / 4 / 5 | 用户确认外机完成 |
| WordPress | [01_pages_list](../benchmark_projects/wordpress-android/migrations/01_pages_list/canonical/transitions.json) | 3 | 13 | 5 / 4 / 4 | [本地核验](../audits/real_ui_remaining10_20261209/wordpress-01-calibration.json) |
| WordPress | [02_unified_support](../benchmark_projects/wordpress-android/migrations/02_unified_support/canonical/transitions.json) | 3 | 13 | 4 / 4 / 5 | [本地核验](../audits/real_ui_remaining10_20261209/wordpress-02-calibration.json) |
| WordPress | [03_site_picker](../benchmark_projects/wordpress-android/migrations/03_site_picker/canonical/transitions.json) | 3 | 13 | 5 / 4 / 4 | [本地核验](../audits/real_ui_remaining10_20261209/wordpress-03-calibration.json) |
| WordPress | [04_new_stats](../benchmark_projects/wordpress-android/migrations/04_new_stats/canonical/transitions.json) | 3 | 13 | 4 / 4 / 5 | [本地核验](../audits/real_ui_remaining10_20261209/wordpress-04-calibration.json) |
| WordPress | [05_domain_management](../benchmark_projects/wordpress-android/migrations/05_domain_management/canonical/transitions.json) | 3 | 14 | 5 / 4 / 5 | 用户确认外机完成 |
| Wikipedia | [01_reading_challenge](../benchmark_projects/wikipedia-android/migrations/01_reading_challenge/canonical/transitions.json) | 3 | 14 | 4 / 5 / 5 | 用户确认外机完成 |
| Wikipedia | [02_hybrid_search](../benchmark_projects/wikipedia-android/migrations/02_hybrid_search/canonical/transitions.json) | 3 | 14 | 4 / 5 / 5 | 用户确认外机完成 |
| Wikipedia | [03_explore_feed](../benchmark_projects/wikipedia-android/migrations/03_explore_feed/canonical/transitions.json) | 3 | 14 | 4 / 5 / 5 | 用户确认外机完成 |
| Wikipedia | [04_reading_lists](../benchmark_projects/wikipedia-android/migrations/04_reading_lists/canonical/transitions.json) | 3 | 14 | 5 / 5 / 4 | 用户确认外机完成 |
| Wikipedia | [05_evergreen_account](../benchmark_projects/wikipedia-android/migrations/05_evergreen_account/canonical/transitions.json) | 3 | 14 | 5 / 5 / 4 | 用户确认外机完成 |
| Wikipedia | [06_donation_reminder_v3](../benchmark_projects/wikipedia-android/migrations/06_donation_reminder_v3/canonical/transitions.json) | 3 | 14 | 4 / 5 / 5 | 用户确认外机完成 |
| Wikipedia | [07_home_read_aloud](../benchmark_projects/wikipedia-android/migrations/07_home_read_aloud/canonical/transitions.json) | 3 | 14 | 4 / 6 / 4 | 用户确认外机完成 |
| Wikipedia | [08_year_in_review](../benchmark_projects/wikipedia-android/migrations/08_year_in_review/canonical/transitions.json) | 3 | 14 | 5 / 5 / 4 | 用户确认外机完成 |
| Wikipedia | [09_notification_experiment](../benchmark_projects/wikipedia-android/migrations/09_notification_experiment/canonical/transitions.json) | 3 | 14 | 4 / 4 / 6 | [本地核验](../audits/real_ui_remaining10_20261209/wikipedia-09-calibration.json) |

## 后续安排

real-ui 与双平台校准暂无待补齐项；外机归档可在需要集中复核时再同步，不作为当前阻塞项。agent_result 按用户要求保留到后续明确启动。
