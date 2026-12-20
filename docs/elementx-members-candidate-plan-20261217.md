# 两版共享成员与权限候选

状态：两版新原生构建和 HAP 已通过并独立冻结；final 完整轮通过，见[final实际记录](elementx-members-final-20261217.md)；base成员与前段均实际成立，但最后SDK注销失败，见[base失败记录](elementx-members-base-20261217.md)，不能标整轮通过。v6通知完整PASS与其冻结包保持独立。

## 版本和构建输入

| 角色 | base | final |
|---|---|---|
| Android | 26.05.0 / `cc65a0f114fbfc5ef706527eeeceb6b105e5274d` | 26.08.2 / `3ea75416287ed2ba9ef741f86cbd470943014a4e` |
| SDK | 26.05.6 / `d0cb6648ecd92023afdc10f6213e2bbc8077a169` | 26.08.19 / `136d7cd7df1b08e9cf0dd1047a7ee6ec673b21f6` |
| 原生构建报告 | `matrix-sdk-26056-x86-20261216-v6` | `matrix-sdk-260819-x86-20261216-v3` |
| 复制来源 | `work/elementx-modern-product-base-timeline-20261217-v2` | `work/elementx-modern-product-final-profile-20261217-v6` |
| 冻结候选 | `work/elementx-modern-product-base-members-20261217-v1` | `work/elementx-modern-product-final-members-20261217-v1` |
| 记录布局 | base reader `3b00c71f…` | final reader `6070339b…`，额外 status/call |
| Profiles 扩展 | 按原版 factory 不请求 | 保留原版 `.withProfilesExtension` |

两个新候选统一从 canonical 刷新 `.ets/.ts`、默认 QR off、实际 Developer 开关、真实账户 capability、同实例通知生命周期和严格 `0/1` 参数契约。v1 在新订阅代码纳入前均不存在，没有沿用或修改旧冻结 workspace。

| 实物 | final | base |
|---|---|---|
| HAP SHA-256 | `90004f8774ff7c64288673da85ddd296ccd100d721bc27c22d35f3525736c051` | `22c5b05deb1a95c193005acb2479d9647515b347dc4e4614c62cb762be6284b5` |
| 实际 HAP 桥 SHA-256 | `ef7f32a707377822e80d1c3088dfb0796d163cc2c0b287f1b659fd68a806340b` | `eed8f4fdc6d21027ad5697538d8fee7dc2aaa245248e02ef0a23e7fa75cf506b` |
| 实际 HAP SDK SHA-256 | `310660f12bba7e0ebdb86413f077de3361c5d1d37a835d92a9aa1cb8b14e1df6` | `a4066e7b5012359e32e776a567902abf7862bb38bae275e454c691ae0771eeae` |
| HAP 构建证据 | `final-product-members-arkts-v1` | `base-product-members-arkts-v1` |
| 构建前可用 MiB / 源文件数 | 5770 / 60 | 5737 / 59 |

两版成员模块源均为 `112a26536c1f22ae0bd62b08ebf090f1f51525fe8befa239fcf432dabb05670e`。它复用原版房间订阅语义，成员重复读取只在同一 SyncService 生命周期内登记一次，停止服务时清登记；原有 Timeline 入口自己的订阅保持不变。构建没有借用较早 `fb741f84…` 的源证明。

`final/base-members-candidate-native-runtime-v1` 分别证明实际 HAP SDK/桥与自身输入 ALLOC、程序头和 dynsym/dynstr 相同；`final/base-members-real-sdk-exports-v1` 确认新 12 项成员/权限函数在真实 SDK 动态符号表中定义，并绑定这些实际 HAP 证明。仅静态检查，不冒称已调用这些 SDK 方法。

`members-two-version-build-release-v1` 独立确认两候选冻结、无匹配的 Node/JVM/clang/g++ 残留进程，且无无法检查的相关进程；当时可用 5863 MiB。SDK 已明确交还 WP，未安装任何包。

已采用 `prepare_product_link_candidate.py` 各自指向本版 SDK 报告，逐份经共享 SDK 锁完成上述构建。原生门槛 2048 MiB；HAP 门槛 2816 MiB、Node 配置 768 MiB、Java 配置 512 MiB、CPU 2、单任务。设备轮另等明确窗口，只保留一个 runner。

## 已完成的共享源码

- 真实 `room.members` 异步 u64、`RoomMembersIterator` 分块，使用各版本完整生成 reader，不跳过 final 新字段。
- 真实 `RoomPowerLevels` 对象查询当前用户 kick/ban 权限；严格 SDK boolean；真实 kick/ban/unban 异步调用和可选原因。
- 四角色 Creator/Administrator/Moderator/Member；Infinite power 显式为 `null + powerInfinite`，没有有限大数替代；成员 UI 比较和显示同步适配。
- 源清单/签名检查包含新模块；构建前 peopleRead/peopleModeration 路径检查；旧 SDK 桥不改。

宿主证据：`modern-member-signature-preflight-v3`（base 113/54、final 115/55）；`modern-member-projection-host-v1`（14 有效、5 拒绝）；`modern-member-iterator-host-base-v2` 和 `…final-v2`（各 7 项，合成 u64 > 2^53、完整记录、精确 clone/free、异常清理、三类 moderation/可选原因）。以上均 `sdkPass/devicePass=false`。首个旧 Room 权限 API 不存在的失败仍保存在 `modern-member-signature-preflight-v1`。

补充源码纠正：两版 `RoomMembersIterator.next_chunk` 都在推进底层 iterator 后执行 `filter_map`，因此 `Some(empty)` 合法。早期 v1/v2 宿主把它当成异常的假设已撤回，原报告保留且不赋予 SDK 通过。新模块继续取下一块，只有实际 `None` 才结束；新增“空块后有真实成员再结束”用例。修正版已独立运行 `modern-member-iterator-host-base-v3`、`…final-v3`，各 8 项通过，source `fb741f84…`，分别以 5978/5962 MiB、单次 g++/CPU2 运行；没有转移旧 7 项 PASS。测试还直接提取生产 optional marshaller，按独立字节常量核验空/ASCII/中文 emoji 原因。仍是合成 SDK 句柄，SDK/device 均为 false。

新增房间订阅后又单独执行 `modern-member-iterator-host-base-v4`、`…final-v4` 各 8 项，5916/5934 MiB、source `112a2653…`，同一服务下两次成员读取只触发一次成员订阅且精确释放 18 次对象引用。实际 driver 观察生产既有的 5 秒自动刷新，没有反复点击 Refresh；当时尚未设备执行，后续 final 的独立实际证明见上述回归记录。

## 设备回归范围（两版均已执行，base整轮仍失败）

1. 各候选独立冻结 HAP 和原输入，并校验实际 HAP SDK/桥的 ALLOC、程序头、dynsym/dynstr；不可共用另一版桥的证明。
2. 沿用已通过的真实 OAuth、恢复、默认 QR 门控、配对及双向加密 Timeline；独立正常权限 peer 仍使用其自身固定版本和证明。
3. 保留真实 Profile/通知检查。base 不冒充 Profiles ACK：只检查绑定 base owner token/连接的已 ACK 同步未启用该扩展，不能接受同用户 final peer 的不同 token。final 仍必须 ACK 真实增量。`product-profile-base-final-owner-binding-host-v1` 已覆盖此区分，尚非 base 设备证明。
4. 用产品真实 People/邀请/权限界面观察本地 owned 房间；独立后端读取 membership、power levels 与 room version 作为对照。另一个 participant 必须是新建本地 owned 测试账户，不涉及真实用户或联邦。
5. moderator 操作必须实际点击原生确认弹窗，再观察真实 SDK 结果、独立后端状态及真实成员刷新。不可直接调用 native 方法替代用户操作，不可把权限缺口填成默认 false。
6. 分开记录数据读取、权限呈现、邀请、kick/ban/unban、失败与取消、冷恢复。Creator/Infinite 的预期以真实 room version/状态为准，不因合成宿主样本为 Creator 就要求真实 v10 房间显示 Creator。
7. 整轮后（成功/失败/中断均同）卸载安装前不存在的本轮包，分别枚举 absence；停用所有新增 owned 账户，清本轮映射和私有临时运输。保留预存包、预存数据及其他项目活动轮。

真实设备驱动源已准备：`product_members_round.py`，主 runner 通过 `--verify-product-members` 选择，安装前拒绝缺少新成员模块/角色呈现的旧候选。它计划执行本地 owned participant、真实 UI 邀请/People/原生确认与取消、SDK kick/ban/unban、独立后端和冷恢复；原生弹窗选择只有在标题与按钮唯一且与背景 People 页隔离时才允许输入，`native-member-dialog-selector-host-v2` 的 10 项合成输入检查已通过，包含缺省、null、空与非空显示名。新建 owned participant 有独立 finally 停用，不新增服务端口。

final-product-members-device-v2 已实际通过以上驱动和原生确认框，90次真实输入、316布局摘要。base-product-members-device-v1也完成成员/通知/资料/配对与冷恢复，但SDK注销报授权服务错误，整体FAIL；双方包独立缺席和新增账户停用均成立。双端原版成员角色仍待验证。本计划和宿主证据本身不计作成员整域、完整客户端、任务或ARM真机通过；final实际证明只绑定自身90004f，base阳性与最后失败都只绑定自身22c5。
