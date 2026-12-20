# Signal 共享客户端

完整迁移实施中；不是全量验收，不替换已接纳任务绑定，不开始 `agent_result`。

本基线严格对照 Android **v7.40.2** / `556bcda58ae65abbba75bf899a43666ba6d9d427`。完整上游在 `_sources/signal-baseline-v7402-complete`。原版依赖锁定为 libsignal **0.69.1**、RingRTC **2.50.3**、SQLCipher 4.6.0-S1。

## 2026-12-16 并发实施更新

以下历史章节保留各批边界，最新进展见 [Signal 并行记录](../../docs/parallel-signal-20261216.md)。默认客户端仍是首版共享开发基线；任务07的现代 SDK 候选位于隔离 `work/signal-modern-*`，没有将整个应用冒充为已经完成该版本全部功能。

libsignal 0.102.2（任务 base 8.28.4）和 0.103.0（final 8.30.0）均已完成 OHOS x86/ARM 构建及 x86 真机运行环境密码学探针。现代桥使用对应官方头文件、回调所有权和本地协议地址，不再直接套用 0.69.1 的旧 vtable。final 后备 Kyber 双客户端真实加密往返、确认丢失冷重试、同 ratchet 回复通过；base 一次性密钥双向收发及真实历史页面、置顶、归档、冷恢复也通过。两轮均核验双方测试包已卸载。

新增 Chats 入口读取真实加密收发记录，发送正文与 ratchet/outbox 同事务提交；写入失败回滚，重试不复制历史，确认后更新 sent。它尚未覆盖完整联系人、群组、全部附件操作和录音发送，也不等于完整版本或四向任务验收。宿主测试 12 项核心、19 项内容/事务通过；原版 Android 8.30.0 的完整 APK 构建正在进行。`agent_result` 未开始。

## 当前产品目录

`clients/signal-android/harmony/` 已建立共享 Ability / 包名 / 可构建 HAP 骨架（OpenHarmony runtimeOS 23）：

- Bundle：`org.thoughtcrime.securesms.harmony.baseline`
- 版本名：`7.40.2-harmony-scaffold`
- 启动页：本机身份生成、恢复与公钥显示，另保留原生库探针入口。
- 原生：打包双 ABI `libsignal_ffi.so`，经 `libsignalprobe.so` NAPI 做 RFC7748 公钥/共享密钥探针（证明可加载已构建的 OHOS libsignal；**不是**消息 E2E）

构建入口：

```text
python clients/signal-android/prepare_harmony.py --evidence audits/native_dependency_migration_20261210/signal-client-scaffold-v1
python scripts/build_runtime_arkts.py --project clients/signal-android/harmony --record-sources
```

### 脚手架构建证据（2026-12-14 · SIG-01 step 1）

- 未签名 HAP SHA-256：`3f49d79ebeaa6c5a970817ca6497416ff9122fc1d11d930b212963663c1c5493`
- 回执输入：**26** 项（`--record-sources`）
- 证据：`audits/native_dependency_migration_20261210/signal-client-scaffold-v1/`
- libsignal 源报告：`libsignal-sdk-x86-v9`、`libsignal-sdk-arm-v2`；主机 FFI 执行见 `libsignal-native-x86-v1`
- RingRTC / OHAudio 探针仍在独立 harness 归档，尚未接入本产品 Ability
- `agentResult=false`；`fullClientParity=false`；无 VER-01/BENCH-01

## 本机身份（2026-12-15）

鸿蒙通过固定 libsignal 分别生成本机 ACI 与 PNI 身份、签名预密钥及后备 Kyber1024 预密钥。系统 Asset 保存身份与签名预密钥私有记录，后备 Kyber 私有记录使用 Asset 保管的密钥加密落盘。模拟器强停重启读回相同身份和预密钥，后者由各自身份再次验签。设备测试包已卸载。[预密钥设备报告](../../audits/native_dependency_migration_20261210/signal-kyber-device-20261215-v1/report.json)

## 受控注册（2026-12-15）

隔离鸿蒙 HAP 已通过 Android 7.40.2 形状的受控注册。原生界面经过申请验证码、拒绝错误验证码、注册与冷启动。测试核对服务保存的公钥与设备从加密存储还原的公钥，验证账户与 PNI 标识一致。受控服务的 15 项契约回归全部通过，固定验证码供本地集成构建使用。[设备注册报告](../../audits/native_dependency_migration_20261210/signal-registration-device-20261215-v2/report.json) · [服务协议报告](../../audits/native_dependency_migration_20261210/signal-registration-source-mock-20261215/report.json)

鸿蒙为两套身份各保存 100 条 EC 和 100 条 Kyber1024 一次性预密钥。受控服务收到的 400 条公开记录与设备冷启动恢复的批次一致，重复上传保持同一批次。当前上传覆盖隔离构建的 HTTP 接入，Android 原版使用认证 WebSocket，仍需在 Android 设备执行对照。[预密钥上传设备报告](../../audits/native_dependency_migration_20261210/signal-one-time-device-20261215-v4/report.json)

Android 7.40.2 `playProdDebug` 已在隔离模拟器通过受控原生注册。测试包保留固定版注册代码，使用本机 HTTPS 地址、测试信任库和构建时间。客户端实际提交 ACI 与 PNI 两套公钥并连接本机认证消息通道。测试包已卸载。跨 Android 与鸿蒙的设备解密和消息往返仍待回归。[Android 注册与消息通道设备报告](../../audits/native_dependency_migration_20261210/signal-android-controlled-websocket-20261215-v1/report.json) · [本机 WebSocket 协议](../../audits/native_dependency_migration_20261210/signal-websocket-protocol-20261215-v3.log)

鸿蒙通过固定版 libsignal 使用独立测试收件账户的公开预密钥建立发送方会话，强停后恢复加密记录，并确认不重复领取一次性公钥。两套账户分别在独立安装内注册，服务只保留公开材料。34 项构建输入仅有服务回环配置差异。收件方私钥消费、身份信任变化、密文往返及 Android 原版对照仍开放。[鸿蒙独立账户会话回归](../../audits/native_dependency_migration_20261210/signal-independent-recipient-session-20261215-v1/report.json) · [构建输入对照](../../audits/native_dependency_migration_20261210/signal-outgoing-session-source-binding-20261215-v1.json)

鸿蒙可使用已建立的会话发送真实 libsignal 密文。消息信封和推进后的会话状态原子写入加密记录；受控服务模拟确认丢失后，冷启动重发同一信封，收件箱只增加一条。发送方设备回归 14 项，受控协议回归 19 项。收件设备解密、消费私钥和回复仍开放。[发送和冷启动回归](../../audits/native_dependency_migration_20261210/signal-encrypted-outbox-device-20261215-v1/report.json) · [受控消息协议](../../audits/native_dependency_migration_20261210/signal-outbox-source-mock-20261215-v2/report.json)

## 加密文本回归（2026-12-15）

两套鸿蒙安装已通过加密文本往返。收发双方在进程重启后继续使用同一会话，回复未额外领取一次性预密钥。覆盖升级也已验证保存未确认信封、重发相同密文、只投递一次，再在同一会话解密回复。[鸿蒙往返](../../audits/native_dependency_migration_20261210/signal-harmony-shared-ratchet-roundtrip-20261215-v1/report.json) · [覆盖升级](../../audits/native_dependency_migration_20261210/signal-harmony-shared-ratchet-upgrade-20261215-v1/report.json)

使用受控服务时，固定 Android 版已显示鸿蒙发送的明文，再通过原生消息界面回复。鸿蒙解密并确认回复，再次冷启动仍能从本地读回相同明文。回复期间鸿蒙一次性预密钥库存保持不变。该行为登记为 `mock_pass`。[Android 设备报告](../../audits/native_dependency_migration_20261210/signal-android-harmony-roundtrip-20261215-v6/report.json) · [鸿蒙设备报告](../../audits/native_dependency_migration_20261210/signal-android-harmony-roundtrip-20261215-v6/harmony-sender/report.json)

## 覆盖账本

`provenance/` 中 `app/crypto`、`app/registrationv3`、`app/messages`、`app/attachments` 为部分实现，其余 124 个首版域保持未开始。首版规格覆盖 128 个域，登记在 `capabilities/signal-android/556bcda58ae65abbba75bf899a43666ba6d9d427/`。

## 双端消息回归的剩余工作

继续补双端断网恢复、信任变化、预密钥补货和附件。完整客户端还需迁移通知、联系人、群组、设备关联、备份恢复和产品内通话。

设备回归验证了 9,360,093 字节文档的受控 CDN 往返。原版 Android 发件，鸿蒙流式接收并校验加密缓存，重启后从缓存导出，服务端只记录一次下载。鸿蒙从系统选择器重新选取导出文档，生成新密文并完成 10 段上传。两端导出均与原件逐字节一致。其他附件类型和生产 CDN 仍待验证。[鸿蒙设备报告](../../audits/native_dependency_migration_20261210/signal-large-file-roundtrip-20261215-v3/harmony-sender/report.json) · [Android 设备报告](../../audits/native_dependency_migration_20261210/signal-large-file-roundtrip-20261215-v3/report.json)
