# 38 个已接纳任务：全量迁移进度交接

> 2026-12-16 最新进度以[状态页](full-migration-status-20261214.md)与[执行计划](full-client-migration-plan.md)为准。下方保留历史快照。当前迁移暂停，首版计划余 901 项，其中 P0 余 326 项。仅省略 8 个独立样例。


首次撰写：2026-12-11。**进度与范围口径以 [full-migration-status-20261214.md](full-migration-status-20261214.md) 及 [full-client-migration-plan.md](full-client-migration-plan.md) 为准（2026-12-16 更新）。** 本文件保留目标边界与接手纪律。

## 目标与不可变边界

目标是按 [共享完整客户端计划](full-client-migration-plan.md)，把 38 个已接纳任务关联的 Android 版本尽量完整地迁移到 HarmonyOS，并完成对应 Android/HarmonyOS 的功能回归。Element X 作为普通已接纳项目统一纳入四项目口径，不单独另算一种任务类别。

工作底账为 38 个任务、76 个 base/final 角色、64 个唯一 Android commit、483 个跨版本去重源码域：Element X 17 项/30 版本/112 域，Signal 7 项/11 版本/173 域，WordPress 5 项/8 版本/131 域，Wikipedia 9 项/15 版本/67 域。「有局部证据关联」不表示迁移完整或双端通过。版本分支关系见[全版本清点](../audits/full_client_inventory_20261210/README.md)。

历史任务接纳状态、canonical task、checkpoints、testcases、snapshot 与既有分数均保持原样。**不得启动或生成 `agent_result`，不得为了进度数字重绑任务。** VER-01 / BENCH-01 仅在首版完整基线与快照证据满足退出条件后推进；用户口头「启动」也不能跳过 WIKI-01/WP-01/EX-01/SIG-01 前置。

## 当前进度摘要（2026-12-16）

| 标志 | 值 |
|---|---|
| `fullClientParity` | **false**（仅原生 dual；**不含** `mock_pass`） |
| 验收 `mock_pass` | **已启用** — 与 `dual_pass` 同等计入 P0 发布门；见 [evidence-status-mock-pass.md](evidence-status-mock-pass.md) |
| 范围分层（2026-12-16） | **P0-核心 199 域（340 待办，严格 E2E）/ P1-全量对等 192 域（387 待办，构建+冒烟）/ 重型延后 22 域（47 待办）/ 零失真省略 70 域（141 待办）**；详见 [分域执行清单](full-migration-scope-reviewed-20261216.csv) |
| 加速 | 设备 UI 串行；SPEC/mock 并行；多域打包；跑完清 HAP/卸包；P1 非任务域免逐条双端 E2E |
| `taskBindingsChanged` | **false** |
| `agentResultStarted` | **false** |
| 计划快照 `harmonySnapshotCommit` | **0/64**（全 null，`design_only`） |
| 首版发布检查总进度 | **1,111** 项行为中 **127** `dual_pass` + **45** `mock_pass` = **172** 通过（待补 **939**；其中 P0 严格 E2E 待办 **340** 项） |
| Wikipedia 首版 | **79** dual + **17** mock = **96 / 258**（核心 149/149；spread Round-17 TERMINAL） |
| WordPress 首版 | **26** dual + **7** mock = **33 / 274**（自托管、页面、评论、媒体、后台上传及 23.7 受控结账有证据） |
| Element X 首版 | **22** dual + **1** mock = **23 / 198**（Matrix SDK、加密/恢复/SAS 成功、已读未读、Share presence、资料屏蔽过滤、v0.6.1→v0.6.3 停用有证据） |
| Signal 首版 | **0** dual + **20** mock = **20 / 381**（双架构 libsignal、受控注册、加密收发与附件预览冷恢复通过；RingRTC 独立验证未入产品） |

完整「已做到 / 还差什么 / 距全量距离」见 **[full-migration-status-20261214.md](full-migration-status-20261214.md)**。

## 四项目进度与主要剩余工作（摘要）

| 项目 | 已接纳任务 / 版本 / 源码域 | 已有实质进展（≠全量） | 主要未完成项 |
|---|---|---|---|
| Element X | 17 / 30 / 112 | v0.5.0 SDK；真实 Matrix 账户/时间线；加密媒体四类 + recovery Android dual；HTTP pusher 注册；call notify stub | SAS（FFI 阻断）、真实 VoIP、OS 推送/后台、完整设置、OIDC 注销、其余 29 版 |
| Signal | 7 / 11 / 173 | libsignal / RingRTC / OHAudio 等依赖探针 | 产品客户端、端到端消息与通话、11 版快照 |
| WordPress | 5 / 8 / 131 | 23.6 自托管 XML-RPC/Gutenberg/媒体/后台上传；Android 私有发现回退 | Jetpack/WP.com、完整站点产品域、7 版增量 |
| Wikipedia | 9 / 15 / 67 | 首版高流量阅读器/离线/PCS；spread 至协议 127/127 HAP `6cb6d2be…`；R17 terminal | 0 域 full；29 not_started；14 后续版本；VER-01 未开 |

详细域清单、blocker 与证据路径以状态快照为准（覆盖账本以 `coverage.json` 现场计数为准，勿沿用 12-11 的 36/30 旧数字）。

## 距全量迁移的退出链

```text
INV-01 ✓
  → SPEC-01 / SRC-01（未完成）
  → WIKI-01 / WP-01 / EX-01 / SIG-01（均未退出）
  → VER-01（0/64 鸿蒙快照）
  → BENCH-01（0/38 任务重绑）
  → AGENT-01（不启动）
```

## 建议继续执行顺序（2026-12-16 分层推进）

1. **优先打通 P0-核心闭环（199 域 / 340 待办）**：完成 MOCK-01/02/03 边界锁定与共享有状态服务，优先清空 Wikipedia（77 待办）→ WordPress（74 待办）→ Element X（83 待办）→ Signal（106 待办）的 P0 行为，并确保 **70 个零失真省略域** 在构建闭包中干净剥离、不阻塞发布门。
2. **首批正式快照与任务接回（`VER-01` → `BENCH-01`）**：任一项目首版及对应版本链 P0 闭环后，按 [shared-baseline-lock](../audits/full_client_inventory_20261210/shared-baseline-lock.plan.json) 写入首批非 null `harmonySnapshotCommit`，推进 38 题重绑与四向校准复核（保持既有 score）。
3. **补齐 P1-全量对等域（192 域 / 387 待办）**：保留完整 ArkTS 业务代码、页面入口与跨模块耦合，维持与 Android 端的代码规模及产品面对等；验收以 **编译通过 + 核心单测/页面冒烟可达** 为准。
4. **重型子系统尾期按需收口（22 域 / 47 待办）**：先保留入口与轻量等价（如 Element X `call`/`roomcall` 仅保 EX01/EX03 状态卡片与路由），Signal RingRTC 通话、WordPress 完整区块编辑器等排至 P2 尾期。
5. **`agent_result`**：继续冻结，另候用户明确授权。

## 接手环境和执行纪律

- 仓库：`D:/longterm_benchmark/Long-Term-Benchmark`。
- Wikipedia 首版 Android commit：`6a085362ecf74ff69a3abf689038ba2882976c07`；当前共享 HAP 以客户端 README / spread 收口记录为准。
- 本地 MediaWiki / WordPress / Dendrite 仅限回环私有集成；不向公网发布编辑。
- 共享设备与 build 使用既有锁；不并行抢设备；不覆盖失败证据；不伪造云端/DNS/SAS。
- 报告分层：`production source` / `protocol` / `build` / `native Harmony` / `native Android`；编译通过 ≠ 全量回归。

## 主要入口文档

- **[当前进度与距全量差距](full-migration-status-20261214.md)**（优先阅读）
- [总迁移计划](full-client-migration-plan.md)
- [全版本清点和 task 矩阵](../audits/full_client_inventory_20261210/README.md)
- [Wikipedia 持续实施审计](../audits/wikipedia_full_migration_20261210/README.md)
- [Version-spread Round-17 terminal](../audits/wikipedia_full_migration_20261210/version-spread-round17-terminal-inventory.md)
- [原生依赖迁移审计](../audits/native_dependency_migration_20261210/README.md)
- [Element](../clients/element-x-android/README.md) · [WordPress](../clients/wordpress-android/README.md) · [Wikipedia](../clients/wikipedia-android/README.md)
