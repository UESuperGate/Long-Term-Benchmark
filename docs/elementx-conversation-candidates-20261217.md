# Conversation 两版本独立候选

2026-12-17 08:47，本批仅构建和身份核验通过；未启动设备、未安装包、未恢复维护中的虚拟机。正式任务、完整客户端、相机、ARM 真机通过均为 false。既有 final members 整轮 PASS、base members 整轮 FAIL 和最小 base SDK logout PASS 各自保留。

| 候选 | Android / SDK | 冻结 HAP SHA256 | 实际包内桥 SHA256 |
| --- | --- | --- | --- |
| final | 26.08.2 / 26.08.19 | 79b645cf784971f162d9deca714a98bc3e5c811b70791d8e17938dbfe5b265b4 | 32437cbbf628e2263fe3b3e0e2b746f5fa84a613d72ef780e3a04fe0c36c95cf |
| base | 26.05.0 / 26.05.6 | dea9d231bfd1a977b15d5e8f56e6703d64a8ac54115bfdaab819dc11f9b3622a | aac87ece707a1138b8144fa6a1bf52c92af9a1930a096d0685c99a3a4326d174 |

工作目录分别为 `work/elementx-modern-product-final-conversation-20261217-v1` 和 `work/elementx-modern-product-base-conversation-20261217-v1`。从各自 members 冻结候选另建，旧目录未改。新 HAP 各 61 / 60 个源输入，SDK 版本与各自旧候选相同，桥新增输入不借用旧设备证据。

新增真实 SDK 接线包括：房间 marked-unread、清未读后按公开/私有 ReceiptType 标记已读、Timeline 回执、typing 发送与回调订阅、启用发送队列。Room 列表从实际 RoomInfo 投影 readState，使原有 Unreads 过滤和五秒刷新可读取 SDK 状态。接收订阅按 client/room 持有真实 TaskHandle，关闭尝试取消两种任务，迟到 callback 仍消费 RustBuffer，损坏记录明确失败。

两版精确 Kotlin ABI 检查分别 final 123 显式 / 59 异步、base 121 / 58；13 个关键符号在各自原 SDK ELF 中均为实际已定义函数。宿主测试使用真实生产函数、生成记录解码器和合成 SDK，覆盖严格参数、写操作次序、callback 生命周期、RoomInfo 身份与 readState 字段；这些结果不等于 SDK 或设备执行。

构建串行使用 CPU2、BelowNormal、HAP 开始可用内存 8427 / 8189 MiB；实际子 Hvigor 均观察到 `--max-old-space-size=768` 和 CPU2，Java 构建日志为 512 MiB / 单处理器。原生构建前为 8548 / 8262 MiB。第一次 final HAP 在打开共享 AppData 构建锁时 PermissionError，Node 未启动；失败原样保留。第二轮经原锁完成，不绕锁，不改冻结输入。

实际包内 SDK 分别仍为 final `310660f12bba7e0ebdb86413f077de3361c5d1d37a835d92a9aa1cb8b14e1df6`、base `a4066e7b5012359e32e776a567902abf7862bb38bae275e454c691ae0771eeae`。两包的桥和 SDK 均逐项核对 ALLOC 段、程序头、dynsym / dynstr 等价，允许工具移除不参与运行的调试内容。构建结束自有 Node / Java / clang 等进程残留为空，核验时可用 8227 MiB。

后续真实回归 driver 已准备 `--verify-product-presence`：在原产品 OAuth / QR / 双向密文 / Profile / 通知 / 成员之后，另建并最终停用独立 REST participant，双向检查真实 typing 事件及消失，实际 SDK 标记未读/已读与独立 account_data 对照、冷启动和 Unreads 过滤；仍保留最后 SDK logout + whoami401。无需额外相机输入。它尚未执行，不声称公开/私有回执隐私、发送失败重试完整性已通过。原 QR 120 秒和成员五秒自动刷新不放宽，安排单轮约 12–15 分钟，避开维护恢复。

本轮未安装任何包，故不伪造设备 absence；未来所有成功、失败、中断回归仍必须清理本轮安装且此前不存在的 subject / peer，分别枚举核验，并停用本轮临时账户、移除新增映射及专用服务。

证据：

- [完整批次](../audits/elementx_modern_20261216/conversation-build-batch-v2/report.json)
- [构建后进程及实物核验](../audits/elementx_modern_20261216/conversation-two-version-build-release-v1/report.json)
- [final 实际包内 ELF 绑定](../audits/elementx_modern_20261216/final-conversation-candidate-native-runtime-v1/report.json)
- [base 实际包内 ELF 绑定](../audits/elementx_modern_20261216/base-conversation-candidate-native-runtime-v1/report.json)
- [final 真实导出](../audits/elementx_modern_20261216/final-conversation-real-sdk-exports-v1/report.json)
- [base 真实导出](../audits/elementx_modern_20261216/base-conversation-real-sdk-exports-v1/report.json)
- [final 首轮锁权限失败](../audits/elementx_modern_20261216/final-product-conversation-arkts-v1/report.json)
