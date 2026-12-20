# Element X 共享客户端

完整迁移实施中；不是全量验收，不替换已接纳任务绑定，不开始 `agent_result`。

本基线严格对照 Android `v0.5.0` / `5a2d19f7f25f470dc0b2a80b1aca2f2f8700f7a6`。完整源码在 `_sources/elementx-baseline-v050`；使用原版 Gradle 8.9 wrapper、JDK 17、API 34 构建完整 `gplayDebug`。LFS 测试截图/文档/测试媒体当前为指针，未用于产品构建，不声称完整 Android 测试资源验收。后续版本不得从现有 v26.04.0 候选客户端倒灌到此版。

该版本使用 Matrix Android SDK 0.2.34，其完整原生源码提交为 `d65e33ca6af52bbdb55e77f84bf650788486eb28`。保留原 SDK 的加密、SQLite、同步、OIDC、媒体等依赖，OHOS 采用同版本 Android rustls 配置。完整库已在 x86_64/ARM64 编译；x86_64 已通过 1136 个符号、390 个校验、5 个 ABI 合同以及真实 HTTPS/登录发现/SQLite 重开的诊断应用验证。ARM64 还没有真机运行证据。

产品目录 `harmony` 已接入完整 SDK 的原生异步适配，包含创建、登录方式发现、密码登录、会话恢复、用户身份、登出和关闭；每次进程首次使用都会检查完整 ABI 合同及源提交。会话序列化使用系统 Asset 加密存储，按服务器 SHA-256 隔离别名和 SQLite 路径；密码不写日志。当前原生 UI 已接入服务器选择、账户入口、真实 SDK 房间列表/搜索、加密私密房间创建、邀请、成员退出和房间元数据管理。真实服务验收见文末；时间线、媒体、通话、账户安全和完整设置仍在继续实施，不代表完整客户端验收。

构建与验证入口：

- `build_android.py --evidence <目录>`：共享构建锁内构建完整 Android 对照包，记录版本、日志和产物哈希。
- `prepare_harmony.py --build-report <完整 SDK 报告> --evidence <目录>`：准备固定版本原生库、390 个校验和 5 个合同，编译平台适配。
- `python scripts/build_runtime_arkts.py --project clients/element-x-android/harmony --record-sources`：构建并绑定全部源码及原生库哈希。
- `python scripts/capture_client_snapshot.py --project clients/element-x-android/harmony --output <新审计目录>`：校验后归档源码与 HAP。
- `tests/onboarding_regression.py --evidence <新目录>`：可见原生控件操作、真实服务器发现和关闭重开；不登录账户。

证据在 `audits/native_dependency_migration_20261210`。原生适配与初始产品构建已通过；onboarding-v1 键盘遮挡和 v2 已关闭输入法调用报错均保留失败记录，后续 rooms-v2 的发现和重开回归通过，但尚遗漏原版滑动同步预检，不能当作行为等价验收。不得把诊断包成功或产品构建成功当作全量客户端迁移完成。

### 正式生产 HAP 重建（2026-12-14 · 工单 ②）

旧回执 HAP `c6c156886ed945d4721f7913eb8d6fbefc7ce5040666fd591126692b9a61561b` 仅匹配当时 22/27 输入；当前树在桥接/UI/适配库上已前进，不得用旧文件覆盖新实现。已用锁定 `matrix-sdk-ffi` 0.2.34（`d65e33ca…`）与当前 `matrix_bridge.cpp` 重建双 ABI `libmatrixclient.so`，再 `build_runtime_arkts.py --record-sources` 产出正式未签名 HAP。

- 新生产 HAP SHA-256：`517e6745ec88f23aa72e93c8afd98970c9d0db4a761bf0a89a0cbc1ef5bb18c4`
- 回执输入匹配：**28/28**（相对旧 27 项，多了树内 `integration-source-binding.json` 元数据；生产包名仍为 `io.element.x.harmony.baseline`，默认 `https://matrix.org`）
- 证据：`audits/native_dependency_migration_20261210/elementx-rebuild-formal-v1/`
- 设备 `127.0.0.1:15555` 当时不可用，**未**重跑 onboarding/登录/媒体矩阵；不宣称行为回归刷新
- `agentResult=false`；`taskBindingsChanged=false`；无 BENCH-01

后续已加入原 SDK SyncService 的构建/启动/停止与 Room 对象列表、名称、主题、加密状态和成员状态读取；ArkTS 新增真实房间列表和搜索。原生适配 v3 编译通过，产物哈希见对应报告。账户登录后的原生集成仍未验证，不能据此宣称同步/加密链路通过。

完整 Android v0.5.0 gplayDebug 已构建成功（2738 项 Gradle 任务），`elementx-android-v1/report.json` 记录源码、变体与全部 ABI 产物哈希。双端原生兼容性检查分别在 `elementx-android-compatibility-v1` 与 `elementx-compatibility-v1` 通过：当前 matrix.org 不提供本版要求的旧版 sliding sync，两端均拒绝继续。鸿蒙已补齐原版新登录的 serverNameOrHomeserverUrl/requiresSlidingSync、恢复的直接 homeserverUrl、自动备份/交叉签名配置和按服务器隔离的 Asset 数据库密钥。双 ABI 产品快照为 `elementx-source-client-config-v1`（HAP d7c8e866f68f9d2b90ad20ec7dea1c77552a82e5d40cb6fdad3017cc5d93035b）。兼容服务器上的真实登录、加密数据库重开、同步和房间操作仍待验证；此检查不表示全量完成。


## 真实 Matrix 服务与账户/房间回归（2026-12-10）

Windows 上已构建未改动的 Dendrite v0.15.2、sliding-sync v0.99.19，使用独立 PostgreSQL 17.12 数据库；仅监听回环地址，禁用开放注册/联邦，账户凭据、签名密钥和访问令牌保存在私有服务目录。安装、构建、配置证据分别见 matrix-services-build-v1、matrix-postgres-install-v1、matrix-account-install-v1。集成包只改独立包名和精确回环地址的传输策略，SDK 与产品逻辑保持一致，绑定差异和两种 ABI 哈希均归档。

`elementx-account-rooms-v2/report.json` 全流程通过：错误密码拒绝、真实密码登录、Asset 会话与加密 SQLite 冷启动恢复、SDK 创建仅邀请可加入的 Megolm 加密房间、改名/主题、邀请 Bob、退出房间、注销后冷启动匿名。房间属性和成员状态均由独立真实服务器读回确认。集成 HAP SHA-256 `61aa6f0b2ab7983877ac94e7fbe77c37a4372917f8e9846cd8bc64116960268a`。

v1 发现注销原生崩溃，保留完整崩溃证据：桥接误把 `Client.logout -> Option<String>` 当成 void future。已按原版生成绑定改用 rust_buffer future 并解析可选地址。新增 `tests/adapter_contract.py` 对照固定 Android 绑定检查静态调用和异步返回类型，包含能检出原始注销错误的回归断言。鸿蒙已将 SDK 返回的 HTTPS 注销地址交给系统浏览器。隔离测试包验证了密码账户的本地注销、切号、冷启动隔离、第二次注销及无浏览器跳转。OIDC 服务端注销仍待设备回归。[设备报告](../../audits/native_dependency_migration_20261210/elementx-oidc-logout-password-regression-20261215-v1/report.json) · [包与源码对照](../../audits/native_dependency_migration_20261210/elementx-oidc-logout-password-regression-20261215-v1/source-binding.json)

Android 原版已通过相同服务器的发现与密码认证，并出现真实设备验证完成页；后续 onboarding、冷启动、房间与收发对照继续推进。鸿蒙时间线已接入 SDK 监听、增量列表、历史分页和原版加密发送队列，正在设备回归；此处不提前登记通过。完整客户端与 30 个接受版本的迁移仍未完成。


### 时间线和原版 Android 联通进展

`elementx-android-account-v5` 通过原版设备的真实初始同步、邀请列表和冷启动会话恢复；v4 的旧断言误把设置中页面的 Chats 标题当成完成，已用 post-validation.json 明确否定其验收资格。`elementx-android-chat-v3` 通过原生接受邀请、解密鸿蒙消息、发送加密回复及重启后再次解密；源码/原始 APK 哈希未改。鸿蒙 v5/v6/v7 均有服务端密文与原生解密 Android 回复证据，但其后续冷启动导航或编辑步骤失败，不能把整轮登记通过。

生产桥接已接入真正的 SDK Timeline 监听、完整列表 diff、分页、发送队列、编辑、回复、回应与撤回。首次时间线测试 v2 暴露回调 vtable 应传持久指针而非结构体值，已修复并将原版 UniFFI 宏与签名检查纳入构建前检查。v3 暴露长事件列表挤走输入区，现使用独立滚动列表与固定输入区；输入法改为 RESIZE，测试识别实际 KeyboardCanvas 后才收起。消息操作和后续冷启动仍在补回归。

每次新登录现使用独立随机数据库目录及 Asset 密钥，会话与目录绑定放在同一 Asset 记录中，保持旧会话读取兼容；注销/未登录关闭后移除对应数据库密钥。新格式冷启动登录已进入原生测试；跨账户切换与完整安全恢复矩阵尚未验收。可见房间名需随 SDK 同步刷新，已在视觉检查后修复。

仍缺完整事件语义/富文本/媒体/成员管理/验证恢复/推送/通话等功能；通用 Room event 展示只是当前未完成的事件映射，不能作为已迁移全部消息类型的依据。未开始 agent_result，未接回任何任务绑定。


时间线持续回归：`elementx-timeline-native-v11` 已验证真实双端加密消息、编辑、回应、引用回复、撤回、重新打开、分页和冷启动解密；同轮 `elementx-android-chat-v7` 原版 APK 收发及冷启动解密通过。冷历史修复按 pinned Android 的 `RoomSyncSubscriber` / `RoomListItem.fullRoomWithTimeline` 接入房间订阅、完整状态和 20 条时间线，而非依靠独立 REST 内容重建。成员移除与服务端封禁也成功，但封禁后的原生列表同步尚未完成就被测试断言，v11 整体仍为失败；后续 v12 等待同步再验证成员管理、重新邀请和跨账户冷启动。

会话故障边界另补：恢复时缺失加密数据库密钥明确失败且不生成替代密钥；新登录凭据无法持久化时撤销该会话并关闭存储；已有持久会话禁止被第二次登录覆盖。生产 ArkTS 类的 4 项故障注入回归见 `elementx-session-storage-v1.log`，不能代替 OS 故障实测。完整产品及 30 个版本仍未验收。


`elementx-timeline-native-v17` 与 `elementx-android-chat-v13` 均通过。鸿蒙 HAP SHA-256 `e2b3f611dc3a3d7c273fe8f64373580d346b687699de9f6757388496cb9e3438`。除真实双端加密收发和冷启动解密外，本轮已验证消息编辑、反应、带上下文回复、撤回及服务端密文事件、时间线重开、成员踢出/封禁/解封、注销持久化、跨账户冷恢复、邀请接受与普通成员权限控制。生产输入框使用 TextAreaController.stopEditing，在发送和打开消息操作前释放编辑焦点，避免键盘恢复挤压时间线。v15 视口失败、v16 测试交接文件误指向自身的失败均保留；v17 没有删减动作链路。

上述证据只对应当前锁定首版的这些功能。加密图片/语音/富文本/文件鸿蒙单端与 Android 双端已有切片；验证恢复、通话、推送/后台、全部设置及后续版本仍待迁移；没有完整客户端验收、任务重绑或 agent_result。

### 媒体 / 恢复 / 推送进展（2026-12-11）

`elementx-media-native-v3`：**部分失败保留**（下载/渲染未完成）。**`elementx-media-native-v4/v5` 通过**：加密发送、`get_media_file`+persist、`file://` 渲染、冷启动解密。

**`elementx-media-android-dual-v7` + `elementx-android-media-v7` 通过**（v1–v6 失败保留）：鸿蒙邀请 Bob、加密图片发送/下载渲染、服务端仅密文；原版 Android 接受邀请、以 `content-desc=Image` 解密（2×2 夹具放大呈色块属预期）、媒体查看器 Save/Share、冷启动再解密。HAP SHA-256 `6d156587f9e180fcce8e25b79c9725775e847f5fd04612ef0d09def958efeaea`。`agentResult=false`。

`elementx-file-native-v1/v2` 失败保留（共享 hdc 前台抢占 / 发送无回显）。**`elementx-file-native-v3` 通过**：原生 `send_file` 加密文件发送、下载渲染、冷启动解密；独立服务端仅见 `m.room.encrypted`。HAP SHA-256 `162669ed57c3af4d73eb12097620e390e89ec55dd9b4a6140852eebb80f5eeb0`。agentResult=false。

**`elementx-file-android-dual-v4` + `elementx-android-file-v4` 通过**（v1–v3 失败保留：房间 topic 误入密文断言 / 时间线未同步 Bob / `Load earlier` 离开 live 边沿）：鸿蒙邀请 Bob、`send_file` 加密发送/下载渲染、服务端仅密文；原版 Android 接受邀请、解密 `native-test.txt`、文件查看器 Open with/Save/Share、冷启动再解密。HAP SHA-256 `162669ed57c3af4d73eb12097620e390e89ec55dd9b4a6140852eebb80f5eeb0`。`agentResult=false`。

**`elementx-voice-native-v1` 通过**：原生 `send_voice_message` 加密语音发送、下载渲染、冷启动解密；独立服务端仅见 `m.room.encrypted`。顺带修正 UniFFI `Duration` 解码（seconds+u32 nanos）。HAP SHA-256 `4d2f911aa2dc6377506811456200b198b3e6648379be414bc465ff3b942069f1`。agentResult=false。

**`elementx-voice-android-dual-v2` + `elementx-android-voice-v2` 通过**（v1 失败保留：richtext-v5 HAP 的 Send rich 把 Send voice 挤出视口）：鸿蒙邀请 Bob、`send_voice_message` 加密发送/下载渲染、服务端仅密文；原版 Android 接受邀请、以 `content-desc=Voice message` 解密、Play 控件、冷启动再解密。HAP SHA-256 `4d2f911aa2dc6377506811456200b198b3e6648379be414bc465ff3b942069f1`。`agentResult=false`。

**`elementx-richtext-native-v5` 通过**（v1–v4 失败保留：hdc 掉线 / 启动抢占 / 按钮越界 / RichText Web 遮挡）：原生 `message_event_content_from_html` 加密富文本发送、时间线解密展示 `formattedBody` HTML、冷启动解密；独立服务端仅见 `m.room.encrypted`。HAP SHA-256 `6d156587f9e180fcce8e25b79c9725775e847f5fd04612ef0d09def958efeaea`。agentResult=false。

**`elementx-richtext-android-dual-v2` + `elementx-android-richtext-v2` 通过**（v1 失败保留：`--handoff-out` 与 evidence `handoff.json` 同路径断言）：鸿蒙邀请 Bob、`message_event_content_from_html`/`Send rich` 加密发送、服务端仅密文；原版 Android 接受邀请、解密渲染 `Native rich text v1 with emphasis`（仅存于 HTML `formatted_body`，非 plain body）、冷启动再解密。HAP SHA-256 `6d156587f9e180fcce8e25b79c9725775e847f5fd04612ef0d09def958efeaea`。`agentResult=false`。

`elementx-recovery-native-v2` **通过**：`encryptionStatus` / `enableRecovery` / `recover` 原生 UI + 服务端交叉签名备份（v1 失败保留）。

**`elementx-recovery-android-dual-v7` + `elementx-android-recovery-v7` 通过**（v1–v6 失败保留：空 account_data 污染 / settle 超时 / 断言漏 `Device verified` / 系统通知权限未到 Chats / 证据目录竞态删目录 / 进程中断）：鸿蒙 `enableRecovery`、同端 recover-before-handoff、handoff recovery key；原版 Android 同账户登录 → Enter recovery key → **`Device verified`** → Chats → 冷启动仍会话、不再索要 recovery key。HAP SHA-256 `df88541d0311a6f27a54d374fd742b156bd0ecad80ef7a9d5d8c5c96ed3bc262`。`agentResult=false`。

**首版消息媒体 + recovery Android 双端已关闭**（image/voice/richtext/file/recovery）。

`elementx-push-native-v1` 失败保留（Dendrite 拒绝 `http://` push gateway）。**`elementx-push-native-v2` 通过**：原生 Notifications 注册/注销 HTTP pusher（`Client.set_pusher` / `delete_pusher`），独立 `GET /pushers` 核实；网关为 HTTPS stub（无 OS 推送投递、无后台唤醒）。HAP SHA-256 `77227892bf349a49fed96c764931791214c5004bddd2940a7e6cdd4896fd0de9`。agentResult=false。

`elementx-call-native-v1` 失败保留（断言明文 `m.call.notify`；E2EE 房间为密文）。**`elementx-call-native-v2` 通过**：`send_call_notification_if_needed` + `has_active_room_call` 原生 UI、服务端仅见 `m.room.encrypted`、时间线解密为 Call started；另含 `deviceId` 身份展示。**不是** Element Call WebView / RingRTC / VoIP 媒体。HAP SHA-256 `04008fd61d5445d16e480d23613e554c29d74bf3204475c33ef6640e75dd3846`。agentResult=false。

`elementx-settings-native-v1/v2` 失败保留（工具栏裁切 / observer device 误比对）。**`elementx-settings-native-v3` 通过**：Settings 展示 userId/deviceId（`GET /devices` 核实）并 `set_display_name`（`GET /profile` 核实）。**不是**完整 Element 设置面。HAP SHA-256 `2a4cd856625481e6a54910baf3cbbe1dc171c782875acb23f9ef06a9fe81a2b6`。agentResult=false。

`elementx-settings-native-v4/v5/v6` **失败保留**：已扩展原生 Settings 读取通知规则 + Active session deviceId（`GET /devices` 核实）。但对本地 Dendrite 的规则写入被阻断——homeserver 的 `pushrules/.../enabled|actions` 拒绝 Matrix 规范体（`M_BAD_JSON`：不能把 bool/array unmarshal 成 `pushrules.Rule`），而 SDK 0.2.34 按规范发送；未伪造服务端。`blocker=dendrite-pushrules-non-spec-json`。

### 首版剩余 blocker（勿过度宣称）

已有证据切片（账户/房间、时间线、加密图片/文件/语音/富文本、恢复含 Android dual、HTTP pusher 注册、call notify stub、身份 display name）**不等于**完整首版客户端或任务验收；`agentResult` 保持 false。

仍未验收：
1. OS 推送投递 / 后台同步（不仅是 `set_pusher`）
2. SAS 设备验证已补齐鸿蒙接收、接受及确认流程。Android v0.5.0 发起后，鸿蒙明确接受，双端分别确认同样的七个表情并完成验证。反向发起、拒绝、取消和超时待继续核验。[双端互验证据](../../audits/native_dependency_migration_20261210/elementx-sas-dual-device-20261215-v4/report.json) · [鸿蒙双会话证据](../../audits/native_dependency_migration_20261210/elementx-sas-responder-device-20261215-v6/report.json)
3. Element Call WebView / 真实 VoIP 媒体（RingRTC 不复用；call notify stub 不算通话）
4. 更多消息类型（首版 image/voice/richtext/file 鸿蒙+Android 双端已关闭；完整编辑器/提及/反应以外的类型等仍缺）
5. 完整设置与账户安全面（通知规则写入受本机 Dendrite pushrules JSON 非规范阻断；会话列表/忽略用户等仍缺）
6. OIDC 登录、浏览器端点实际注销、跳转失败及重试的设备对照
7. 全版本矩阵 / 任务重绑
8. Android 双端对照：chat/timeline（`elementx-android-chat-v13`）、encrypted image（`elementx-android-media-v7`）、encrypted voice（`elementx-android-voice-v2`）、encrypted richtext（`elementx-android-richtext-v2`）、encrypted file（`elementx-android-file-v4`）、**recovery（`elementx-android-recovery-v7`）** 已关闭；push/call/settings 仍无对等 Android 原生证据



## 2026-12-16 现代 SDK 与关联设备组件

任务 `05_link_new_device` 使用原始 `state_tests/elementx-state-test5-link-new-device.yaml`，base Android26.05.0/SDK26.05.6，final Android26.08.2/SDK26.08.19。`prepare_harmony.py` 已按精确版本选择独立 `native/matrix_bridge_modern.cpp`，旧版产品桥保留。现代桥使用u64对象ABI与SqliteStoreBuilder，另由 `matrix_link_modern.inc` 调用真实SDK grant QR、回调、确认码和取消；不生成模拟验证码、ownerAuth或完成结果。`tests/modern_adapter_contract.py --sdk-version <26.05.6|26.08.19>` 对照官方Kotlin绑定验证签名、future类型、回调布局与版本record差异。

`platform/OwnerVerification.ets` 按冻结原版选择系统userIAM、Asset保护的应用PIN、可靠确认均未配置后的立即解锁；最后分支明确 no_security_configured / authenticationPerformed=false，未知查询失败不放行，不修改系统凭据。`ProtectedPin.ets` 使用平台PBKDF2和Asset保存校验记录与三次失败计数，属于平台等价实现，不宣称原版算法字节一致。`platform/LinkNewDevice.ets` 是final平台flow。真实SDK OAuth登录、Asset/SQLite冷恢复、SDK恢复秘密初始化已通过final设备组件；两版现代SDK的QR授权/新登录桥和错误枚举已按官方版本绑定并编译。final真实SDK QR协议组件已通过实际确认码、OAuth设备授权、加密秘密传递、peer VERIFIED、独立设备/签名链与peer冷恢复；实际SDK QR→系统PixelMap→native二进制解码后的配对也已整轮通过，含受保护应用PIN正确/取消/并发、失败计数跨冷重启、第三错锁定与明确确认后的真实SDK注销/owner会话冷恢复缺席，peer会话隔离保留。无安全配置分支仍明确authenticationPerformed=false；未更改系统PIN。该证据不启动房间同步，相机实际采集/扫码、base QR、完整多账户logoutAll和原任务四向仍未验收。完整设置页集成进行中。现代桥未迁移操作明确失败，不代表现代版完整产品兼容。完整进度见 [本轮记录](../../docs/parallel-elementx-20261216.md)，证据在 `audits/elementx_modern_20261216`；失败、编译、host运输契约与原生组件设备报告分别保留，不能相互替代。
