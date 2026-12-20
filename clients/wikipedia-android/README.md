# Wikipedia 共享客户端

本目录是从完整 Android 上游版本出发建设的共享鸿蒙客户端工作区，当前为**实施中基线**，不是已完成的全量迁移，也尚未替换已接纳任务的 base/final。`agent_result` 未启动。

**全量进度口径（2026-12-14）：** 见 [docs/full-migration-status-20261214.md](../../docs/full-migration-status-20261214.md)。覆盖账本（可再生）：`provenance/unit-progress.json` + `python clients/wikipedia-android/update_coverage.py` → `provenance/coverage.json`（schemaVersion 2）。当前计数：**0** full / **38** partial / **28** not_started / **1** later-only；`app/descriptions` 已据双端证据升为 partial。version-spread Round-17 TERMINAL ≠ 全量验收。

首个 Android 参照锁定 `r/50566-r-2026-02-04` / `6a085362ecf74ff69a3abf689038ba2882976c07`。完整源码位于忽略目录 `_sources/wikipedia-baseline-50566`；鸿蒙产品位于 `harmony`，正常启动不需要 evaluator、测试服务或 fixture。真实服务为对应语言的 Wikipedia HTTPS API，用户数据写入应用私有目录，会话 cookie 使用系统加密凭据存储。

## 当前实现与边界

共享基础层已接入真实 HTTP、原生页面、文章 Web 视图、原子持久化、阅读列表、历史、搜索、设置、草稿、标签页，以及初步账户和编辑协议。逐项 Android 来源、已实现行为、差异和剩余工作记录在 [source-map.json](provenance/source-map.json)。

阅读器现已切换到上游 `mobile-html`/PCS，接入原生页内查找、目录与链接桥接；离线层已实现持久下载队列、图片/样式/脚本资源图、SHA-256 完整性校验、取消重试和共享资源回收。后续已接入 summary/media-list、头图、**原生引用 sheet**（PCS `reference` + TOC References；live PCS 已无 `MenuItemType.referenceList`）、图库作者/许可/缩放、视频协议、阅读位置、编辑预览和修订差异；页脚 history/talk/license/browser/readMore/**coordinate（地图）/pageIssues** 已有设备证据。首版 PCS 高流量桥接矩阵残留见持续审计 `pcs-bridge-residual-inventory.md`。离线层补上事务式更新、按列表下载、配额、Wi-Fi 条件、持久退避及系统后台工作器。网络优先阅读下，REST `mobile-html`/`rest` 的 408/429/5xx 与 `api()` 一样归为 `WikiNetworkError` 以回落 committed 离线副本（404 仍不静默换旧文）；受控 mid-upgrade + OS INTERNET 拒绝证据见持续审计 `harmony-savedpages-two-version-v5`。讨论页也在按原版线程协议迁移。仍不能宣布完整阅读器或离线功能域已全量迁移：动态资源、全部媒体与语言、自动更新策略和故障矩阵仍需闭环。具体边界和实施顺序见 [阅读器与离线清单](../../docs/wikipedia-reader-offline-plan.md)。账户高级验证及编辑的真实身份流程也未通过双端集成验收。

所有 67 个跨版本源码域，以及首版适用的 66 个域，都继续列入 [覆盖底账](provenance/coverage.json)。未实现域不会因为首页或编译通过而被移除。后续 14 个版本仍沿用 [原快照计划](../../audits/full_client_inventory_20261210/shared-baseline-lock.plan.json)，不能把较新版本功能倒灌进旧 base。**Version spread（末段）** 指在首版高流量闭环之后，按提交图把后续 ref 的增量适配进共享客户端并留下证据，而不宣布 VER-01 完成、也不重绑 38 项任务；计划见 [version-spread-plan](../../audits/wikipedia_full_migration_20261210/version-spread-plan.md)。Rounds 1–16 已交付；**Round-17 TERMINAL**。**ProductProfile 门控**（2026-12-14）：默认 `first_version`（r/50566）阻断 later-ref 入口；`later_ref` 保留 spread 开发。门控 HAP sha256 `12539970ba47ac1935df800c1a42919b2fb0d376d83ca1296e03dd3e17fda988`（证据 `harmony-version-gate-r50566-v1/`，core 128/128）。选择配置见 `select_product_profile.py` / `ProductProfile.ts`。全量进度见 [full-migration-status-20261214](../../docs/full-migration-status-20261214.md)。

## 产品配置（首版 vs 后续开发）

共享客户端用 **product profile** 把 r/50566 首版表面与 version-spread 后续入口分开（工单 ②）。机制在 `harmony/entry/src/main/ets/core/ProductProfile.ts` + `ProductProfileConfig.ts`；Runtime / Index / ReadingChallengeWidget 按能力开关拦截。

| Profile | 选择方式 | 默认可达 |
|---|---|---|
| `first_version`（默认） | `python clients/wikipedia-android/select_product_profile.py first_version` | 首版表面；混合搜索语义路径、Reading Challenge、InterestSelection Compose、`app/topics` 与新版Saved入口 **不可达**；保留冻结首版已有年度回顾和捐赠入口 |
| `later_ref` | `python clients/wikipedia-android/select_product_profile.py later_ref` | 保留当前 spread 功能供继续开发 |
| `task04_base`（候选） | `select_product_profile.py task04_base --project <隔离工程>` | 绑定 r/50600 / `8b7427f`，保留旧 Saved 与保存到列表入口 |
| `task04_final`（候选） | `select_product_profile.py task04_final --project <隔离工程>` | 绑定 r/50603 / `12d1dd2`，启用 All articles / Collections 与统一保存界面 |

任务04配置只标识当前共享产品候选及入口差异；不能单凭配置名或构建通过认定整个版本已经对等、签入正式快照或接回任务。当前候选包含150ms搜索、独立持久排序、去重成员显示、跨集合删除及撤销、真实重定向与离线原题回落；精确原生四向行为证据仍在补齐。最新进展见 [并行迁移记录](../../docs/parallel-wikipedia-20261216.md)。

协议正负断言见 `tests/core.test.cjs`（`product profile first_version gates…`）。证据：`audits/wikipedia_full_migration_20261210/harmony-version-gate-r50566-v1/`。不启动 VER-01 / 不重绑任务；不伪造 Event Platform / semantic DNS。

## 构建和回归

当前主工程使用 HarmonyOS SDK 6.1.1/API 24 编译、最低 API 23，系统分享使用正式 ShareKit。构建器优先读取 `LTB_HARMONY_SDK_HOME`/`DEVECO_SDK_HOME`，否则查找 DevEco 安装内的 SDK；构建回执记录实际 SDK。

在仓库根目录执行。Windows 工具路径由现有 `scripts/ltb_paths.py` 解析；完整 Android 工程需要 JDK 17、API 36 和已接受的 SDK license。当前主机默认使用 `D:\Envs\Android\Sdk`（含 API 34/36/37 与模拟器），可通过 `ANDROID_HOME` 覆盖。

- `python clients/wikipedia-android/sync_upstream_assets.py`：验证上游 commit，再导入原版语言表并记录源文件 SHA-256。
- `python scripts/build_runtime_arkts.py --project clients/wikipedia-android/harmony --record-sources`：完整 HAP 编译及产物回执。
- 设置 `JAVA_HOME`（JDK 17）、`ANDROID_HOME`（含 API 36）、`GRADLE_BIN`（Gradle 8.14.3）和可写的 `GRADLE_USER_HOME` 后，执行 `python clients/wikipedia-android/build_android.py`：在共享构建锁内编译完整上游 `prodDebug`，保留日志和产物哈希。如本机代理不可用，可显式添加 `--direct-network`，只影响该次子进程。
- 使用 DevEco Node 执行 `clients/wikipedia-android/tests/core.test.cjs`：客户端数据层和协议回归。可通过 `LTB_TYPESCRIPT` 指定 TypeScript 包路径。这些测试不是 benchmark testcase 分数。另运行 `clients/wikipedia-android/tests/offline.test.cjs` 验证资源图、恢复、取消、失败、配额及清理。
- `tests/saved_downloads.test.cjs` 验证无正文保存后的持久准备意图、Wi-Fi 条件、移除下载及并发取消；`tests/download_lifecycle.test.cjs` 直接调用产品 Runtime，验证纯退避停止持续服务、持久登记与写锁交接。用户移除下载及关闭自动下载时保存的在线文章都保留原选择，明确下载操作才重新请求。原生证据单独列示。
- `tests/resource_fault_service.py` 与 `prepare_resource_fault_integration.py` 只用于隔离的 HTTP 故障边界：构造文章 envelope、提供已捕获且核对 SHA256 的真实 MathJax 资源，首次指定资源返回 HTTP429/Retry-After90。客户端队列、时钟、生命周期和 WorkScheduler 不作注入；结果只能标记 `networkMockOnly`，不作为自然调度或完整 vendor 文章验收。
- `python clients/wikipedia-android/tests/device_regression.py --evidence <输出目录> --network`：设备锁内安装 HAP，操作真实可见控件，验证列表/设置/搜索/阅读/保存/历史及进程重启；联网部分只读，不向 Wikipedia 发布编辑。
- `python clients/wikipedia-android/tests/android_device_regression.py --evidence <输出目录>`：安装并回归完整上游 Android APK。`--fresh-test-data` 仅用于确认属于本任务的测试安装，清除其测试数据后从空状态运行；不要用于含有用户数据的安装。
- `python clients/wikipedia-android/tests/android_offline_regression.py --evidence <输出目录>`：在原版 UI 已保存 Earth 后，观察原生数据库和缓存文件，再断网重启并验证页内查找；恢复网络。
- `python clients/wikipedia-android/tests/device_regression.py --offline --article "Ada Lovelace" --evidence <输出目录>`：验证鸿蒙目录/查找、下载状态、原生资源哈希、重启读取。取消可能遇到下载已完成的竞态，报告会区分。
- `python clients/wikipedia-android/tests/build_network_denied.py --target <新的_sources子目录> --evidence <输出目录>` 及 `harmony_network_regression.py --permission-denied --denied-project <该目录> --evidence <输出目录>`：独立无网络权限包装的原生离线读取验证，唯一 manifest 差异和产品代码哈希单独记录。
- `python clients/wikipedia-android/verify_baseline.py`：**历史基础层归档脚本，不应在新版本源码上重跑**；其作用是在产物清理前验证当时两端最终报告、构建哈希、22 项测试及完整域底账，输出实施里程碑证据。`milestoneVerified` 不等于 `fullClientParity`。

持续实施证据、源码快照和每次回归边界见 [持续迁移审计](../../audits/wikipedia_full_migration_20261210/README.md)。历史阅读器/资源管线证据见 [本轮审计](../../audits/wikipedia_reader_offline_20261210/README.md)。上一轮构建记录、原生 UI 层级和具体通过范围见 [回归证据](../../audits/wikipedia_shared_baseline_20261210/README.md)。原有 38 个已接纳任务、其既有 real-ui/双端校准口径及跨机器证据约定均不变。只有共享完整快照及其任务接回回归通过，才更新任务绑定。

代码依上游 Apache-2.0 许可迁移；完整许可在 [COPYING](harmony/COPYING)。Wikipedia 文章内容遵循其内容许可，阅读器保留文章历史入口。
