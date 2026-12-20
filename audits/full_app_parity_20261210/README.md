# 已接纳任务的全应用迁移范围审查

日期：2026-12-10。范围：38 个已接纳任务、76 个 base/final 鸿蒙源码目录。

## 结论

**当前仓库中的双端工程不能认定为“同一版本完整应用的所有功能一致”。现有工程以任务功能迁移为主，存在真实的产品能力缺口。** 部分迁移包含真实页面、业务状态、持久化与错误恢复，不能一概说成只有静态 UI；但这些实现仍不足以构成完整 Android 应用的鸿蒙版本。

38 项的接纳状态、real-ui 和双平台校准完成状态保持不变，其中 28 项仍按用户确认在外机完成处理。此前“待补齐 0 项”仅指任务契约范围内的 real-ui 与 base/final 校准，不指全应用迁移。此次发现的生产实现缺口也不自动重判既有 benchmark 成绩。

本次没有运行 agent_result、模型、构建或设备校准。检查方式为全量目录/版本/入口清点，加上四个项目的代表性实现调用路径审查。完整输入路径与源码 SHA-256 保存在 [inventory.json](inventory.json)。外机完成确认不是缺失问题；这里讨论的是本地受版本管理的源码所体现的迁移边界。

## 覆盖范围与边界

| 项目 | 已接纳任务 | base/final 工程 | 不同版本引用数 | 本地单工程主源码文件数 | 全应用等价结论 |
|---|---:|---:|---:|---:|---|
| Element X | 17 | 34 | 30 | 4–12 | 未建立；另有完整重建工程，但其留存严格审计未通过 |
| Signal | 7 | 14 | 11 | 3–4 | 任务功能工程，未建立完整客户端等价 |
| WordPress | 5 | 10 | 8 | 6–7 | 任务功能工程，部分真实外部服务未接入默认启动路径 |
| Wikipedia | 9 | 18 | 15 | 3–7 | 任务功能工程，存在只记录效果而不执行产品动作的默认路径 |
| **总计** | **38** | **76** | **64** | — | **没有一项可由本次证据认定为全应用迁移完成** |

版本数按项目与所声明 tag/ref 文本组合去重，不代表 64 份必须独立复制的代码。源码数仅计各任务 `entry/src/main` 下的 `.ets/.ts/.cpp/.h/.c` 文件，可能包含 evaluator 文件，不包括外部依赖；它用于描述工程规模，不是功能覆盖率。页面可在单个 ArkUI 路由内切换，不能用页面数判断功能覆盖。本次没有给出“迁移了百分之几”的虚假精度，也没有逐个审查全部 Android 上游函数。

## 已确认的具体缺口

### 1. Element X：任务工程与完整客户端不是同一层级

- 用户状态 final 的 [ElementBaseViewModel](../../final_dev_nodes/01_user_status_final_26_08_4/entry/src/main/ets/viewmodel/ElementBaseViewModel.ets) 直接实例化 `MockMatrixService`。其 [服务实现](../../final_dev_nodes/01_user_status_final_26_08_4/entry/src/main/ets/services/MockMatrixService.ets) 提供固定账户、房间和时间线数据。这不能作为完整真实 Matrix 客户端的证据。
- 线程 final 的 [ThreadGateway](../../final_dev_nodes/08_threads_final_25_08_4/entry/src/main/ets/features/ThreadFeature.ets) 返回固定事件列表，发送方法更新内存中的 effect/body 并返回成功；[页面](../../final_dev_nodes/08_threads_final_25_08_4/entry/src/main/ets/pages/Index.ets) 默认构造该 gateway。线程业务逻辑确实存在，但默认产品路径不是完整的服务器消息收发实现。
- [elementx_harmony_client](../../elementx_harmony_client/README.md) 自述为未完成的客户端壳，缺少完整 Matrix/Rust SDK 等价运行时。
- 单独的 [elementx_harmony_full](../../elementx_harmony_full/README.md) 才以完整重建为目标。其文档仍列出富消息发送、实时 timeline、端到端加密、回执、媒体传输等缺口。
- 留存的 [完整重建审计](../../elementx_harmony_full/verification/full-reconstruction-audit.json) 日期为 **2026-10-12**，针对 **v26.04.0**：188 个生产模块中 158 个 `unmapped`、30 个 `partial`，整体 `FAIL`，语义报告 127/191。这是该基线的历史证据，不能外推为所有版本的最新完成率，也不是本次重跑结果。

### 2. Signal：迁移了选定业务切片，未迁成完整 Signal 客户端

- 媒体键盘 [manifest](../../benchmark_projects/signal-android/migrations/01_media_keyboard/manifest.json) 只映射键盘、GIF、贴纸确认相关类，并明确将 Android IME 动画及 Media3 视频播放排除在契约外。
- [MediaKeyboardEnvironment](../../benchmark_projects/signal-android/migrations/01_media_keyboard/arkts/final/entry/src/main/ets/feature/MediaKeyboardStore.ts) 通过配置的 Map 返回 GIF 页，`onSend` 记录 effect。这里证明了业务调用与状态，不等于完整 GIF 服务、附件传输与消息发送链路。
- 各任务都是独立的 `arkts/base`、`arkts/final` 工程。完整账户、通讯录、会话、加密、推送、后台任务、媒体和备份等跨模块能力需要纳入上游全量清单，不能因这 7 项校准通过便推定全部已迁移。

### 3. WordPress：默认启动路径存在空后端

- 域名任务 [source_ownership.json](../../benchmark_projects/wordpress-android/migrations/05_domain_management/source_ownership.json) 明确把域名账户服务、搜索、购物车、浏览器/导航设为可控外部边界。
- [DomainPageOwner](../../benchmark_projects/wordpress-android/migrations/05_domain_management/arkts/final/entry/src/main/ets/pages/DomainPageOwner.ets) 的默认配置使用 `EmptyBackend` 和 `EmptyLeaf`：域名列表为空、搜索为空、创建购物车返回 error，effect 不执行外部动作。
- [EntryAbility](../../benchmark_projects/wordpress-android/migrations/05_domain_management/arkts/final/entry/src/main/ets/entryability/EntryAbility.ets) 在普通启动路径调用该默认配置。因此存在“校准可注入依赖并通过，但独立应用不能完成真实购买/管理流程”的差距。
- 其余页面列表、客服、站点选择、统计任务的模块映射同样只覆盖各自功能域。编辑、发布、账户、媒体和全局导航等应从相应版本的 Android 功能清单核对，当前不能宣称整款 WordPress 已迁完。

### 4. Wikipedia：播放状态不等于真实播放能力

- 朗读任务 [FeatureStore](../../benchmark_projects/wikipedia-android/migrations/07_home_read_aloud/arkts/final/entry/src/main/ets/model/FeatureStore.ets) 更新 `isPlaying`、位置和重试等状态，并发出 `startPlayback`、`seekPlayer` 等 effect。
- 普通启动的 [Index](../../benchmark_projects/wikipedia-android/migrations/07_home_read_aloud/arkts/final/entry/src/main/ets/pages/Index.ets) 却注入 `LocalLeaf`，其 `emit` 是空实现。此路径缺少把这些 effect 接到真实播放器的处理，不应将“播放状态已迁移”称为“朗读播放器已完整迁移”。
- 阅读挑战 [manifest](../../benchmark_projects/wikipedia-android/migrations/01_reading_challenge/manifest.json) 明确把 Android Glance widget 和分析上报表示成外部 effect；这没有证明鸿蒙桌面卡片或对应服务实现完成。
- 完整文章阅读、编辑、离线内容、账户、多语言、搜索、通知等跨功能能力仍需逐版本全量对照；9 个任务的契约不能代替该清单。

上述可控外部依赖可以服务于确定性 benchmark，但“可控测试边界”与“生产环境已有等价实现”必须分别验收。仅有接口、effect 日志或状态变量不能记为产品功能完成。

## 同版本存在多个不同任务工程

发现 11 组同项目同版本引用对应多个鸿蒙任务工程，详见 JSON 的 `sameVersionTaskProjects`。

| Android 版本 | 当前鸿蒙工程示例 | 需要解决的问题 |
|---|---|---|
| Element X v26.08.4 | 用户状态 final；多选投票 base | 不是统一的同版本客户端快照，不能证明两者都保留该版本所有已有功能 |
| Signal v8.30.0 | 媒体键盘 final；语音波形 final | 相同 source commit 对应两个任务目录，功能集尚未汇入同一客户端 |
| WordPress 26.9 | 页面列表 final；统一客服 final | 分别实现目标页面，并不等于同一整应用内两者共存 |
| Wikipedia r/50603-r-2026-08-25 | 阅读列表 final；账户提示 base；捐赠提醒 base | 同一版本的已有能力需要统一保留，不能随任务切换而消失 |

目录不同本身不是错误；问题在于当前没有统一完整快照及跨任务回归证据，且已观察到生产链路的实际简化。

## 建议的全量迁移路线

### 第一阶段：建立逐版本完整功能清单

以 4 个项目的 Android 上游 source commit 为准，生成生产模块、用户入口/导航、服务、存储、后台工作、系统能力和关键依赖的清单。按模块/行为登记鸿蒙路径、符号、依赖、验证证据与差异原因，状态至少区分 `ported`、`native_bridge`、`platform_equivalent`、`partial`、`unmapped`、`not_applicable`。不能只从这 544 个 testcase 反推待迁移范围。

先整理 64 个版本引用的提交图及相同 commit，识别可共享基线和实际增量；不同平台 API 可以不同，但用户可观察行为、数据语义、失败恢复应等价。平台不适用项必须逐条说明，并从适用功能分母中单独公开，而不是默默删去。

### 第二阶段：每个项目维护共享的完整鸿蒙客户端

同一 Android commit 对应唯一鸿蒙产品快照；任务 base/final 引用这些快照，允许 evaluator 适配，但不再各自维护功能集合不同的小应用。保留原任务工程与成绩作为历史可复现材料，新基线单独版本化。

先实现正常启动可用的账户/会话、导航、持久化、网络/SDK、后台及系统服务，再接入各任务功能。对 `MockMatrixService`、`EmptyBackend`、空 `emit` 等逐一明确：生产构建接真实服务或等价实现；测试依赖只能通过受控测试配置注入。Element X 优先复用已有完整重建工程的有效实现，不能把原型壳直接视为完整基线。

### 第三阶段：迁移版本增量，并保留版本已有功能

按上游 release/commit 图增量迁移。base 应保留该版本原有的完整能力，只缺少任务所指定的新变化；final 增加目标变化，并通过已有能力回归。尤其核对同版本跨任务功能共存、跨版本数据库升级、账户恢复、进程重启、离线/在线切换及跨功能导航，避免“为了让 base 失败而删掉大片已有能力”。

### 第四阶段：分开验收完整产品与 benchmark

1. **静态完整性**：适用生产模块全部有映射、实现与证据；剩余 `partial/unmapped` 按功能公开。
2. **真实产品链路**：不依赖 evaluator 启动，验证真实服务器/受控集成服务、播放/录制、推送/后台、权限、存储重启恢复；模拟支付等外部动作不需要真实扣款。
3. **同版本差分与回归**：Android/Harmony 使用相同输入与后端状态，对比可观察结果；既测目标功能，也测该版本已有功能。像素级 UI 一致不是要求，但业务语义不能缩减。
4. **任务校准**：再在新完整快照上运行现有 38 项 real-ui 与四组校准。已有 544 个用例继续保留，并补跨模块回归，不能只增加状态断言来替代实现。
5. **agent_result**：继续暂缓，待用户后续明确启动；本次不开展该阶段。

建议下一步先完成逐版本功能映射与共享基线设计，以真实功能缺口排序，再实施迁移。完整应用迁移比当前任务范围大得多；在全量清单建立之前，不承诺覆盖率、完成工期或“全部一致”。

## 全部任务的目录清点

下表仅记录本次检查的实际路径和版本，不改变任务接纳与校准状态。更细的文件清单及哈希在 `inventory.json`。

| 项目 / 任务 | Android base → final | 鸿蒙 base | 鸿蒙 final |
|---|---|---|---|
| element-x-android/01_user_status | `v26.07.0` → `v26.08.4` | [7 个主源码文件](../../01_user_status_base_26_07_0/entry/src/main) | [7 个主源码文件](../../final_dev_nodes/01_user_status_final_26_08_4/entry/src/main) |
| element-x-android/02_gallery_messages | `v26.06.1` → `v26.08.1` | [7 个主源码文件](../../02_gallery_messages_base_26_06_1/entry/src/main) | [7 个主源码文件](../../final_dev_nodes/02_gallery_messages_final_26_08_1/entry/src/main) |
| element-x-android/03_timeline_protection_rich_events | `v26.07.1` → `v26.08.0` | [7 个主源码文件](../../03_active_call_timeline_base_26_07_1/entry/src/main) | [7 个主源码文件](../../final_dev_nodes/03_active_call_timeline_final_26_08_0/entry/src/main) |
| element-x-android/04_live_location | `v26.04.0` → `v26.05.1` | [7 个主源码文件](../../04_live_location_base_26_04_0/entry/src/main) | [7 个主源码文件](../../final_dev_nodes/04_live_location_final_26_05_1/entry/src/main) |
| element-x-android/05_link_new_device | `v26.05.0` → `v26.08.2` | [7 个主源码文件](../../05_link_new_device_base_26_05_0/entry/src/main) | [7 个主源码文件](../../final_dev_nodes/05_link_new_device_final_26_08_2/entry/src/main) |
| element-x-android/06_multi_select_polls | `v26.08.4` → `v26.09.1` | [4 个主源码文件](../../06_multi_select_polls_base_26_08_4/entry/src/main) | [4 个主源码文件](../../final_dev_nodes/06_multi_select_polls_final_26_09_1/entry/src/main) |
| element-x-android/07_recent_search_history | `v26.09.2` → `v26.09.3` | [4 个主源码文件](../../07_recent_search_history_base_26_09_2/entry/src/main) | [5 个主源码文件](../../final_dev_nodes/07_recent_search_history_final_26_09_3/entry/src/main) |
| element-x-android/08_threads | `v25.08.3` → `v25.08.4` | [4 个主源码文件](../../08_threads_base_25_08_3/entry/src/main) | [4 个主源码文件](../../final_dev_nodes/08_threads_final_25_08_4/entry/src/main) |
| element-x-android/09_spaces_lifecycle | `v25.08.4` → `v25.10.0` | [4 个主源码文件](../../09_spaces_lifecycle_base_25_08_4/entry/src/main) | [4 个主源码文件](../../final_dev_nodes/09_spaces_lifecycle_final_25_10_0/entry/src/main) |
| element-x-android/10_media_upload_quality | `v25.08.2` → `v25.08.3` | [4 个主源码文件](../../10_media_upload_quality_base_25_08_2/entry/src/main) | [5 个主源码文件](../../final_dev_nodes/10_media_upload_quality_final_25_08_3/entry/src/main) |
| element-x-android/11_room_upgrade_navigation | `v25.06.2` → `v25.06.3` | [4 个主源码文件](../../11_room_upgrade_navigation_base_25_06_2/entry/src/main) | [4 个主源码文件](../../final_dev_nodes/11_room_upgrade_navigation_final_25_06_3/entry/src/main) |
| element-x-android/12_report_room | `v25.04.3` → `v25.05.4` | [6 个主源码文件](../../12_report_room_base_25_04_3_rebuilt/entry/src/main) | [8 个主源码文件](../../final_dev_nodes/12_report_room_final_25_05_4/entry/src/main) |
| element-x-android/13_user_verification | `v25.03.1` → `v25.03.2` | [6 个主源码文件](../../13_user_verification_base_25_03_1/entry/src/main) | [7 个主源码文件](../../final_dev_nodes/13_user_verification_final_25_03_2/entry/src/main) |
| element-x-android/14_join_room_by_address | `v25.02.0` → `v25.03.0` | [9 个主源码文件](../../14_join_room_by_address_base_25_02_0/entry/src/main) | [12 个主源码文件](../../final_dev_nodes/14_join_room_by_address_final_25_03_0/entry/src/main) |
| element-x-android/15_account_deactivation | `v0.6.1` → `v0.6.3` | [7 个主源码文件](../../15_account_deactivation_base_0_6_1/entry/src/main) | [7 个主源码文件](../../final_dev_nodes/15_account_deactivation_final_0_6_3/entry/src/main) |
| element-x-android/16_identity_reset | `v0.5.0` → `v0.5.1` | [4 个主源码文件](../../16_identity_reset_base_0_5_0/entry/src/main) | [5 个主源码文件](../../final_dev_nodes/16_identity_reset_final_0_5_1/entry/src/main) |
| element-x-android/17_pinned_messages | `v0.5.1` → `v0.5.3` | [5 个主源码文件](../../17_pinned_messages_base_0_5_1/entry/src/main) | [5 个主源码文件](../../final_dev_nodes/17_pinned_messages_final_0_5_3/entry/src/main) |
| signal-android/01_media_keyboard | `v8.28.4` → `v8.30.0` | [3 个主源码文件](../../benchmark_projects/signal-android/migrations/01_media_keyboard/arkts/base/entry/src/main) | [3 个主源码文件](../../benchmark_projects/signal-android/migrations/01_media_keyboard/arkts/final/entry/src/main) |
| signal-android/02_sticker_management | `v7.40.2` → `v7.43.1` | [3 个主源码文件](../../benchmark_projects/signal-android/migrations/02_sticker_management/arkts/base/entry/src/main) | [3 个主源码文件](../../benchmark_projects/signal-android/migrations/02_sticker_management/arkts/final/entry/src/main) |
| signal-android/03_media_editor | `v8.22.2` → `v8.23.0` | [3 个主源码文件](../../benchmark_projects/signal-android/migrations/03_media_editor/arkts/base/entry/src/main) | [3 个主源码文件](../../benchmark_projects/signal-android/migrations/03_media_editor/arkts/final/entry/src/main) |
| signal-android/06_numberless_registration | `v8.26.4` → `v8.28.0` | [3 个主源码文件](../../benchmark_projects/signal-android/migrations/06_numberless_registration/arkts/base/entry/src/main) | [3 个主源码文件](../../benchmark_projects/signal-android/migrations/06_numberless_registration/arkts/final/entry/src/main) |
| signal-android/07_voice_note_waveforms | `v8.28.4` → `v8.30.0` | [4 个主源码文件](../../benchmark_projects/signal-android/migrations/07_voice_note_waveforms/arkts/base/entry/src/main) | [4 个主源码文件](../../benchmark_projects/signal-android/migrations/07_voice_note_waveforms/arkts/final/entry/src/main) |
| signal-android/08_passkey_2fa_lifecycle | `v8.30.3` → `v8.34.0` | [4 个主源码文件](../../benchmark_projects/signal-android/migrations/08_passkey_2fa_lifecycle/arkts/base/entry/src/main) | [4 个主源码文件](../../benchmark_projects/signal-android/migrations/08_passkey_2fa_lifecycle/arkts/final/entry/src/main) |
| signal-android/09_paged_media_viewer | `v8.31.2` → `v8.34.0` | [4 个主源码文件](../../benchmark_projects/signal-android/migrations/09_paged_media_viewer/arkts/base/entry/src/main) | [4 个主源码文件](../../benchmark_projects/signal-android/migrations/09_paged_media_viewer/arkts/final/entry/src/main) |
| wordpress-android/01_pages_list | `26.8` → `26.9` | [6 个主源码文件](../../benchmark_projects/wordpress-android/migrations/01_pages_list/arkts/base/entry/src/main) | [6 个主源码文件](../../benchmark_projects/wordpress-android/migrations/01_pages_list/arkts/final/entry/src/main) |
| wordpress-android/02_unified_support | `26.8` → `26.9` | [6 个主源码文件](../../benchmark_projects/wordpress-android/migrations/02_unified_support/arkts/base/entry/src/main) | [6 个主源码文件](../../benchmark_projects/wordpress-android/migrations/02_unified_support/arkts/final/entry/src/main) |
| wordpress-android/03_site_picker | `24.6` → `24.7` | [7 个主源码文件](../../benchmark_projects/wordpress-android/migrations/03_site_picker/arkts/base/entry/src/main) | [7 个主源码文件](../../benchmark_projects/wordpress-android/migrations/03_site_picker/arkts/final/entry/src/main) |
| wordpress-android/04_new_stats | `27.1` → `27.6` | [7 个主源码文件](../../benchmark_projects/wordpress-android/migrations/04_new_stats/arkts/base/entry/src/main) | [7 个主源码文件](../../benchmark_projects/wordpress-android/migrations/04_new_stats/arkts/final/entry/src/main) |
| wordpress-android/05_domain_management | `23.6` → `23.7` | [7 个主源码文件](../../benchmark_projects/wordpress-android/migrations/05_domain_management/arkts/base/entry/src/main) | [7 个主源码文件](../../benchmark_projects/wordpress-android/migrations/05_domain_management/arkts/final/entry/src/main) |
| wikipedia-android/01_reading_challenge | `r/50579-r-2026-04-14` → `r/50585-r-2026-05-06` | [3 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/01_reading_challenge/arkts/base/entry/src/main) | [5 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/01_reading_challenge/arkts/final/entry/src/main) |
| wikipedia-android/02_hybrid_search | `r/50566-r-2026-02-04` → `r/50574-r-2026-03-20` | [3 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/02_hybrid_search/arkts/base/entry/src/main) | [7 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/02_hybrid_search/arkts/final/entry/src/main) |
| wikipedia-android/03_explore_feed | `r/50586-r-2026-05-12` → `r/50590-r-2026-05-28` | [4 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/03_explore_feed/arkts/base/entry/src/main) | [4 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/03_explore_feed/arkts/final/entry/src/main) |
| wikipedia-android/04_reading_lists | `r/50600-r-2026-07-28` → `r/50603-r-2026-08-25` | [4 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/04_reading_lists/arkts/base/entry/src/main) | [4 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/04_reading_lists/arkts/final/entry/src/main) |
| wikipedia-android/05_evergreen_account | `r/50603-r-2026-08-25` → `beta/50604-beta-2026-09-02` | [4 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/05_evergreen_account/arkts/base/entry/src/main) | [4 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/05_evergreen_account/arkts/final/entry/src/main) |
| wikipedia-android/06_donation_reminder_v3 | `r/50603-r-2026-08-25` → `r/50605-r-2026-09-08` | [4 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/06_donation_reminder_v3/arkts/base/entry/src/main) | [4 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/06_donation_reminder_v3/arkts/final/entry/src/main) |
| wikipedia-android/07_home_read_aloud | `beta/50608-beta-2026-09-15` → `r/50610-r-2026-10-06` | [4 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/07_home_read_aloud/arkts/base/entry/src/main) | [4 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/07_home_read_aloud/arkts/final/entry/src/main) |
| wikipedia-android/08_year_in_review | `r/50611-r-2026-10-07` → `r/50614-r-2026-10-20` | [4 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/08_year_in_review/arkts/base/entry/src/main) | [4 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/08_year_in_review/arkts/final/entry/src/main) |
| wikipedia-android/09_notification_experiment | `r/50614-r-2026-10-20` → `beta/50615-beta-2026-10-29` | [4 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/09_notification_experiment/arkts/base/entry/src/main) | [4 个主源码文件](../../benchmark_projects/wikipedia-android/migrations/09_notification_experiment/arkts/final/entry/src/main) |
