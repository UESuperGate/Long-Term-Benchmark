# Signal 并发迁移记录

不启动 `agent_result`。当前原始 38 项接纳不变，组件或互通通过不自动升级正式行为、快照或四向验收。

## 本批新增

- 精确任务 base 的 libsignal 0.102.2 与 final 的 0.103.0 已完成 x86_64 OHOS 构建：`audits/native_dependency_migration_20261210/libsignal-01022-x86-20261216-v1/report.json` 与 `libsignal-01030-x86-20261216-v1/report.json`。ARM64 两版正在构建，尚无 ARM 设备证明。
- final SDK 678 个导出完整，真实 OHOS 通过 RFC7748 公钥/共享秘密、签名、防篡改、错误输入、100 轮随机密钥生命周期：`libsignal-01030-device-20261216-v2/report.json`。base 对应设备探针排队中；首次 final 运行因本机锁权限失败，v1 保留。
- 产品桥按选择版本包含官方生成头文件；仅重命名两个与 C++ typedef 命名冲突的 C enum tag，数值和布局不变，保存适配回执。保留首版 0.69.1 ABI，新增现代 identity pair 返回顺序、输出参数顺序、local protocol address、密钥 equals、完整官方回调 vtable。
- 现代回调按值释放 SDK 传入的 owned 地址/记录/公钥；地址按名称与设备 ID 比较，不能比较克隆对象的指针。身份密钥每次克隆，避免只转移一次后再次回调为空。ACI/PNI 使用各自真实服务标识；当前注册流程是 primary device 1，不宣称完成关联设备支持。
- 现代 Kyber 使用记录包含 last-resort ID、signed key ID、base public key，按冻结 Android 的 `KyberPreKeyTable.handleMarkKyberPreKeyUsed/hasUsedLastResortKeySet` 语义拒绝相同 tuple；不同 base/signed key 可重用 last-resort。记录与收件会话一起加密提交，失败不提交新会话。
- 两版现代 x86 产品桥及隔离 ArkTS HAP 已编译通过。旧版桥 ARM64/x86 回归编译也通过：`signal-legacy-bridge-regression-20261216-v1/native-source-binding.json`。现代候选仅绑定 SDK 和波形配置，不是全部功能已经绑定精确 Android 版本。
- 剥离现代动态库未使用符号以减少测试包体积，剥离前后动态导出逐字相等；原始构建产物保持不动，分别登记源产物与打包产物摘要。
- 生产预密钥回调宿主测试通过：`signal-modern-shared-prekey-host-20261216-v3/report.json`，含重复 tuple 拒绝和合法重用；这里记录解码使用 stub，不能替代真实密码学测试。核心 11 项再次通过。

## 设备验证进行中

`work/signal-modern-01030-20261216-v1` 是第一批现代产品身份/注册测试候选；v2 含后续本地 PNI 地址和使用记录接入。`work/signal-modern-01022-20261216-v1` 包含进一步重构的 tuple 检查。各回执只证明其自身冻结源码，不将较早候选的通过套到后续源码。

- 0.103.0 身份/签名/Kyber/一次性密钥及冷恢复：`signal-modern-01030-identity-device-20261216-v1`，运行中。
- 0.103.0 与原版 Android 7.40.2 的加密消息和音频互通：`signal-modern-01030-android-interop-20261216-v1`，运行中。这是跨版本互通回归，不是任务07的 8.28.4/8.30.0 双端四向验收。
- 首版 Android→Harmony 音频播放和冷恢复已有通过证据 `signal-audio-message-dual-20261216-v2/report.json`，见主恢复记录。

## 并发调度修复

旧 `local_identity_device.py` 在持有设备锁时再等构建锁，会让构建排队占用模拟器。已改为在申请设备前验证全部源码/回执并复制不可变 HAP；安装、升级、重装使用已冻结包，不再在设备会话中等待构建。现有旧进程完成后，新回归使用修正顺序。仍保留统一 hash 设备锁和构建锁，未绕开校验。

每 10 分钟进展 heartbeat 已设置为 ACTIVE，任务完成或用户暂停后停止；ID `d44958b4-7aaf-4316-a9ad-c05335b27ec6`。

## 下一批

收齐上述真实设备结果；修复实际运行缺陷后重跑。完成两版 ARM 构建与产品桥，补最新源码/版本的身份、加密收发、last-resort 重放及冷恢复回归，再构建原版 Android 任务 base/final。继续完整消息页、录音与发送标记、完整备份容器及保留范围内其余功能。未完成部分不因本批 SDK 迁移而裁剪。

## 17:27 接续更新

两版 SDK 的 ARM64 构建均已通过，精确构建回执为 `libsignal-01022-arm-20261216-v1/report.json`、`libsignal-01030-arm-20261216-v1/report.json`。base 的 670 个导出及设备密码学检查也已通过：`libsignal-01022-device-20261216-v1/report.json`。两份探针设备临时库已清理并独立核验，释放约 856 MiB；见 `libsignal-device-probe-cleanup-20261216-v1/report.json`，不涉及其他应用数据。

现代 final 的完整双客户端密码学往返已通过 `signal-modern-01030-native-roundtrip-20261216-v1/report.json`：真实独立注册身份、无一次性 EC 时后备 Kyber 建会话、确认丢失后同密文冷重试且不重复投递、独立收件方解密、重启后同 ratchet 回复、原发送方重启后解密确认。两包均 `absenceVerified=true`。它是双鸿蒙真实密码学集成，仍不是 Android/Harmony 任务四向通过。

新增真实消息历史页面和加密本地模型：发送正文与 ratchet/outbox 同事务提交，收到确认才改 sent；读取真实 ACI/PNI 收件及发送记录，支持搜索历史正文、未读、置顶、归档和冷恢复。移除虚构的 Note to Self 初始行。新页面编译通过；12 核心 + 19 内容/存储测试通过，新增事务测试验证磁盘失败回滚、重开后重试不重复、确认状态更新。该单元测试的密码学边界使用 stub，密码学本身由上面独立设备测试覆盖。页面尚未取得本批原生证据，附件交互/联系人/群等仍未完成，不登记完整消息客户端通过。

`signal-modern-01022-native-history-roundtrip-20261216-v1` 已运行/排队，目标是 base 一次性 EC+Kyber 路径、真实会话历史/置顶/归档/冷恢复。新两端 runner 对安装成功文本及卸载后清单缺席都做检查，失败/中断也清理本轮拥有的包。

17:36：上述 base 回归已通过，含真实发送/接收历史、搜索模型所用数据、置顶、归档作用域及冷恢复，双方 `absenceVerified=true`。不是 Android 双端或全部任务07通过。原版 Android 8.30.0 独立 clone 首轮因 inventory 大 blob 尚未物化及 screenshot-test LFS 缺失失败；v2 从官方补齐真实资源，只有原版 `.gitattributes` 限定的 screenshotTest golden PNG 保留 LFS 指针（不属于 APK 代码/资源输入），冻结提交已成功检出，Gradle 9.6.0 已下载并开始构建。SDK/NDK 位置与堆/worker 上限是工具链配置，产品源文件不修改；报告入口 `signal-android-8300-build-20261216-v2`。

RingRTC 2.72.0 官方标签提交核验为 `a1d2ffed1de6ac5b22458a3dced8374513cc44f8`，源码在 `_sources/ringrtc-v2720`，其 `config/version.properties` 锁 WebRTC `7871k`。不能复用旧 `6834g` 库宣称新版本通话完成，正在审查迁移差异。

## 18:25 接续更新与清理要求

每次运行结束均卸载本轮安装的 Android 和鸿蒙测试包，并通过系统包清单验证不存在，失败、中断同样执行。安装前已有包不得覆盖或卸载；尚未结束的其他项目测试包不得清理。探针远端可执行文件和动态库亦清理。单纯发出卸载命令不算清理成功。

普通会话现在接入真实附件指针：认证下载缓存、图片/文本预览、系统保存、原生音频播放/暂停/寻址/停止和精确版本波形。明文播放/解码使用先打开再删除路径的私有临时文件描述符；页面生命周期和指针改变使过期异步任务失效，相同指针的刷新保持播放。播放器全局串行协调，另一条消息开始播放会暂停上一条。旧版本发送时移除尚未支持的可携带波形字段，新版才开启。12 核心、20 内容/存储、5 播放器生命周期测试通过；宿主测试中的密码学 stub 不作为真实加密证据。

最新冻结候选 `work/signal-first-message-media-20261216-v3` 构建通过，包含上述改动。普通会话音频双端 v1 在 Android 接受消息请求后返回列表，脚本未重新打开会话，选择附件超时；保留失败报告及双端包缺席验证。已修正页面定位，v2 使用该 v3 候选重跑，尚未收齐结果。既有 `signal-audio-message-dual-20261216-v2` 的首版音频通过证据保持独立。

现代 SDK 与旧 Android 7.40.2 的跨版本试验失败；原版新 SDK ratchet 要求 SPQR，不能降级真实密码学来凑互通。runner 现校验同版本 SDK/Android 绑定，现代双端证据须等原版 8.28.4/8.30.0。Android final v3 已修正原版模块名为 `Signal-Android`，在原版 Kotlin/dex 构建中；v2 的模块名失败保留。不能宣称 APK 构建已完成。

WebRTC 7871k 的 69 个 Git 依赖全部按锁定提交准备通过：`webrtc-7871k-all-git-sources-20261216-v1/report.json`，仅证明源码准备。已新增独立 2.72.0 Rust 桥，适配新版构造参数、单个 ICE 移除回调及 Rust 2024 导出；cubeb 0.38.0 按官方 Cargo.lock 校验获取，旧 0.22.0 路径保留。`build_ringrtc_ohos.py --sdk-version 2.72.0 --check-only` 正在做真实 native 特性的类型/依赖构建核对，明确不能替代 WebRTC 库链接、设备通话或平台音频回归。

正式全量验收统计维持 186/1087，64 份完整快照与 38 个任务共享基线重接均未完成；以上局部证据不增加正式通过数。继续录音/语音标记、完整备份容器、联系人/群/通话等保留功能，不开始 `agent_result`。

18:34：普通会话音频 v2 失败，双方 `absenceVerified=true`。设备 faultlogger 明确记录 `THREAD_BLOCK_6S`，主线程停在真实 `signal_publickey_verify` 批量校验中；不是网络限流或附件页面失败。已让每 4 个生成/校验记录归还事件循环，完整 100+100 密钥和全部验证保持；异步读取必须在 finally 清零前 await，避免提前擦除批次。新增排队事件响应断言，37 项宿主回归全部通过。新冻结 v4 HAP 构建通过，v3 双端回归使用该候选继续验证；不得将旧失败报告改为通过。

18:43：普通会话音频 v3/v4 均在 Android 注册入口之前失败且卸载验证通过，没有安装本轮鸿蒙包。v4 新诊断确认前台为 `android` 系统弹窗。独立设备锁内只读检查显示 `org.wikipedia.WikipediaApp isn't responding`，并非 Signal 注册数据已恢复或密码学失败。已交由 Wikipedia 路处理其本轮残留 ANR，等待清理后再跑，不能盲目循环或点击其他应用弹窗。

原版 Android final v3 在 Kotlin/dex 并行阶段 Java heap OOM，完整失败日志保留。v4 复用相同精确源码与缓存，改 4GiB、单 worker 重试，未改变产品实现。WebRTC 的 GN 已按 DEPS 的 `3357c4f51b1a9e676378c695dd9c7e9911c35ee6` 获取并执行版本核验，报告 `webrtc-7871k-gn-20261216-v1`。新的独立源目录正在复制，旧 6834g 产物不修改。

RingRTC native check v1 发现上游工作区强制桌面 PulseAudio；OHOS 定向保留真实 OHAudio，已通过该构建前置。v2 进一步发现新版删除 raw SDP 构造、RTP 旧回调并增加 asymmetric observer 参数，正在按真实 V4 API 适配。此阶段仅类型/原生依赖核对，未交付新 WebRTC 链接或设备通话；SDP/ICE 探针的空信令身份不能作为完整呼叫身份/SRTP 协商证据。

18:56：`signal-first-prekey-responsive-native-20261216-v1/report.json` 设备通过完整预密钥生成、四批上传逐键一致、账号和密钥冷恢复及幂等重发；3 次真实启动成功，测试包 `absenceVerified=true`。普通聊天音频 v6 继续同版本双端链。此前 v5 双端清理通过，但鸿蒙首屏未出现，保留失败。新增启动返回值核验、失败私有日志摘要及重型批次的有界等待，未跳过断言。

## 19:29 接续更新

普通会话音频双端 **v7 整轮通过**：`signal-first-conversation-audio-dual-20261216-v7/report.json` 及 `harmony-sender/report.json`。原版 Android 原生选择、加密上传；鸿蒙普通消息页认证下载、播放/暂停/寻址/继续、波形、刷新保持播放和冷启动只用加密缓存，不重复下载。双方 `uninstalled=true/absenceVerified=true`，原生文档夹具亦清理。对应冻结候选 v4 HAP SHA256 `7a27880b2b4f7be1bf7d6d493b975ce14913e1d974b379964989d2ddd50c7bf3`，不是后续新源码或任务07四向通过。

精确原版 Android 8.30.0 **v4 构建通过**：`signal-android-8300-build-20261216-v4/report.json`；APK SHA256 `0c9c9b3839cb178ea0f1c9dce78a697a0d958c7b55e7275c9abf886a7da2d047`，147401044 bytes，trackedSourceChanges 空。尚未加入 loopback 受控服务配置，现代同版本消息/音频回归仍待；base 8.28.4 完整 APK 尚待构建。

语音标记先补协议/加密历史/显示：三版冻结 SignalService.proto 均确认字段8、VOICE_MESSAGE=1，原文/摘要在 `signal-voice-flag-source-20261216-v1`。旧版仍省略新版波形21/22字段，语音标记不随波形开关关闭。20内容测试与 `signal-voice-flag-harmony-build-20261216-v1` 构建通过。录音、正式语音发送 UI、MessageAttachment 备份包装、完整备份容器仍未完成，voice-note 复合行为保持 partial。

继续补正式 Conversations 的原生文件选择、加密持久草稿/丢弃、上传过期重绑定、带说明发送、待确认密文原样重试。新增 `OutgoingAttachments.ets` 供正式页面与诊断入口共用；音频发送的明文先写匿名描述符再由真实解码器读取，修掉旧发送波形路径在中断时可能留可见临时明文的问题。22内容/管线测试通过，包含真实AES/MAC与文件描述符生命周期（波形解码边界为明确stub）；正式页面构建 `signal-normal-compose-build-20261216-v1` 进行中，原生发送双端尚待。

新版通话工具已齐：GN精确提交、NASM3.01、protoc33.0与3个Perfetto实际生成插件均通过。复用505项缓存，Perfetto只额外构建21项。protoc v2的脚本归档时间边界单列，v3启动冻结脚本后缓存复验通过；不能把结束时读取的新脚本说成旧轮执行代码。主机工具临时生成的20个full protobuf文件已校验归档移出目标树，防止目标full/lite混用，见 `webrtc-7871k-host-bootstrap-archive-20261216-v1`。

官方锁定Clang23已按上游updater获取并验证精确20b6ec66版本，真实OHOS C++20 ELF探针通过。客户端编译保留新版硬化检查，使用Huawei系统头/运行库/链接器和标准ELF重定位。平台适配仅包括避免重复prctl结构和以标准等价unique_ptr数组表达式替代SDK libc++15缺失的make_unique_for_overwrite。WebRTC x86 **v5 编译中**，旧错误全部保留；还没有新静态库/动态RingRTC链接/设备呼叫通过。源树与旧6834g完全分开。

新版 RingRTC `native-check-v4/v5` 已通过实际 native 特性的类型/依赖编译；v5 显式标记 Rust 2024 的指针所有权边界。`sdkBuildPassed=false`，不把 cargo check 当作链接完成。WebRTC 独立树准备通过（复制 654 秒）；主机 protobuf 33.0 构建中。Chromium 按 README 删除了 10 个 well-known 生成文件，已用精确官方 protoc 33.0 在独立目录重生成，输入/输出摘要见 `webrtc-7871k-protobuf-bootstrap-20261216-v1`。新 GN 配置曾因默认解析 Rust 工具链而缺少 VERSION；已接真实自定义 Rust 工具链与 OHOS/GNU 目标，配置生成通过。进一步检查实际依赖图：实验性 rate_tracker_rust 与 C++ rate_tracker 并存，当前 //:webrtc 未选择 Rust 编译命令；保留上游默认 Rust 规则，不为未进入目标依赖图的实验目标扩大平台工作，也不复用旧 SDK 冒充新版本。


## 20:09 接续更新

普通文件聊天编辑器已实现原生文件选择、加密草稿冷恢复、丢弃、附件与文字说明同封加密发送；共享上传器在发送后保留自己的认证密文缓存，过期上传授权只重绑一次且不换密文。冻结候选 `work/signal-first-normal-compose-20261216-v1` 的 HAP SHA256 `cc99e56ba11ef6d00249f925ab79632929e01d8e73396d58ba513faebe525fa5`，构建通过。双端v2到接收、缓存、系统保存及原字节hash均通过，但普通选文件失败，整轮仍失败；诊断发现测试脚本把选择器下层的同名聊天附件误认成可选文件，已限定真实UIExtensionComponent并兼容系统Done确认。v4用相同冻结候选继续回归；v3在共享锁权限检查前结束，无包安装，目录保留。v1/v2失败不覆盖；已结束双端轮均确认卸载和absence，并清理自有原生文档。

Android/harmony双端runner新增源清单/构建收据/包hash冻结，在获得任何设备锁之前完成，设备锁内不等待SDK构建。Android UI dump删除自有旧XML后查询，只接受新文件，有界重试系统null-root；不复用过期布局。

最新内容/附件宿主23项全部通过：新增借用录音FD从末尾归零、保留调用者FD所有权、真实AES/MAC封装及VOICE_MESSAGE=1、按草稿ID取消不误删后续草稿；不把宿主平台stub当作原生录音证明。canonical新加SignalVoiceRecorder及普通聊天录音入口：按冻结Android AAC ADTS/44.1kHz/mono/32kbps参数，动态麦克风授权、写入前unlink私有零字节临时文件、匿名FD停止后加密成草稿，取消/页面离开/后台/销毁释放，取消代际保护避免迟到操作继续录制或误删新草稿。正在真实SDK构建；未录制宿主环境音，实际麦克风采集/双端语音发送尚未验收。该新源码不属于上述冻结普通文件候选。

原版Android8.30受控服务配置已准备，只修改审查过的测试CA、loopback端点和构建时间，源码提交不变，prepare-only报告不计构建通过：`signal-android-8300-controlled-preparation-20261216-v1`。下一步等待Element final完整构建释放，再构建该候选并做同SDK双端回归。

新版WebRTC原生工具全部已验证：精确GN、NASM3.01、protobuf33.0、Perfetto三插件及Clang23的实际OHOS ELF探针。编译用真实Huawei libc++/sysroot，保留安全检查；仅移除OHOS重复prctl头、等价兼容旧libc++缺失的两个标准库调用、对SDK15最终链接器关闭CREL。主机完整protobuf的20个生成文件已归档并从target树删除，避免污染lite目标。3399个构建动作已有1500余缓存，但未产新libwebrtc.a/未链接RingRTC/未通过新版本设备通话。v6/v7因本机仅约0.5GiB可用内存，确认自有Ninja进程后主动暂停；不停止其他项目/用户进程、不清缓存。后续编译共享Android重构建锁，启动前至少1.5GiB空闲。当前SDK未排队，先保障Element精确基线和WordPress短组件。不要把cargo check或工具通过算作SDK完成。

用户再次明确：每轮成功、失败、中断后都卸载本轮安装的Android/鸿蒙包并核验缺席；安装前已有包保留，未结束自然调度轮留到其真正结束时清理。继续四路全量迁移，不开始agent_result；正式计数186/1087、完整快照0/64、任务重接0/38保持。


20:14：录音候选真实SDK v2编译通过，收据归档`signal-voice-recorder-build-20261216-v2`；v1异常类型编译失败保留。5项专门宿主生命周期回归通过（明确使用权限/AVRecorder double，不代表麦克风实机），23项附件/加密回归亦通过。后续补了原版Backup.MessageAttachment包装转换，VOICE/GIF/BORDERLESS优先级及枚举/bit值不同按8.30原文，保留16字节clientUuid；encryptedDigest分支不冒充wasDownloaded/plaintextHash恢复，遇需完整恢复的分支明确报未实现。2项新旧备份转换回归通过，完整容器/来源版本扩展及原生互通仍待。冻结源文件与提交摘要见`signal-message-attachment-backup-source-20261216-v1`。原版8.30受控Android构建已排在Element final之后，共享锁串行；WebRTC继续暂停，未新增重构建并发。


20:15：MessageAttachment新包装通过实际SDK构建，见`signal-message-attachment-backup-build-20261216-v1`。普通文件双端v4通过原生选择和加密草稿冷恢复，说明文字实际输入正确；下一步发送按钮因原生IME遮挡未可见而失败。双方已确认卸包/absence，自己的公共文档亦清理。新增真实键盘隐藏操作后v5完整重跑，仍不绕过产品发送与Android解密/字节对照断言。


20:24：原版8.28.4精确完整源码 prepare-only 已完成，提交d0b314d2d7197c38737c6189d1f6c294e76e247e、libsignal0.102.2/NDK28/SDK37，尚未完整APK构建，见`signal-android-8284-preparation-20261216-v1`。

新增真正libsignal备份密钥NAPI桥：ACI固定宽度编码、BackupId/AES/HMAC派生、原生handle RAII与临时密钥清零。旧0.69拒绝新token参数；现代0.102/0.103要求显式32字节token或显式null表示恢复旧备份，不能在未指定模式时默认降级。三版均双架构编译通过（`signal-backup-key-bridge-{0691,01022,01030}-20261216-v1`）；真实设备向量探针已按冻结上游Rust known vectors编译准备，暂未执行、不算原生密钥或完整容器通过。新增ABI审计覆盖独立h头，62个literal symbol核对；现代的旧API缺失/14处签名差异属于现有条件编译适配边界，审计本身不声明现代ready，实际桥编译/设备证据分开。

现代媒体候选`work/signal-modern-01022-complete-media-20261216-v1`、`...01030...`拷贝当前完整共享源码，再绑定各自真实SDK和8284/8300波形算法；不声称fullApplicationVersionBound，仍有源行为差异待全面移植。0.103候选正在ArkTS构建；8.30受控Android构建仍排队，WebRTC未额外启动。麦克风授权拒绝的真实UI回归已准备可选参数，但不会点击允许或录制宿主环境音。


20:33：现代0.102/0.103媒体候选ArkTS均构建通过，各自收据已归档，不声称fullApplicationVersionBound。canonical含录音授权拒绝入口/备份密钥桥的候选亦构建通过，原生拒绝尚待执行。普通文件v5在Android前段已真实解密/accept之后，再一次定位会话时遇自有“Signal isn't responding”系统ANR，双方包absence=true，未到文件步骤、未判业务回归。Wiki后来在新鲜XML确认已进入自身产品Saved，当前没有继续盲点系统弹窗。Signal finally已补本包系统ANR唯一Close app→卸包→fresh缺席核验，各清理失败互不阻止卸包；失败不会改写为成功。后续长配对UI先等Element final/Signal重构建窗口内存改善，目前约0.5GiB可用。仅新增1份轻量CLI批次，排现有设备轮后验证三版真实FFI官方备份密钥向量并清理远端自有文件；未安装应用、未录环境音。


20:40 资源窗口调整：多个原版Android完整App出现BIND APPLICATION ANR（Wiki/WordPress启动，Signal会话Input timeout），不能只用增加UI等待解决。本机可用内存0.5–1.08GiB且CPU约98%。已严格核对自有等待Python14928的脚本/唯一证据路径、无子进程且无build.log，仅停止尚未开始的Signal8.30受控Gradle57405；`resource-pause.json`留证，源码/缓存不动，没有停止Element或其他进程。Element final完成后先给现有/短设备回归低负载窗口，再按锁重启Signal受控构建（必须新证据v2）。当前根无Gradle/WebRTC/ArkTS排队，仅一份不装应用的备份FFI CLI批次26793在Harmony锁队列。

完整备份验证新增原生异步入口validateMessageBackup：真实release FFI做MAC/解密/gzip/Proto语义验证；复制并持有调用者FD、pread两个独立读取位置，不改变调用者offset；旧3字段/现代4字段回调严格分版；worker不持session主线程互斥锁，返回valid/invalid与IO失败区分，不公开可能含收件人内容的Rust错误。已经0.69/0.102双架构编译通过，0.103正在编译；尚无设备容器验收，不等于完整导入/导出、账户/联系人/群/消息映射或事务恢复已实现。canonical源码在上述录音候选构建之后有此新原生改动，收据待重建后才能冻结。隔离候选`work/signal-backup-validation-01022-20261216-v1`及`...01030...`只准备本轮验证桥，旧modern complete-media v1冻结不改。SDK大库hash改为file_digest流式，避免一次加载200MiB以上库到宿主内存。


20:43：三版真实FFI官方备份密钥设备向量全部PASS：`signal-backup-keys-native-{0691,01022,01030}-20261216-v1/report.json`。旧/现代legacy AES+HMAC/BackupId与锁定Rust known vectors一致；现代真实token模式及改变token、ACI隔离、PNI拒绝均验证，remoteArtifactsAbsent=true。仅原生库/CLI，不安装应用，不等同NAPI参数/后台validator或完整备份容器通过。后台validator三版双架构编译均通过（`signal-backup-validator-bridge-{0691,01022,01030}-20261216-v1`），执行验证仍待。

接下来的备份验证顺序：从各版原始canonical-backup.binproto（很小的公开上游合法fixture）生成真正gzip→AES-CBC-PKCS7→HMAC(IV+ciphertext)夹具，分别测试正确文件/错误key/错误ACI/损坏MAC/已认证但不合法Proto；现代显式null的本地/链接备份与带token远端模式分开。薄的独立测试HAP只调用同一产品NAPI（不是替代密码学），验证真实worker不阻塞、调用者FD关闭后dup仍有效、调用者offset保持；finally卸包/缺席。先只准备，不在当前内存窗口叠加ArkTS或完整App。完整导出/读取与数据映射后续继续，必须保留原版full-flush压缩独立块/MessageBackupSizing padding及SBACKUP\x01前向保密metadata语义；0.69旧30位备份另有不同格式，不用新Backup.proto文件冒充全量支持。


20:54：Element精确final完整APK44m42构建PASS，宿主恢复约6.45GiB空闲；Root已让WP60190 Cloud HAP先持构建锁，随后仅排0.103备份NAPI薄HAP（先检查≥1.5GiB再按同SDK构建锁），不排Gradle/WebRTC。最新薄probe是`work/signal-backup-validator-probe-01030-20261216-v2`，准备与独立MAC/AES/gzip fixture检查在`signal-backup-validator-probe-preparation-01030-20261216-v2`；v1未执行，v2把非法Proto夹具换成长度1+损坏tag的小结构，避免不必要的大长度测试。24MiB夹具只含公开上游canonical与人工测试key/IV；token分支只测真实密钥加密载荷，不冒充已测试SBACKUP metadata完整格式。

生产侧新增BackupFrameStream：保持原版25MiB单帧上限、分片/反压/清零生命周期，不先把全备份拼进内存；三版原始canonical在1/2/7/128/1024字节碎片下逐字节往返，5项宿主测试通过。只用于已验证流的framing，不代替Proto字段/数据库恢复。MessageBackupCrypto统一显式legacy-null/token模式并在异步消费完成或失败后清零输出密钥，3项生命周期回归通过；BackupProfile将由prepare_harmony按实际SDK生成并收据绑定。新生产TS包装和分帧在旧冻结候选之后加入，尚未整体ArkTS/设备集成。

另对比原版8.28与8.30：8.28仍按PaddingInputStream尺寸桶补零；8.30新增header/account/recipient独立FULL_FLUSH与chat-region自适应分块，使用官方MessageBackupSizing。以后写容器必须按版本分别实现，不能用同一普通gzip串流让首个合法文件通过就算完整迁移。


21:02：0.103真实NAPI备份文件组件整轮PASS，`signal-backup-validator-native-01030-20261216-v1/report.json`：官方BackupId/AES/HMAC向量，实际认证canonical备份、坏MAC/已认证非法Proto/错key/错ACI拒绝，从独立offset读取且不改调用者游标，调用者关闭并复用fd后worker仍使用自己的dup，token加密及错token，真实JS事件循环继续134ticks，全部14项true。HAP2b8a9431f6428595236de8f80f3e354c518ef53243c5a67a73b0ae9ecf3b713c，105948003字节，卸载/absence/UI临时dump清理均true。无Android安装。本组件仍productIntegration=false，未完成完整备份导出、元数据/记录映射及UI恢复，旧0.69/0.102 NAPI同等文件回归仍待。薄HAP构建v1版本名不合法、v2缺两个显式类型，失败保留；v3构建通过。实际执行候选为probe01030-v2经记录修正，最终完整源hash由v3收据与runner freeze绑定。

Wiki完整非Mock Saved16项通过、WP真实Cloud产品UI整轮通过且都清理；Element两版完整原Android APK已具备。低负载窗口恢复了原版Wiki启动，现原版文章流程继续。Root依赖编译恢复v8：仅单线程BelowNormal WebRTC Ninja，重构建锁串行、预启动≥1.5GiB可用，复用已缓存1500余动作；不同时启动Gradle。恢复前实测约2.6GiB空闲，继续监测，资源再次不足时只暂停经核验的自有进程。不要把正在编译或14项组件通过冒充SDK/完整应用/全量完成。


21:13：本轮双端调度改为先同时预约Android与Harmony，再安装/启动任何App。新增ltb_paired_leases.py使用真实共享文件锁的NB尝试；第二端busy时释放第一端，避免Android已注册后在后台空等Harmony十余分钟。内层同进程Harmony runner借用外层持有的对应锁，直到双方各自finally清理完成，单平台standalone仍沿原独立锁。3项真实Windows锁竞争/中断/borrow生命周期测试PASS；首次受限执行因新临时目录ACL失败，已用户权限验证通过并核对时间/绝对路径/空内容后清理三个自有空目录，无递归删除。普通文件双端v6已用相同旧冻结HAP开始此调度，session24123；等两端同时可用前不占单端、不安装包。其结果尚待，不能把宿主锁测试算双端通过。

Android清理函数现独立尝试force-stop、uninstall、完整PackageManager列表缺席确认；任何前置失败不阻断卸载。要求包列表有framework anchor且没有错误行，空/失败查询不冒充absence。4项失败注入测试PASS。自有ANR系统弹窗关闭/包卸载/再次新鲜UI核验仍独立，失败不覆盖产品结果。用户双端每轮卸包要求保持。


21:43–21:49 更新：普通文件与caption双端v6已整轮PASS（signal-ordinary-file-caption-dual-20261216-v6），Harmony20项/Android21项；原生选文件、密文草稿冷恢复、说明文字真实解密、原生系统保存后明文SHA相同，双方卸包/absence及自有夹具清理均通过。首版7.40.2/libsignal0.69.1冻结HAP cc99e56ba11ef6d00249f925ab79632929e01d8e73396d58ba513faebe525fa5，不包含后来录音代码。

WebRTC7871k x86 v10完整编译PASS，静态库108211156字节，SHA256 6b72e953374c254733bbeafd93b35d851a3110efa01ebe75dfe37f20127d9dde，真实Clang23/Huawei SDK链接工具；v8 protobuf constexpr、v9旧libc++异类pair比较失败均保留，v10只在适配副本应用受限兼容补丁。RingRTC2.72实际链接已排共享Android/full-build锁（73090），等待Wiki原版final地址往返修正构建，不叠加重构建。ARM、新版设备factory/真实通话尚待。

原版8.28/8.30网络核对：现代RegistrationApiV2需要显式usernameHash/usernameLinkHandle/entitlements null以及reregistration false，已补受控服务响应，3个宿主契约回归通过（含未验证拒绝、幂等及改密码拒绝；公钥仅形状夹具，不是密码学证明）。原版现代chat始终使用真实Rust Network，其Prod/Staging固定TLS端点不受旧BuildConfig URLs/testCA影响；必须显式设计隔离受控网络配置适配，保留实际SDK/密码学/TLS验证，不切换旧协议或假连接冒充同版本双端。尚无现代完整注册/聊天通过。

依用户再次提醒审查旧RingRTC工具：shell factory此前缺少finally远端清理/缺席，现补齐；App工具此前仅force-stop，现改为安装前原有包保护、finally独立stop/uninstall/absence/自有UI dump清理，任何清理失败不算PASS；删除停止其他项目包的旧逻辑。仅静态编译检查，未执行新一轮设备测试、未录环境音。正式186/1087、0/64、0/38不变，agent_result未启动。


21:50–21:52：现代JNI隔离网络配置 prepare-only 已完成v2（signal-android-native-01030-fixture-preparation-20261216-v2、signal-android-native-01030-build-preparation-20261216-v2）。仅替换Prod chat DomainConfig的127.0.0.1:18783/静态fallback/测试证书/无生产代理fallback；保留TLS1.3、HTTP2协商、timestamp确认头、所有真正SDK处理，Staging/CDSI/SVR/Keytrans等全部配置逐字保持。3个边界宿主回归覆盖两精确版本/非法port/上游结构改变拒绝。Rust同版本Android std目标安装成功，NDK28/API23及上游构建flag已核对，未排JNI重构建、未安装、尚无TLS实机结果。v1的Windows CRLF哈希预检失败留档，v2改为实际文件字节哈希后预检通过。

余下0.69/0.102备份NAPI探针准备完成，work/signal-backup-validator-probe-{0691,01022}-20261216-v1，尚未请求HAP构建/设备窗口。canonical新生产framing/crypto包装已包含在0.69准备副本，后续SDK编译验证后执行，不能把0.103组件结果套到另外两版。


22:00–22:02：RingRTC2.72首次完整链接v1失败，原因已明确：WebRTC先前使用SDK通用C++头(__1)，实际OHOS libc++运行库为__n1；此前v10静态库仅编译成功，不可作为可用通话库或链接通过。新增真实Clang23/C++20 string/unordered_map/chrono/thread→Huawei linker静态libc++预检（webrtc-7871k-cpp-abi-20261216-v1）PASS，明确采用llvm/include/libcxx-ohos/include/c++/v1。v11先-I目标头但仍留通用isystem使include_next交叉包含，首个编译失败留档；v12严格CXX -nostdinc++仅目标isystem，C/ASM命令仍逐字保持，重编2582个C++动作，已持续前进。没有符号别名/未定义忽略/禁用硬化来掩盖链接问题。下一必须实际RingRTC重链接/设备再验，不提前称ready。

现代Android受控JNI的全部Git tracked源文件（除已冻结endpoint块）逐字SHA闭合验证已通过，且入构建锁后会重验等待期间修改；见signal-android-native-01030-build-preparation-20261216-v3。已准备隔离Maven打包工具，只换真实同版本AAR内jni/x86_64/libsignal_jni.so，保留classes.jar、POM、其他ABI、未知未来条目，更新真实Gradle metadata校验；5个合成档案边界断言PASS（不是实际JNI构建或设备）。原版builder增加显式controlled-native-report，强制SDK/端点一致，并在APK中核对实际JNI原字节或同NDK strip-unneeded字节，防止Gradle误拿原库；尚无实际JNI产物/打包/Gradle解析/新APK，全部待运行。注册runner新增可选controlled-port以匹配18783，旧默认18784保持。


22:07：鸿蒙实际C++ ABI预检执行PASS（webrtc-7871k-cpp-abi-device-20261216-v1）：真实Clang23编译+Huawei静态libc++链接的小程序在设备完成string/哈希表/chrono/thread调用，打印__n1，远端自有可执行文件已清理且remoteArtifactsAbsent=true，双OS均未安装应用。只证明目标C++运行链，不提前替代WebRTC/RingRTC整体链接/通话。WordPress Insights短HAP56239开始，Root两备份候选已仅在UNBUILT副本加入Hvigor确实读取的768/16 MiB及parallel/daemon false配置，前后SHA已归档；仅设置NODE_OPTIONS无法限制该SDK子进程，后续实际构建需核验。Root尚无HAP队列。


22:21：0.69备份验证候选v1构建仅RAM暂缓，v2新增真实平台BackupGzip后两处ArrayBufferLike名义类型编译失败，失败源已保留；v3明确普通ArrayBuffer类型后实际SDK构建PASS（19s855、768/512/1CPU）。新增OS zlib流式gzip/FULL_FLUSH/finish、1MiB输入/64KiB输出上限、逐回调消费后清零、取消/错误释放；候选以16字节输出强制多次drain压力，尚未设备验证，不算完整压缩/导出通过。设备runner增加可选独立Python zlib解压与锁版本canonical逐字对照，明确不验证源版privacy块调度/最终padding。Root无HAP队列，等待Element72509及Wiki公开自然收尾后单轮设备验证。新的首版普通Conversations候选v2已从canonical完整共享源码准备，真实native库/sourcehash复用核验通过（包括录音权限拒绝入口与新备份包装/分帧），UNBUILT，旧成功首版v1完全不动。


22:33更新：BackupCompressionSchedule及MessageBackupCompression新增源版分歧：8.28仅压缩后按原PaddingInputStream尺寸桶补零，8.30保留header/account/recipient独立FULL_FLUSH、首chat region重置、增大区间到旧limit时先重读SDK区间再决定flush、最大chat块计算和SDK真实随机padding；不把通用gzip通过冒充隐私调度正确。13组冻结Java方法宿主参考与5项调度单测通过（明确sizing/output provider double，不算真实SDK）；规范源及失败边界归档signal-backup-compression-schedule-host-20261216-v1。生产NAPI新增实际SDK sizing调用，非负safe-int、显式estimate/null、防溢出，0.69明确拒绝；0.69/0.102/0.103全部x86+ARM编译PASS，证据signal-backup-sizing-bridge-{0691,01022,01030}-20261216-v1。尚未Sizing NAPI设备向量或完整加密容器。canonical C++已更新，旧canonical HAP收据不再有效；以前冻结候选不改。

0.69原生v1的gzip在NAPI key检查前失败，错误是误读未回填的ZStream（Backup compression made no progress），本轮uninstalled/absenceVerified/ownedUiDumpsCleaned均true，不能记0.69完整备份组件通过。按本机类型及官方示例新增getZStream计数，并清理其返回缓冲区；新work/signal-backup-validator-probe-0691-20261216-v2保持旧冻结v1不动。v4构建又因瞬时内存回落而resourceDeferred，buildStarted=false；目前无Root HAP/设备队列，按协调等Wiki后台恢复→Element rooms→Root gzip短HAP串行窗口，Root只保留WebRTC单job。

## 2026-12-16 23:49 更新

- WebRTC v12 SDK x86 库构建通过：`webrtc-7871k-x86-build-20261216-v12`；RingRTC2.72 真链接通过：`ringrtc-2720-x86-link-20261216-v2`；工厂设备三次生命周期通过：`ringrtc-2720-factory-device-20261216-v1`，后端 ohaudio，shell 输入输出均空，不证明音频 I/O 或通话。v10 __1 ABI 与目标 __n1 不兼容失败保留；v12 改用 SDK OHOS 目标 C++ 头。ARM/产品通话待。
- 0.69 备份实际 NAPI/OS gzip 15 项通过：`signal-backup-validator-native-0691-20261216-v2`；独立 Python 解压字节等于上游 canonical，包/临时文件已清理。v1 错把 ZStream 当原地更新失败保留，生产改为每次 getZStream。
- 已实现原版8.28 bucket padding 与8.30 flush schedule、真实现代 SDK sizing NAPI桥。5项宿主 schedule 及13条原Java padding参考向量通过；宿主结果不代替设备。现代 probe 首次冷调用因 open_library 顺序失败，已修复并重新双架构编译；0.102 新包已构建正在设备回归，0.103 新包排构建。完整 DB exporter/AES-MAC 容器未宣称完成。
- 同版本现代Android JNI仅改Prod chat域/端口/夹具信任根，TLS验证/加密保留；完整tracked源闭包核验通过。首轮因protoc不在PATH失败，现修PATH重建；证据 `signal-android-native-01030-build-20261216-v2`。JNI/AAR/APK实际互通未通过前不得计现代双端。
- Android闲置模拟器临时保存/暂停由 `android-resource-pause-20261216-v1` 控制，自动等待重构建锁后恢复，不能手动另启。每轮双平台本轮包均 finally 卸载且独立absence；未启动agent_result。

### 23:50 实际结果补记

现代 sizing 冷调用修复后，两版原生整轮各 **24/24 PASS**：`signal-backup-validator-sizing-native-01022-20261216-v2` 与 `signal-backup-validator-sizing-native-01030-20261216-v1`。包括实际 SDK 7 数值/estimate 向量、10 个无效数值拒绝、真实随机 padding、密钥向量、MAC/语义/账户拒绝、FD 偏移/close-reuse和事件循环。两轮均 uninstalled/absenceVerified/ownedUiDumpsCleaned=true；AndroidInstalledByThisRun=false。仍属真实产品 NAPI 组件，不等于完整备份导出/恢复。

Android0.103实际 JNI 构建v2 PASS，产物514626568B SHA256 `3f95cb71df0c0c1adf1822ad66d25d5b9560ebdeb503649d0de29e2ea8c9ecc3`。隔离 Maven AAR 包装通过：`signal-android-native-01030-fixture-maven-20261216-v1`，仅 x86_64 JNI 项变化，classes.jar/POM/其他ABI保持；APK仅prepare-only完成 `signal-android-8300-controlled-native-preparation-20261216-v1`，尚未Gradle解析/构建/原生TLS互通。Wiki优先下一重构建窗口，本路先补备份实际加密输出。

### 23:55 备份输出管线实施与资源边界

新增生产 `MessageBackupExport.ets`：真实 SDK 密钥→OS gzip/版本 padding→OS AES256 CBC/PKCS7→SHA256 HMAC，随机IV、背压、输出借用清零、密钥销毁；token与metadata必须成对，按8.30源码仅为云备份加SBACKUP前缀，本地显式null。生产数据库到protobuf映射/完整导入仍待，不能称完整备份完成。新增真正平台导出→原SDK验证+独立Node HMAC/AES/gzip/零padding比对的设备探针与host verifier；候选 `work/signal-backup-export-probe-01030-20261216-v1` 已准备，但HAP首轮因内存门槛暂缓且buildStarted=false，故新输出尚未编译/设备验证。

Android模拟器于15:50:14UTC自动恢复同快照，`android-resource-pause-20261216-v1/report.json` passed/restored=true，无应用数据修改。恢复后实际可用内存约2.4GiB，未强启4GiB Gradle；Wiki已独立准备两完整版本+subscription。待WP/Element原版短UI结束协调集中重构建窗口。

## 2026-12-17 00:02 更新

旧版Signal受控WebSocket仍4测试PASS，新现代TLS1.3/ALPN h2/RFC8441 extended CONNECT服务5真实回环测试PASS：HTTP复用、带timestamp的连接、错误认证拒绝、两账号独立stream传递及精确ACK、未实现gRPC显式status12；`signal-modern-http2-fixture-contract-20261217-v2`记录依赖源码闭包与h2/hpack/hyperframe固定版本。现代Android测试入口已按版本启用；未宣称实际SDK连接已过。此补充针对原SDK保留的Http2要求，未改SDK为HTTP1。

WordPress原版短UI均结束后，Android再次保存暂停：`android-resource-pause-20261217-v2`，helper77800持设备锁，最多一小时后等待重构建锁恢复，亦可写其RESUME提前恢复。实际可用内存由约2GiB升至6.3GiB；Wiki两完整APK合批启动，本路SDK短候选仍按768/512/CPU1/共享锁门槛。

备份真实输出HAP首次实际编译失败于ArkTS泛型回调返回对象未显式接口，失败源码已归档；补显式MessageBackupExportSummary返回类型后v3重编，未覆盖旧FAIL。外部数据传输之外的实际相机/通话/备份仍不得以mock计过。

### 00:10 实际备份输出已通过

`signal-backup-export-native-01030-20261217-v2` **28/28 PASS**，平台实际压缩/版本flush/padding/AES/HMAC输出被原版0.103 Rust SDK接受；独立Node验MAC、解AES、gzip字节等于完整上游canonical、尾部零padding和计数全通过。430B源→453B gzip+65083B padding→65600B加密容器，cipher SHA `58fbc621887b19bd17e59ca62b42e0fc3d393a611024d3faf0f298a0b41aa00d`；HAP `112d0a924b4f4773785206442425cf68479e6073a81a7e2833ccf072430436b7`。包/临时dump/组件内文件均已清理核验。首次v1真实失败为短CBC输入返回null，失败保持；生产已正确处理无输出缓冲，不能误认为Native SDK或加密可mock。

这证明实际流式加密格式，仍不是生产数据库全量导出/导入，未覆盖SBACKUP云metadata整容器。0.102独立候选v2正在构建，保留8.28旧bucket padding差异。

现代Android完整APK v1因Maven init Groovy repository factory作用域39秒失败，已归档；AAR字节未变，v2仅修仓库注册API并再包，完整APK `signal-android-8300-controlled-native-build-20261217-v2` 已排Wiki两完整构建之后，未绕heavy锁。现代Compose phone/OTP可见控件driver已按冻结源码补，尚未设备验证。

新版WebRTC ARM仅GN完整生成通过 `webrtc-7871k-arm-preparation-20261217-v1`，sdkBuildPassed=false，未开始ARM编译。RingRTC现代应用ICE候选已native bridge准备，HAP本次因RAM门槛暂缓，不把x86 shell factory结果当真实应用ICE。

### 00:35 另一精确版本与消息状态

0.102真实备份输出 `signal-backup-export-native-01022-20261217-v1` **28项PASS**：同430B上游canonical实际gzip410B+旧bucket padding131B→592B完整加密容器，与0.103的453B+65083B→65600B真实差异成立；独立Node MAC/AES/gzip/零padding均通过，完整安装清单含系统包锚点核验已卸包，临时dump清理。两版均只证明实际加密输出管线，不是全生产DB/完整云容器。组件finally删除自身文件，未声称shell独立读取私有cache。

三版冻结receipt源码/消息footer优先级已核对：`signal-receipt-source-boundary-20261217-v2`（v1旧版源码路径前缀错误保留）。生产接收SERVER_DELIVERY_RECEIPT(5)无需解密/不动ratchet，验证本地目标；消息footer按pending→read→delivered→sent；VIEWED单独、不错误计read，不把ACI/PNI合并归属。25接收/附件、13核心host回归及5真实旧WebSocket回环通过；服务生成送达回执为显式新场景开关，只在真实目标ACK后一次生成且不循环。普通会话原生候选 `signal-first-normal-compose-20261217-v3` 仅复制源码，原生依赖/SDK构建/设备双端尚待；不可直接使用。未来双端driver已补真实送达回执与冷恢复观测/麦克风拒绝，不采环境录音。

现代Android受控APK v2因Gradle严格校验拒绝明确替换的.module失败（上游未改）。`signal-fixture-verification-review-20261217-v1` 已对真实原物与隔离物核验：仅两精确SHA改变、模块依赖/其他variant/POM/其余AAD条目保持，严格模式保留，失败恢复/并发用户修改保留3测试PASS。v3/session96749排Wiki final之后；暂存校验XML仅在持重锁期间、finally按原字节恢复，仍未宣称APK成功。后续原物缓存选择按冻结源SHA筛选，不能因本地同GAV增加fixture而选择错原物。

## 2026-12-17 01:12 集中构建与新profile源码

- Signal首版普通会话v3双架构原生及HAP已PASS：`signal-first-normal-compose-native-preparation-20261217-v3`、`signal-first-normal-compose-build-20261217-v1`。含实际接收/服务端回执、生产消息footer、原生录音权限拒绝路径；尚未新双端设备回归。旧v6/v7证据保持，不覆盖。
- RingRTC2.72真实应用ICE组件HAP已PASS，`ringrtc-2720-app-ice-build-20261217-v2/application-build-report.json`，HAP SHA `c46ff7a80b2cde91793627188f8f9cab655ac3464dce980a98f916319b3caa10`；尚未设备ICE，不证明音频输入/远程通话。ARM仍仅GN准备。
- 三版个人资料新生产桥/OS AES-GCM字段/稳定账号密钥Asset broker已实现：`profile_key_metadata.h`、`SignalProfile.ets`、`SignalProfileKeyStore.ets`、`ProfileEncoding.ts`。三版冻结ProfileCipher字段桶/97B commitment、64B version、16B access签名核对通过 `signal-profile-source-review-20261217-v1`；14核心及3密钥并发/异步消费/竞争/命名空间host测试通过。三版SDK profile新桥双架构编译均PASS，分别 `signal-profile-probe-preparation-{0691,01022,01030}-20261217-v1/native/`。首版组件HAP当前构建中，尚无profile原生设备/Android profile向量/个人资料产品页通过；不发出自动read receipt，仍受消息请求接受/屏蔽/隐私开关等原版前提约束。
- 两VM当前保存暂停：Android `android-resource-pause-20261217-v2` helper77800；Harmony `harmony-resource-pause-20261217-v1` helper92083已官方正常-stop成功，Stop前后ram.bin从197120B更新为1111883776B。源71个安装包清单已保存，尚未恢复/不宣称QuickBoot可用。两边helper分别持设备锁；创建各证据目录RESUME可提前请求恢复，仍等待构建锁。不得另启VM或清除原AVD。
- 内存释放后SDK短HAP使用独立CPU2（mask4）但仍1核/768+512/同SDK锁，已由实际Node观测证实。现代Signal APK v3在持heavy期间严格登记两SHA，当前主Kotlin编译中；01:11仅其自有进程树由CPU0扩至0/1/6/7，4GiB/worker1/BelowNormal保持，审计 `signal-android-build-cpu-adjustment-20261217-v1`。不可继续称其全过程单CPU。Source XML只有本轮临时两SHA变化，最终恢复尚待完成报告。

### 2026-12-17 01:24 构建批结束

8.30受控Android完整APK v3 PASS，JNI实物验证通过，严格校验覆盖精确fixture SHA且源校验文件restored=true，原版trackedSourceChanges=[]。APK SHA256 3dfb735c8c1fa2df63372e3ade60c6ccff9fcbe3588963066fc850bec7987416；实际注册/H2原生待。Android同快照恢复PASS；鸿蒙已请求原AVD恢复，等待71包核验。

Profile 0691 HAP首轮类型错误已保留failed-Index.ets，固定template并复制到三个尚未完成构建的候选，native不变；v2因1371MiB<2816MiB在启动前resourceDeferred，未建/未装。备份及Profile原生设备helper使用完整包格式/系统锚点；RingRTC helper此前误要求Bundle字样，现改相同严格ID完整枚举和精确集合缺席，卸载在stop失败后仍执行。正式计数不变。

### 2026-12-17 01:33 首批恢复后实际回归

两VM恢复均PASS，鸿蒙71原有包集合保持。RingRTC旧已结束测试包由自身builder及旧ICE报告确认归属后独立清理，absenceVerified=true。现代RingRTC应用ICE v2实际失败于新SDK要求manual SRTP keys，finally卸包absenceVerified=true；失败保留。新bridge按锁定2.72 connection.rs实际X25519/HKDF-SHA256/AEAD AES256GCM密钥分割及四侧SDP设置适配，明确组件临时密钥不证明账户身份；源审查通过，实际增量编译正在等待原2000MiB资源门槛（单CPU4/worker1/BelowNormal）。旧产物不覆盖。

Android8.30原生注册v1/v2均结束失败且uninstalled/absenceVerified=true。v2观察到真正Google PhoneNumberHintActivity；原版PhoneNumberEntryScreen明确初始化时启动此可选提示。首个取消保护要求GMS内部launchedFromPackage直接等于Signal而未执行，因此保持失败；后续仅对已实测精确提示组件且Signal还在栈内按Back取消，不读取设备号码/账号，也不选择真实号码。完整APK冻结不改；实际注册/H2仍未通过。

### 2026-12-17 01:39 三版Profile与新Ring候选批建

Harmony已在各路遗留包清理收尾后再次官方正常-stop保存，helper73878，证据 `harmony-resource-pause-20261217-v2`；62包基线、原数据保留，仍负有恢复核验义务。Android保持在线。第二helper补TCP HDC自动重新tconn及保留已存在snapshot启动参数，不重复加参数。

Profile候选0691 v3、01022 v1、01030 v1 HAP全部构建PASS；旧首轮类型失败和资源defer保持。三份尚无Profile设备通过。

RingRTC显式SRTP bridge真实增量native PASS，SHA35bce3c8757f87880fdad66db1e24ae4f7b9d8a69d6c076087ca6adb88bfb43a；新的应用prepare/HAP均PASS。`finalize_ringrtc_app_harness.py`调用独立低内存ELF reader验证构建时全部源与receipt，并将实际HAP内SDK/bridge的全部ALLOC节、程序头及dynsym/dynstr运行区与输入逐项等价比较，均PASS；实际嵌入SDK SHA8fe7d8d0a039a4c0895100fff2f8af281a3731b80bffe4562f5a9f4794b4ca01，HAP SHA5225c95734ed3820b2313c299bfecff24531fb808df0982ab398bba1b9abe3ff。身份报告 `ringrtc-2720-srtp-app-identity-20261217-v1` 可作下一设备轮build-report；不能把压缩/strip后SDK与原输入SHA混同。新设备ICE尚待。

Android8.30注册v3已实际取消PhoneNumberHint、确认测试号码、请求并输入验证码，原生POST /v1/registration抵达fixture但400，失败及清包缺席均保留。锁定源ByteArrayToBase64Serializer明确encodeWithPadding，新fixture此前仅收旧unpadded长度；已改严格接受两种规范编码、拒半截padding/非零尾位，内部规范化保证同公钥重试不产生冲突，未改SDK/密钥算法。15项注册/真实TLS-H2/WebSocket host回归PASS `signal-registration-wire-host-20261217-v1`，实际Android重跑待其他Android短轮收尾。

### 2026-12-17 01:47 个人资料生产字段后续（未替换冻结候选）

按三版原版ProfileCipher/ProfileApi继续补canonical：支付地址ProfileCipher.encryptWithLength为signed little-endian长度+554字节桶，550B原始上限、582B加密字段，保留正文末尾零并拒负/越界长度；OS GCM包装函数复用真实加密。核心15项PASS（Windows node --test子进程受限，直接node同测试文件运行PASS）。`SignalProfileWrite.ets`按原版完整字段构造SDK版本/commitment+真实GCM name/about/emoji/number-sharing/payment密文，现有avatar/sameAvatar/badge状态由调用方显式提供以免文本更新重置；所有临时密文缓冲finally清除。RegistrationTransport接受字段写入，不重试有副作用请求，新头像未接完整上传前明确拒绝该分支。

这批是新canonical源，尚未独立SDK编译/OS原生/完整Profile UI通过；此前三份已冻Profile HAP仅含最初五字段/Asset验证，不能用其将来PASS冒称新支付字段和新发布管线通过。Profile页面、现有远端字段恢复、头像流/上传、任务角色仍待。

### 2026-12-17 01:53 现代注册31位ID的真实源差异

Android注册v4在规范base64修正后仍收到fixture invalid_registration_keys，整轮失败并已cleanupCompleted/absenceVerified=true，早停避免空等。查两版原版feature/registration/RegistrationRepository.generatePreKeyId，均为SecureRandom.nextInt(Int.MAX_VALUE-1)+1；早期source用Medium.MAX_VALUE。旧mock和Harmony NAPI/TS都误限24位，属于真实迁移缺口。已按显式版本增加mock注册limit（旧默认不变）、prepare_harmony绑定ProtocolProfile、LocalIdentity随机范围、远端签名/PQ验证及Native生成/恢复/remote bundle对应参数；普通one-time batches、device/registration通用24位边界未扩大。两版冻结源归档审查PASS，6项注册wire host通过。新bridge尚未重新编译/设备，不将三份旧Profile HAP覆盖或冒称包含本改动。

补充：现代31位ID还关联加密会话last-resort replay日志，原正则只允许8位十进制，已改按版本实际上限验证10位及原公钥前缀；16核心通过，新恢复测试最初误对可选未初始化数组push而失败，修正测试设置后该跨模块冷读断言通过，其余25条在首次整轮均通过。新现代0.103 Profile v2已真实双架构编译，组件新增高ID签名/PQ私有记录序列化恢复和完整字段payload（含554B长度前缀支付字段）；旧三个Profile HAP不改，v2 SDK构建待收集。

OS GCM返回格式另按[官方CryptoFramework API](https://developer.huawei.com/consumer/en/doc/harmonyos-references/js-apis-cryptoframework)复核：加密doFinal返回密文并附16B tag，解密将tag送GcmParamsSpec、ciphertext送doFinal；实现与声明一致，尚不能代设备通过。

### 2026-12-17 02:00 现代完整字段候选SDK成功

0.103 Profile v2双架构native PASS，HAP初轮仅测试页native隐式类型/nullable变量报错，已保留failed-Index；显式类型与作用域修正后 `signal-profile-probe-build-01030-20261217-v3` HAP PASS。包含新canonical ProfileWrite/支付字段、ProtocolProfile和31位Native/TS/冷读策略，不覆盖初始三份已冻HAP。host verifier兼容旧五字段结果；schema2要求独立AES-GCM验证完整10字段payload/LE payment framing/原始桶，不能借旧PASS套新分支。新候选仍待实际设备，无Profile UI/真正HTTP发布/Android profile向量通过。

原版8.30注册v5/session93887当前实际重跑两处源契约修正（规范base64及31位signed/PQ ID）。所有SDK构建目前已退出；Harmony维护73878仍保存暂停，最晚02:04:45自动请求恢复，测试批结束可提前RESUME，必须采集恢复与62包集合核验。

### 2026-12-17 02:16 真实Profile27与后续ICE

`signal-profile-native-01030-20261217-v1`实际新0.103组件27项全PASS：真实SDK metadata/独立access向量/31位signed与PQ记录序列化恢复、OS AES-GCM五字段及篡改拒绝、异步借用清除、真实Asset稳定/服务隔离/精确移除；schema2完整profile payload包括LE支付字段经独立Node AES-GCM解密/零padding比对PASS。own包uninstalled/absence/UI dump cleanup均true。明确coldAssetRestorePassed=false、完整Profile UI/真正HTTP写入/Android profile向量未过；首版与0.102 Profile设备仍待。

Ring应用ICE v3在前次manual-key修正后暴露V4 canonical SDP固定video m-line、组件仅audio transceiver的实际失配；FAIL保留并精确清包absence。按SDK真实VideoSource/VideoTrack补两端收发器且set_enabled(false)，不申请Camera/Microphone、不推视频帧，不冒称媒体I/O。新native `ringrtc-2720-srtp-x86-link-20261217-v2`、新HAP build-v2及actual embedded ELF identity-v2全部PASS；新device待WP/Wiki窗口之后，不堵其他项目。

Harmony维护v2已恢复PASS，62包集合一致；Android维护v3仍到15min预算自动恢复后待收集。Wiki测试APK独立缓存构建15752已PASS并事务恢复2626生产源/旧观测源/旧APK及生产38854全部SHA不变。当前Root无SDK/重编/设备runner，已交WP Actions/nativeHTTP→Wiki agent；Element后续同冻HAP修browser异步前台竞态，之前失败已清双包。注册v5真实绑定200但PIN收尾未操作即等待auth通道，旧失败保留；现代PinCreation真实OptOut路径driver已按锁定源准备，下一Android窗口再跑。

### 2026-12-17 02:39 进程退出实因与修复候选

ICE device v4空结果实际是本轮自有进程13131四秒内SIGSEGV，finally own包absence=true/cleanupErrors=[]；旧helper把空AssertionError再误标“cleanup failed”的误报已修为异常类型+内容。仅本应用的公开faultlogger文件已私有归档，SHA/前8栈在owned-crash-metadata，llvm-addr2line对实际同运行区原库定位Rust_createPeerConnection/scoped_refptr::AddRef → RingRTC原API中Option<VideoTrack>.map_or_else会在C++borrow前drop其临时owner。本bridge此前把最后strong owner移动进去，故已改各边Some(video.clone())、本地owner保留至PC释放；不改原SDK/加密/TTL。新native v3待收集，之后唯一新HAP/实际ELF/设备轮。helper另补启动ownPid与运行存活检查，并只采hilog -P本PID，不再收全设备日志。

Androidv7真正完成精确号码、验证码、注册200、原版Compose PIN opt-out，整轮仍因消息socket未连失败并clean=true。当前实际屏幕已到legacy XML Set up your profile/given_name/button Next；下一driver需完成该原版流程再等连接，不能把UI前置未完成冒称H2失败。v6手机格式化快打曾数字移位，确认guard未批准错误号码；现按真实逐位键入并UI精确核验，v7一次成功。

为解单独RCP/Ring短SDK内存门槛，Android当前维护v4/helper50838已正常保存暂停，15分钟自动恢复并校验完整包集合；HARM不受停机且Element同冻v3活动轮包必须保留到其finally。旧维护v3已PASS恢复且包集合一致。WP RCP一份短HAP当前已PASS，Root新Ring唯一候选待；无full Gradle重建。


### 2026-12-17 02:58 ICE真实连接与音频初始化排查

RingRTC device v6实际双方ICE checking→connected，5个候选分别应用5个，源SRTP派生一致且无相机/麦克风授权或捕获；整轮仍FAIL：当时audio outputs为空。原报告保留，不能据此认定完整音频、RTP/TURN或Signal账号通话。该轮own包卸载/独立absence/cleanupErrors[]。

进一步核对锁定原版audio_device_module.rs：启动先向worker队列发送输入/输出RefreshCache，随后started_signal.send即允许factory返回，worker.work才开始消费；立即读输入与输出并非就绪屏障。新平台adapter对真实cache实施最长2秒/20ms有界观察并记录attempts/elapsed；若路由始终缺失仍原样返回空，严格设备验收不放宽。这是待设备验证的时序假设，新SDK/HAP尚未构建，不能覆盖v6失败。


### 2026-12-17 03:05 生产注册Profile密钥衔接

canonical RegistrationTransport已接注册前OS Asset稳定密钥→真实SDK独立deriveProfileAccessKey→accountAttributes.unidentifiedAccessKey（16B、规范Base64）→成功ACI响应后adopt同一密钥。预注册owner按service+E164独立namespace，最终owner仍service+ACI；请求失败/冷重试复用，冲突拒绝覆盖，派生临时access与借用key清零，暂保留pending alias供已提交但超时的重试。真实业务函数8项host PASS，包括生产register第一次500不adopt、第二次200复用同一access并归属最终ACI；不是仅mock目标结果。新增独立FFI只调用各版signal_profile_key_derive_access_key，未用伪ACI计算版本或commitment。三版本双架构准备/编译正在进行，HAP与设备待，现有冻结旧HAP不含此变更。

现代Android v8真实进入会话列表但显示device no longer registered，整体消息socket仍FAIL，清包absence/cleanupCompleted=true。新受控H2服务添加有限非敏感协议/布尔/状态码观测用于区分端点、解析与认证；不输出credentials/任意path/body，不放宽401。5项真实TLS/H2 host测试PASS，下一次原版实际运行待Element Android窗口。


### 2026-12-17 03:17 三版Profile短建与原版JNI loader遗漏

新Profile注册生命周期v2三个版本双架构native及HAP均PASS（signal-profile-registration-hap-{0691,01022,01030}-20261217-v2），含独立原SDKaccess派生和真实Asset pending→ACI adoption测试页；设备仍待。v1首个HAP因回归页NAPI返回缺显式类型失败，旧候选保留，修为Uint8Array后新候选重新源绑定/构建，未放宽ArkTS检查。

Ring cache-ready新HAP v2/identity v2均PASS，HAP94f184483a8053b1c22d23ed0fa309db832034566af452cb6d5679710fda3f28；identity v1只是错传preparation report文件名的失败，保留后用实际preparation.json独立v2通过。音频/ICE新device仍待HARM恢复。

原Android v9完整注册/PIN/Profile已操作但消息连接FAIL，并已uninstall/独立absence/cleanup true；7次实际TLS/H2进入受控服务，未见CONNECT。own PID限定日志确认真正SDK ws认证遭403后deregister，未跳安全检查。已发现原Native.kt优先loadLibrary(signal_jni_testing)，此前只换production JNI，testing仍原上游端点；因此旧JNI身份校验并不证明实际消息库已受控，旧失败不得算外网限流跳过。新构建增加原版libsignal-jni-testing真实superset，不把production冒充testing；AAR仅两x86入口允许变更，JVM API/其他ABI/POM不变，APK分别检查两库实际strip身份。3项真实ZIP边界测试PASS，真实both JNI构建22893进行中，新APK/原生认证待。


### 2026-12-17 03:41 真实设备闭环与原APK现状

ringrtc-2720-cache-ready-device-20261217-v1严格整轮PASS：真实输入/输出第2次枚举21ms就绪、双方ICE connected、各5候选应用/源SRTP同值；只观察真实cache，没有制造设备或放宽旧断言。无mic/camera权限、无capture/媒体RTP/TURN/真实账号通话；已卸包独立absence且cleanupErrors[]。此前v6缺输出失败保留，原异步初始化假设获得实机支持。

三版signal-profile-registration-device-{0691,01022,01030}-20261217-v1均30项实际PASS，独立Node完整字段AES-GCM认证/桶/支付长度验证PASS。旧SDK两项拒绝现代keyId、现代SDK两项10位record恢复按各自源profile执行；均实际Asset pending复用/ACI adoption/alias移除/借用清零。三轮各包uninstalled/absence/UI临时文件清理true；coldAssetRestorePassed/androidNativeProfileVectorPassed/fullProfileUiPassed仍false。

两JNI新原APK构建signal-android-8300-controlled-both-native-build-20261217-v1已PASS，597任务4执行/593命中，7m33s；APK ac62ca5c022e35208c7495261dc8c23f5bcc6c2a33ed7ea97c9e0811fb2af0bc /243285623B，testing原输入6f4c1400→实际08a83813，production实际ae763ac7；dependencyVerificationDisabled=false、临时XML恢复、源diff[]。与旧APK所有ZIP入口独立对比仅testing库与三个META-INF签名项变更，DEX/Manifest/资源相同（previous-apk-entry-diff.json）。

v10已实际从新testing SDK抵达受控HTTP2 CONNECT并200（无认证），但号码页未出现/回Launcher，整轮FAIL；包uninstalled/absence/cleanup true。ownPID日志无捕获到致命异常，未把它推断成业务迁移失败或外网限流。driver新轮准备按原Launcher MAIN/CATEGORY与0x10200000启动，force-stop本轮新装包后冷启，归档am start Status/firstPID/启动私有日志并核对存活；90s不变。现代认证消息验收要求实际客户端WS数据或精确ACK，6 TLS/H2 host PASS，不靠服务端200判断连接。

14767 HARM维护恢复已收PASS/62包一致，新VM23464；Android helper4127已保存暂停原AVD27172，预算至约03:46，需最终恢复/完整包集合收尾。Root设备轮全部清理后交Wiki，Wiki正式43图v3现已整轮通过。新的两现代完整会话v3已准备（复用真实profile v2两ABI并绑定协议/备份profile），HAP待WP/Element短SDK批后，不能用旧HAP代替新Profile归属/回执路径。


### 2026-12-17 04:48 现代注册原生通过与清理

同冻完整modern01030 HAP33441ace…，单Harmony registration-native-v3四项PASS（验证码拒绝/会话恢复、ACI/PNI服务端bundle、冷账号及冷设备公钥匹配）。系统IME仅基本本地模式/默认26键，无全量云权限。v1/v2首启IME失败原样保留，均已uninstalled/absence；v3亦两字段true，服务器/映射已结束。双端matching-message-v2–v5旧失败保留：HARM离线或IME拦截，原Android认证通道v11通过不替代完整双端往返。Root已交WP Reader v5的SDK/HARM窗口，下一轮同版8.30 dual-v6仍待。

内存不足500MiB时Android以官方正常stop保留userdata冷停，helper64451，android-cold-maintenance-v2仍有恢复/全包一致核验义务，禁RAM快照复用。HARM独立隐藏console恢复62包一致PASS。原版同签ProfileCipher instrumentation只编译PASS16.39秒，未安装未执行；正式行为186/1087不变，agent_result不开始。每结束轮卸自己双端测试包并独立absence，保留预装与未结束任务；共享UI dump临时文件读后精确finally rm已补。


### 2026-12-17 04:54 头像字节加密生产源与保留的原生失败

新增SignalProfileAvatar.ets实际OHOS AES256GCM，匹配冻结ProfileCipherOutputStream/InputStream nonce12+无padding内容+tag16，不把图像送入Profile文本桶/trim。返回前完整认证，临时字节和SymKey释放。宿主avatar-host-v1三项通过（独立Node AES-GCM，空/二进制/65537字节、篡改/错误key、异步输入所有权）。首宿主曾发现Buffer slice别名破坏调用者输入，已改new Uint8Array复制。native avatar-device-01030-v1失败Cannot read property data of null，原Profile30路径在此之前继续通过；该轮包absence/uninstall/UI临时clean均true，失败不覆盖。已按平台认证后空明文null的差异适配，非空null仍拒绝；新candidate work/signal-profile-avatar-01030-20261217-v3待HAP/native，仍不claim头像UI或上传通过。native候选schema3将5组avatar独立Node认证纳入严格验证。

Profile probe准备器已支持精确SDK+C++源+双ABI库+协议/备份profile哈希核验后复用原库，保存63源manifest，免重复Rust编译。8.28 SDK01022本地受控网络源已prepare，尚未JNI/APK；原密码学/TLS1.3/H2保持。Root窗口已交Wiki，Android helper64451仍冷停待恢复/全包一致。


### 2026-12-17 05:04 Avatar空数据和上传管线继续

头像native-v2实际空GCM roundtrip/nonce与tag拒绝都已通过，后续参数错误明确是probe的Base64Helper不接收空数组，未进入下一length；空内容编码改为标准空串，未放宽GCM。旧整体FAIL/包absence/uninstalled/UI temp清理真。新candidate profile-avatar-01030-v4仅prepare待SDK，含生产multipart上传方法；头像上传调用仍未原生通过，更未头像UI。原HTTP资料读写接同一store，新增原9字段/opaque CDN multipart，无账号认证转发CDN；宿主生产上传3、实际HTTP外部form3都过，原H2六项/WS五项过。

原Android同签参考v2构建通过15.594秒，11da76caf7f671046811c3d7b651d3dd1ec485f8329c18fc648733f4e63f6bc4/16853B，真实Dex10320B、incoming完整fields+writePayload4169B，5原源SHA包含原两AvatarStream。源调用原OutputStream分段写/原InputStream 1/7/16/17/64块读/篡改拒绝/HARM支付真实decryptWithLength，仍prepare/build-only、未设备执行。device.py增冻结v1/v2选择及原avatar/payments断言，安装原ac62和observer后双包各自finally独立absence，不动原装包。

WP Reader v7整轮通过/清包，Wiki shared/inflight两原生整轮通过/清包；现Element新SDK/HARM窗口。Android维护64451最晚约05:12恢复并全包比对，Root随后同版8.30 dual-v6优先，保留所有旧失败与正式186登记，agent_result未开始。


### 2026-12-17 05:59 实际同版单向、Profile双向与发送证书缺口

modern matching-message-dual-v6整体FAIL保留，17项Android实际检查过，包含HARM真密文→原8.30 JNI解密UI/请求接受；原Android回发Pending，未进入发送SDK。原8.28/8.30 IndividualSendJob的SealedSenderConstraint要求新鲜发送证书，旧fixture缺delivery API，不能绕过全局约束。两端own包uninstall/absence/AndroidcleanupCompleted全真。新增sender certificate真实服务API带隐私两类型、授权/过期/未准备503；7项真实TLS/H2及原5WS/3Profile都过。原Android同签native certificate oracle standalone-v2真实签发/链验证/错误根/过期/篡改拒绝过并清两包（v1只是helper参数漏size，已清包保留）。

找到原Gradle缓存官方libsignal-client0.103.0 JAR156680488B，原verification-metadata SHA f8608205de269abb88d8ffed4c01cf4bc17b71a54f04703fabb566d160a79deb；5个依赖逐原校验锁核验。host_sender_certificate实际Windows JNI签发PASS4.9秒/峰86MiB，原signal_jni_testing_amd64.dll30660096B逐JAR entry hash相符；Java64MiB/CPU1无网络、不安装应用、无私钥输出，生产trust root/APK不改。CLI --sender-certificate-oracle改用该真实同版宿主服务，无额外Android observer/应用重启；自然等原客户端fetch证书，45秒reply断言不改。此为identified路径，sealedSenderInteropPassed=false；HARM0.102/0.103自身全局证书缓存/轮换/发送门控仍P0缺口，不能称已对齐。dual-v7待。

原Profile device-v2 actualPASS（参考v3e24e2fa1，旧v2被D8的j$.util.Optional ClassCast卡住整体FAIL/双包absence）。五字段HARM→原Android、元数据/支付和原avatar分块/篡改验证过。HARM profile-avatar-v5加入原Android652dfb83…结果及46f45401…报告，HAP build-v3 PASS；device-v3实际49check全真，Node独立5field/fullwrite/5avatar认证真，包absence/UItemp clean。包括原Android→HARM五field/metadata/payment/avatar；HARM头像→原Android与完整Profile UI/上传原生仍待。原Node verifier自身androidNativeProfileVectorPassed=false不回写。

profile_name_icu.c独立系统ICU模块真实两ABI编译PASS16,760/18,352B、峰14MiB，保持Java trim<=32、128 UTF8字节/真实grapheme、原CJK block/property排序；未HAP/device/原Android差分/完整ProfileUI。source-preparation-v2因原MAX常量是alias非literal失败保留，v3已精确校验两个常量并冻结5源。

当前维护33008已恢复PASS62包并收；Android44729正常冷停保留userdata/包基线，约06:20预算，待恢复及全包一致。HARM Element52756唯一完整轮，Root无SDK/设备等待器。WP private整轮真实ArrayBuffer PNG warm/cold decode+取消EOF已PASS清包，Wikiorigin2/Agent5已短建冻好待Native。正式186/1087、0/64、0/38不变，agent_result不开始。


### 2026-12-17 06:25 现代消息重跑与证书生命周期源实现

modern dual-v7原版8.30注册/真实认证SDK通信通过，但受控服务官方JNI签发器在可用内存不足1024MiB时主动拒绝启动，整轮FAIL保留；Android自有包卸载及完整枚举absence、服务和映射清理通过，鸿蒙尚未安装。没有降低资源门槛或修改原版发送约束。

新增PreparedIssuer先校验原版Gradle校验和、编译并加载真实Windows JNI，限64MiB JVM/128MiB编译、单核/低优先级，等待一次公开的实际注册身份后签发；等待上限1200秒，finally关闭自有进程。独立准备/真实签发/反篡改、错根、过期负例PASS见signal-official-host-prepared-issuer-20261217-v1。私钥仍只在JVM/native内存，生产信任根未改。Android维护v4恢复同一AVD并完整包集合保持PASS；modern dual-v8现进行中，尚未宣称互通成功。

主源另新增SenderCertificates：复用OS密钥保护的加密记录，按冻结两版phone-numberless/分享设置计算required与all类型，真实SDK解析expiry；逐项落盘、仅跳过非必需类型HTTP拒绝、传输失败和必需类型拒绝传播，完整成功才更新rotation时间。当前尚未构建新原生桥、未连接普通发送页或后台重试调度，也未设备验证；不属于旧冻结HAP或已通过范围。宿主回归只验证持久化/错误/并发编排，不以metadata double冒充真实证书解析。


### 2026-12-17 06:34 同版本双向整轮完成

modern dual-v9已整轮PASS，Android21项/Harmony15项，实际双向密文、原版解密显示与请求接受、HARM冷恢复及双端独立清包通过。首次认证请求即真实JNI签发消除了v8初始503时序；v6/v7/v8原始失败保留。正式统计不变、agent_result不开始；精确哈希和未覆盖普通Chats/生产sealed-sender/后台轮转范围见[专项记录](signal-modern-message-dual-20261217.md)。Android维护v5空闲暂停保留包/数据，Wiki优先串行建origin-v4/Agent-v8，然后Root新metadata桥两ABI与HAP；其余路暂不排队。


### 下一步发送证书客户端闭环（未完成，不计入v9）

先用新HAP在真实OHOS SDK解析两种签发证书的expiry，并保留原Profile/头像回归；随后补0.102/旧ABI编译与版本绑定。真正发送门控须放在首次加密/预密钥副作用之前：先加密落盘明文待办及稳定ID/时间戳，缺失或过期证书时保持Pending与冷恢复，再由约束满足后排空；不能简单在现有已加密outbox后加网络检查就宣称原JobManager对齐。同步迁移后台轮转单实例队列、原24小时寿命/网络重试、服务器时钟偏移、前台刷新/唤醒和号码分享设置变化后的required类型重算。部分成功逐项落盘、非required HTTP拒绝可跳、required拒绝/传输失败保留待办，成功整轮才更新rotation时间。当前SenderCertificates仅完成这一缓存/顺序/失败编排基础，尚无全队列或设置UI证明。

后续生产sealed-sender路径单独实现与验证。v9只是identified，同版本Windows SDK测试签名及本机CA不能替代原客户端真实sealed-sender收件校验；如果受控服务使用测试信任根，须作为双方一致且可审计的外部服务身份配置，保留真实SDK的正确/错误根、过期和篡改检查，不改成跳过验证，且不得倒改v9生产信任根未改的范围陈述。


### 2026-12-17 08:13 姓名生产集成、版本策略纠正与资料读取

- 新证书/Profile/头像真实Native53项PASS，证据`signal-sender-certificate-device-01030-20261217-v1`，两种证书真实SDK expiry及非法字节拒绝，包/完整BM absence/UI全清。原Android observer-v4实际49组姓名/5头像逆向分块解密PASS；与HARM实际OS ICU姓名逐字段49/49一致，`signal-profile-name-avatar-dual-comparison-20261217-v1`。Android ICU78.3/HARM74.2，不扩大为整个Unicode域一致。
- 姓名真实C/OS ICU模块接入canonical生产三库打包、类型及8.30版本守卫。`signal-profile-production-name-native-build-01030-20261217-v1`两ABI、HAP及`signal-profile-production-name-device-01030-20261217-v1`真实56项均PASS；含生产wrapper、旧Profile/头像、独立GCM回归，own包/BM absence/UI清。完整Profile编辑发布UI/实际HTTP上传仍待。
- 原8.28与8.30发送约束不能共用：8.28为进程AtomicBoolean latch，失败检查不清已true状态，RotateJob直接markValid；8.30为expiry+设备减服务端时间偏移，并有前台/服务时间refresh。源码与策略已拆开，旧笼统表述撤回。`signal-sender-certificate-version-policies-host-20261217-v1`13项PASS绑定两版未改原源码；8.28完整客户端接线/普通发送队列仍未完成。
- 新增生产`SignalProfileRead.ets`、原ProfileCipher nullable/nonzero boolean读取及authenticated own-version GET，保留缺失字段为null而不误重置隐私/头像/徽章；任一GCM失败不发布部分资料，payment借用结束清零，读取无PUT副作用。`signal-profile-read-host-20261217-v2`11项PASS，使用实际原APK输出SHA865d343f…，不是HARM Native或完整Profile UI。v1的10/11FAIL是测试误把原APK22字节payment预期写成另一HARM4字节样例，原证据保留，现依据真实冻结原结果纠正；生产解密未为此改动。新Native模板增加聚合原密文、缺失字段、篡改拒绝和本端支付末尾零验证，尚未prepare/build/device，不倒改旧冻结包。

成功、失败或中断后均finally卸载该轮拥有的两平台包并独立完整枚举核验。预存包、未结束轮次与合法持久服务保留；`agent_result`未开始，正式行为/全快照/38任务接回计数不变。


### 2026-12-17 08:21 聚合读取63项真实原生PASS，转普通Chats双端

`signal-profile-read-prepare-01030-20261217-v1`73源+三native库精确复用；HAP短编17.891秒实际768/512/单核/进程缺席PASS，HAP33881388…/81,018,115B。`signal-profile-read-device-01030-20261217-v1`63项全真及独立Node五字段/完整write/五头像认证PASS；包括真实原Android聚合密文读取、missing不写默认值、后字段篡改无部分提交、payment借用清零、本端末尾零及旧56项。安装前实际3309MiB/门槛2048；own包/full BM absence/UI全清，Android未安装，不称完整资料编辑发布UI。

下一独立`--conversation-text`复用dual-v9同冻APK/HAP，无重编原客户端：普通Chats直接取原Android密文并真正解密/ACK，同session再发文本由原Android原生UI解密/ACK；三条历史、pin/archive及cold。driver源码已准备/语法检查，尚未Native；单独保留发送证书全生命周期/8.28与sealed-sender缺口。新driver记录自身精确源码，并以实际消息ACK/新消息专属status等待避免旧容器存在的异步竞态。先等Wiki当前轮及设备交接、Android维护正常恢复和全包集合核验，不与未结束轮并装。
