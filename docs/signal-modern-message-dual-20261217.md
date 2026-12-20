# Signal 8.30.0 / libsignal 0.103.0 双向消息回归

2026-12-17 06:32，`signal-modern-01030-matching-message-dual-20261217-v9` 整轮通过。未开始 agent_result；本项不提升正式全客户端、任务快照或四向验收统计。

| 项目 | 冻结身份 |
| --- | --- |
| Android 源版本 | v8.30.0，d8d36376f480eb4669efe8bfee94b2c196a9f7bd |
| Android APK SHA256 | ac62ca5c022e35208c7495261dc8c23f5bcc6c2a33ed7ea97c9e0811fb2af0bc |
| Harmony libsignal | v0.103.0，真实 OHOS FFI |
| Harmony HAP SHA256 | 33441ace0ee80599e5359c6cedebb80478828b897e445bd2dce956c74da448f4 |
| Android 检查 | 21项全通过 |
| Harmony 检查 | 15项全通过 |

真实验证范围：原版 Android 完成号码/验证码、实际 ACI/PNI 密钥注册、原版 PIN 退出选择、原版 Profile 初始化和已认证 SDK WebSocket；鸿蒙实际注册、双命名空间一次性密钥发布、冷启动后同账号和同密钥恢复。鸿蒙真实 libsignal 建立会话并发送密文，Android 实际 ACK、打开消息请求、解密显示和接受请求。Android 在同一真实会话回复密文，鸿蒙解密并 ACK；再次冷启动后从加密本地存储恢复相同明文，未重新请求预密钥。

外部服务的 sender certificate：原版 Android 首次真实认证 GET 时，由原版 Gradle 校验和约束的官方同版本 Windows JNI 签发，严格绑定本轮实际 ACI、号码和实际公钥；两种隐私类型均真实 HTTP 200。实际签名及错根、过期、篡改拒绝均由官方 JNI 执行。64MiB JVM 提前加载以避免两台虚拟机运行时再增加编译压力，限一次注册、等待有界，私钥不落盘。未修改生产 sealed-sender 信任根，未绕过 SealedSenderConstraint；本轮使用 identified transport，**不构成生产 sealed-sender 互通证明**。

清理已完成：Android uninstall/完整 PM 枚举 absence，Harmony uninstall/完整 BM 枚举 absence；Android 自有 ANR 弹窗缺席、UI 临时文件、反向端口、外部服务及签发器自有 JVM 进程均清理。未动运行前已有包。

证据：

- [父报告](../audits/native_dependency_migration_20261210/signal-modern-01030-matching-message-dual-20261217-v9/report.json)，SHA256 `e05425551a17e3e0b9b8421084ad909fcef830a9a9446fd971fc3f10a2706283`。
- [鸿蒙子报告](../audits/native_dependency_migration_20261210/signal-modern-01030-matching-message-dual-20261217-v9/harmony-sender/report.json)，SHA256 `435ef492f9b6e4991b662886098612c387a696f036006673d9452b433212da18`。
- [实际 SDK 签发器报告](../audits/native_dependency_migration_20261210/signal-modern-01030-matching-message-dual-20261217-v9/sender-certificate-oracle/report.json)。

保留失败：v6仅完成鸿蒙→Android，原版回复被缺证书约束阻塞；v7在1024MiB资源门槛前拒绝启动签发器；v8真实签发成功但准备晚于原版首次 GET，初始503触发原版延迟重试，60秒内没有再次获取。三轮的失败和清理证据均原样保留，没有调长发送断言或绕过约束。

仍待：8.28.4同版本消息对照、现代附件和普通Chats完整路径、证书缓存/隐私设置/后台轮转及队列门控实际接线与冷恢复、生产 sealed-sender、群与联系人、完整Profile UI/上传、生产数据库/备份和通话等保留范围。本轮鸿蒙经过注册组件的实际发送/收件UI，不把它当作普通Chats全部交互通过；源中新写的SenderCertificates和metadata桥也不在上述冻结HAP中。
