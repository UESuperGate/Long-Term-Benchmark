# WordPress 共享客户端迁移

起点为 Android `23.6`，commit `08547658c58afeb4f0db8da183c8ef9928ed6b41`，变体 `wordpressVanillaDebug`。此目录是持续实施中的共享客户端，尚未满足完整客户端及 8 个版本的验收条件，未接回 5 个已接纳任务的快照引用。未启动 agent_result。

协议行为对照 FluxC `2.53.0` 的 `XMLRPCSerializer`、`SiteXMLRPCClient`、`PostXMLRPCClient` 及评论、媒体客户端。新鸿蒙实现提供 XML-RPC 编解码、真实自托管登录、站点选择、文章/页面列表、HTML 编辑和草稿/发布、评论审核、媒体列表及上传协议；没有默认空后端。HTML 编辑之外已集成锁定源版本的 Gutenberg 核心编辑器；原生 Web 装配仍在回归，不能视为 Gutenberg/Aztec 全部能力已迁移。

原生网络使用 `@ohos.net.http`；凭据由 Asset 保存独立 32 字节密钥，以 AES-GCM 存于应用私有文件，未写入明文偏好。安全存储适配自本仓库 Wikipedia 已验证实现，使用独立 WordPress 密钥别名和关联数据。GPLv2 许可保存在 `harmony/COPYING`。

Android 23.6 与鸿蒙已在同一私有站点验证页面回收和删除、设置和清除父页面、取消和提交计划发布、切换为立即发布、复制已发布页和草稿页，以及复制链接后的界面确认。Android 测试包使用私有站点发现补丁。自动定时发布、WordPress.com 作者过滤和主页设置仍待覆盖。[双端行为账本](../../capabilities/wordpress-android/08547658c58afeb4f0db8da183c8ef9928ed6b41/WordPress/ui/pages/verdict.json) · [验收结果](../../audits/native_dependency_migration_20261210/wordpress-android-release-gate-20261215-pages.json)

2026-12-10 验证：

- 完整 Android 23.6 APK 构建通过，证据 `audits/native_dependency_migration_20261210/wordpress-236-android-build-v3`。
- XML-RPC 4 项单元测试通过；真实 WordPress 7.2 / MariaDB 11.8.10 的生产协议往返通过，包含拒绝错误凭据、站点/资料/分类、区块标记与 Unicode 草稿、私有站点发布、评论审核、页面、二进制图片上传及清理。证据 `wordpress-production-protocol-v1`。
- 鸿蒙 HAP 构建 v2 通过，SHA-256 `edc43045ca4277fc4f57c73fd95fa9588285a252775c23c8dde9b261298bb829`。`wordpress-native-v1` 验证真实 UI 登录、冷启动凭据恢复、草稿保存、服务端内容核对、重启后草稿列表、退出后的冷启动匿名状态。
- Android 同一私有站点的原生对照正在推进；不得将鸿蒙单端结果报告为双端完成。

剩余范围继续遵循 `docs/full-client-migration-plan.md` 与全版本 inventory：WordPress.com OAuth/2FA/Jetpack，持久仓储与离线冲突恢复，完整 Gutenberg/Aztec、媒体选择/编辑/后台上传、全部发布设置和历史版本，Reader/通知/统计、域名/插件/主题/用户/订阅、客服、全部系统行为，以及 8 个源版本各自增量与双端回归。当前无完整产品验收通过。


新增进度：`wordpress-production-protocol-v3` 通过真实 XML-RPC 方法发现及全部既有业务往返，核心测试 6/6。生产客户端增加 RSD/HTML 站点发现、原生媒体选择入口、账户/站点隔离的原子本地草稿与自动保存。`wordpress-native-v2` 验证未发送草稿的强停/冷启动恢复、原生保存后服务端正文一致、退出持久化；HAP SHA-256 `69d26366046261e25d9e6611ae210bbef84a6877f71e042bc38ef39d5c23775b`。

继续加入服务器版本冲突比较与显式采用站点/本地版本，以及评论过滤、分页、编辑、回复、审核和 Trash。v3 原生冲突检测与显式本地覆盖已通过，但采用站点版本的测试命中了两个同文按钮而中止，完整 v3 不记 PASS；已限定对话框控件并继续回归。XML-RPC 保存前检查不具备原子 compare-and-swap 保证，极小并发竞态仍待补齐。完整 Gutenberg/Aztec、媒体后台管线和 WordPress.com 产品域仍未迁移完成。

Android 私有站点原生对照：真实 WP.com `/connect/site-info/` 对回环仍 400；`wordpress-android-private-discovery-build-v5` + `wordpress-android-selfhosted-discovery-v3` 经 login `isError`→`handleSiteAddressError` 回退完成本地 XML-RPC 登录（未伪造 WP.com）。工作令 ⑤ Android deepen：`wordpress-wp01-first-flow-android-v2/` **PASS**（编辑/草稿/发布/评论/注销 + XML-RPC）。Jetpack/WP.com 产品域仍阻断；鸿蒙通过项不能外推为云端产品通过。


`wordpress-native-v6` 现已通过全部本地草稿、冲突与评论扩展：真实 UI 自动保存/强停恢复、服务端并发更新后阻止覆盖、显式保留本地版本、采用站点版本、原生评论审核/编辑/带 parent 的回复/Trash、独立服务端正文和状态确认、退出后冷启动匿名。HAP SHA-256 `7c67028b3b8a8c2b33f9587723aad4616f79df0002ebbb9432d3c18c166d7d8a`。测试私有内容已清理。v4 发现回填表单触发 onChange 误标 dirty，生产端增加实际值变化判定；v5 启动恢复竞态被测试误当匿名表单，已等待真实启动完成。失败证据保留。视觉检查另发现评论过滤器初始文案为空，已补显式 value，后续构建单列。仍不是 Android 私有站点双端验收或完整编辑器迁移。


Gutenberg 核心现已从 Android 23.6 的 Gutenberg Mobile v1.107.0 gitlink `1c3a1ac5b7add6ed335787e9770dc59b0c9d8d6b` 构建，依赖锁未改变，官方 Node 16.20.2 工具链哈希另存证。`wordpress-editor-bundle-v3` 归档本轮源文件、完整产物和哈希；`wordpress-editor-browser-v4` 在实际 Chrome 引擎中验证 89 个区块注册、可编辑输入、Unicode 序列化、未知区块保留、撤销和重做。复现入口为 `scripts/build_wordpress_editor.py`，不是基准评分。

原生 `BlockEditor.ets` 将区块内容接回持久草稿和既有 XML-RPC 保存流程，并限制编辑器导航、脚本来源及桥接请求。原生 v1/v2 登录和冷启动已成功，但编辑器页面空白导致完整回归失败；后续资源响应装配和错误呈现修复构建 v5 已通过，原生 v3 正在等待共享设备。尚未验收原生区块编辑，更未验收媒体插入、完整认证 REST、Jetpack 移动扩展及完整 Android 对照。失败证据保留。


Gutenberg 原生 v1/v2 空白的根因是核心 preferences 依赖 localStorage，而 Web 禁用了 DOM storage；已启用独立编辑器来源的存储并保留脚本/导航/文件权限限制。`wordpress-block-editor-native-v6` 已验证真实区块输入、原版序列化、自动保存与冷恢复、XML-RPC 服务端正文、三种冲突路径、评论审核及编辑；完整回归因回复时键盘遮挡提交按钮而失败，修正测试的键盘检测后 v7 重跑，不能把 v6 记为整轮 PASS。`wordpress-editor-rest-protocol-v1` 另验证无 pretty permalink 站点的真实 REST types/search/media GET 路由；认证 REST 与媒体插入仍未完成。


`wordpress-media-native-v3` 已通过包含原版 Gutenberg 的完整本轮鸿蒙原生链路：实际区块输入与序列化、冷恢复、三条冲突路径、媒体详情/说明修改、图片区块插入及真实 XML-RPC 正文、永久删除确认、评论审核/编辑/回复/Trash、退出冷启动。HAP SHA-256 `cbbd4e0321900d0f06c9b82d6036b45a1a9b688c5fab4caba18134003ce0f279`。v1 按钮在视口外、v2 跨页面继承旧滚动位置造成失败；现生产页面切换复位滚动，测试以真实滑动到达可见按钮。失败证据保留。

`wordpress-editor-browser-v6` 另验证 89 个官方核心区块、实际图片解码、说明按文本转义、重新载入有效 core/image 和未知区块保留。`wordpress-media-protocol-v1` 验证真实媒体详情、类型过滤、元数据及删除。媒体源按当前站点来源加载；后台上传队列见下方 `wordpress-background-upload-native-v1`；完整媒体变体、Jetpack 扩展与 WordPress.com 产品域仍未完成。Android 私有站点云端发现阻断尚未解除，不记作双端全量通过。

### 经典内容编辑与后台草稿

`wordpress-classic-native-v4` 通过：真实私有 WordPress 站点已有经典 HTML 经 TinyMCE 编辑、冷启动草稿恢复、冲突处理、媒体插入、评论及注销链路，由独立服务端查询核实。`wordpress-classic-background-native-v1` 通过：最后一次原生输入后直接切后台，读取持久化草稿确认内容，再冷启动恢复并保存回真实站点。后者 HAP SHA-256 `bc3276d6c2c789da292795d76dc094e39e257835c58d4dca6587cd6169244d70`。后台主动收取编辑器状态，合并同时发生的保存请求，销毁时清理超时及未完成请求。早期输入工具改写 HTML 的失败记录保留；并未视为产品通过。完整 Android 自托管回归仍受其真实云端站点发现接口拒绝私有回环地址影响，未伪造云端发现响应，未声明双端完整等价，未启动 agent_result。

### 认证 REST（cookie + nonce）

`wordpress-auth-rest-protocol-v1` 通过：对照 FluxC `NonceRestClient`，对真实私有站点执行 `wp-login.php` → `admin-ajax.php?action=rest-nonce`，拒绝匿名 `/wp/v2/users/me` 与错误凭据，取得 cookie/nonce 后完成认证资料读取、草稿创建、multipart 媒体上传与强制删除清理。生产端 `SiteRest.ts` / `Runtime.siteRest` / 区块编辑器桥接现支持经选中站点约束的认证 GET/POST/PUT/PATCH/DELETE；本地 CGI 宿主补齐 PUT/PATCH/DELETE 以承载真实 REST 变更。单元测试 10/10。

`wordpress-auth-rest-native-v5` 通过：编辑器内 Verify REST 原生 UI 在真实私有站点上完成登录拒绝/成功、桥接 `apiFetch`→`Runtime.siteRest` 资料读取（`migrationadmin`）与草稿创建（draft id>0）、保存回站点；证据目录 `audits/native_dependency_migration_20261210/wordpress-auth-rest-native-v5`，HAP SHA-256 `d063a7c265e531c5d1dde9df707adc9ce340bb9172df154975b409917180f311`。Ohos `@ohos.net.http` 对 wp-login POST 302（BusinessError 2300047）不可靠时，运行时优先使用 FluxC Application Passwords Basic auth（`filesDir` / tmp / 主机 `wp-content/uploads/ltb-application-password.txt`）。v1–v3 失败证据保留。

`wordpress-background-upload-native-v1` 通过：媒体页 Queue background upload 将 1×1 PNG 写入持久 `upload-queue.json`，HOME 触发 `EntryAbility.onBackground`→`Runtime.processUploadQueue`→真实 `wp.uploadFile`，冷启动后 UI 显示 `Background upload complete` 与 media id，并由 XML-RPC `getMediaItem` 核实后删除；证据目录 `audits/native_dependency_migration_20261210/wordpress-background-upload-native-v1`，HAP SHA-256 `89e811be23386e344431037aeaf9935926ee445d4f875cbb3139f6fb45a7128f`。单元测试 11/11。相册多选/断点续传、Jetpack 或 WordPress.com 产品域仍未迁移；cookie+nonce 设备侧仍脆弱；Android 私有回环云端发现阻断仍在；`agentResult=false`。

当前后台上传使用系统选择器。设备回归分别选取 PNG 和文本，后台上传后从真实自托管站点独立读回，均保留原件字节。持久队列为每份文件分配独立 ID，并保持账户和站点归属。Android 原版对照、系统内一次多选及传输中断恢复仍待验证。[设备回归](../../audits/native_dependency_migration_20261210/wordpress-picked-background-upload-native-20261215-v2/report.json) · [构建输入对照](../../audits/native_dependency_migration_20261210/wordpress-picked-background-upload-source-binding-20261215-v1.json)

### Jetpack / WordPress.com 阻断（文档）

Jetpack 与 WordPress.com 产品域当前无法在本机私有站点上做等价原生验收：上游 Android 登录前依赖 WordPress.com `/connect/site-info/`（私有回环返回 400，见 `wordpress-android-probe-v6`），FluxC Jetpack 扩展、Reader/通知/统计、OAuth/2FA 均绑定远程 WP.com 账户与站点连接，而非自托管 XML-RPC/Application Password。未伪造云端发现或 Jetpack 远程响应；该项记为明确阻断，不记作双端通过。

`wordpress-android-private-discovery-build-v5` 通过：本地 login 1.6.0 补丁 APK（sha256 `a7f5db326492606afa09ce33a49eb72b3da68d9467b06681f34d5fae07048397`）— site-info HTTP 400/`isError` 对私有主机改为调用 `handleSiteAddressError`→`ShowPrivateSelfHostedLogin`（捕获地址后再 `endProgress`，不伪造 WP.com 成功载荷）。`wordpress-android-selfhosted-discovery-v3` 设备 UI 通过至站点选择；`wordpress-wp01-first-flow-android-v2` 再 deepen：**PASS** — Continue without Jetpack→Posts/编辑器→Draft saved online→toast PUBLISH（XML-RPC publish）→评论→Remove site 注销。Jetpack `/jetpack/v4/connection` 仍 404；`agentResult=false`。

`wordpress-media-variants-protocol-v1` 通过：真实 `wp.uploadFile` 640×480 PNG 后 `wp.getMediaItem` 解析出 `thumbnail`/`medium` 变体，HTTP 拉取变体 URL 成功后清理；`Content.mediaSizes` 已接入媒体详情 UI（`media-variants-count` / `media-size-*`）。`agentResult=false`。

`wordpress-media-variants-native-v2` 通过：原生媒体详情 UI 展示真实站点 seeded 变体（media id 96：`medium`/`thumbnail`，`uiVerified`）；冷启动会话、Application Password 主机供给、私有夹具清理与注销持久化均核实。HAP SHA-256 `8f99cdeb177239ad55b7946dfc3129ae2f7357c1afee39ed2d927a376cc002ea`。`wordpress-media-variants-native-v1` 失败保留（共享 hdc 上 Wikipedia 抢前台导致用户名超时）。

`wordpress-editor-rest-auth-protocol-v1` 通过：cookie+nonce 认证下真实 REST 创建分类/标签/页面草稿、带 terms 的文章、草稿搜索与 `/wp/v2/search`，并清理夹具；同跑核实 `/jetpack/v4/connection` → 404（私有站点无 Jetpack 子集可验）。证据 `audits/native_dependency_migration_20261210/wordpress-editor-rest-auth-protocol-v1`。Android 私有主机 XML-RPC 回退 APK 构建曾卡在 dex、已中止，未记 PASS（见 `wordpress-android-discovery-blocker-v1`）；相册多选/断点续传、Jetpack/WP.com 产品域仍阻断；`agentResult=false`。

### 页面计划发布（23.6）

Android 与鸿蒙在同一私有 WordPress 站点验证了取消计划、按选定时间入列，以及从计划状态切换为立即发布。WordPress XML-RPC 会把未来发布的页面返回为 `publish`，客户端用计划 UTC 时间恢复展示状态，设备回归另外通过服务端的 `future` 过滤独立校验。Android 沿用仅用于私有站点发现的补丁。自然发布、计划提醒以及文章场景仍待补。[鸿蒙设备回归](../../audits/native_dependency_migration_20261210/wordpress-page-scheduling-harmony-20261215-v5/report.json) · [Android 设备回归](../../audits/native_dependency_migration_20261210/wordpress-page-scheduling-android-20261215-v7/report.json) · [真实站点协议回归](../../audits/native_dependency_migration_20261210/wordpress-scheduling-real-protocol-20261215-v1/report.json)


### 2026-12-16 cloud account/statistics product UI

The account and Stats entries use real password/OTP/SMS authentication, account/sites and remote statistics through the production repositories. Narrow Cloud/Days rounds pass on original Android and Harmony for both23.6 and23.7, including real failure/retry, account selection and cleanup. Harmony additionally verifies native chart geometry, metric changes, site isolation, cold token restore, independent revocation and logout. Its earlier week/year fixtures established raw counts only; they used incorrect calendar wire strings and do not establish calendar semantics. [Role ledger](../../audits/wordpress_parallel_20261216/cloud-native-role-ledger-v15.json).

Final23.7 Insights has separate completed original Android and Harmony evidence for All-time, Today and engagement data; Harmony also verifies partial summary failure/retry, historical-day isolation and cold block cache. Original managed cards are enabled through actual product UI; its Jetpack variant has different defaults. The original failed week-parse round is retained. Corrected external periods reuse the immutable APK and pass. Popular times, calendar labels, remaining cards and full-client parity are not inferred from these results. [Original Insights](../../audits/wordpress_parallel_20261216/cloud-insights-android-ui-v2/report.json) · [Harmony Insights](../../audits/wordpress_parallel_20261216/cloud-insights-harmony-ui-v1/report.json).

The default Runtime refuses global temporary application-password inputs; private controlled profiles opt in explicitly. Cloud tokens use an independent Asset/AES-GCM purpose. Ended rounds uninstall their newly installed packages and independently verify absence, processes, owned ANR, temporary inputs and service-token cleanup. Existing frozen packages, task contracts and agent_result remain unchanged. [Project notes](../../docs/parallel-wordpress-20261216.md) retain version boundaries, failures and ongoing work.

The ordinary WordPress latest-post chart now has a real Harmony UI round covering
its final30 source points, proportional heights, selected point and cold cache.
The real system share sheet displays the raw API title and returns on cancellation;
its raw URL payload is not independently observed. All round-owned packages,
processes, mappings and temporary UI dumps are verified absent after completion.

Actual SDK observations retain the old redirect defect and failed attempts. The
production first dispatch now uses RCP autoRedirect=false; its29-case native round
verifies raw statuses, source method/body transitions, cookies, streaming and size
cancellation, with each original POST sent once. Full CookieJar parity stays open.
Reader retains complete original Android17 TagSoup/CommonsText title conversion,
Utils excerpts, Jsoup body preparation and the original HTML shell. Production
navigation, worker/Web media and relational post/comment caches are connected;
the controlled23.7 public-post workflow now passes native Harmony Web media,
comment writes/retries, cold relational-cache recovery under simultaneous503,
Stats refresh and logout. The private bearer-TLS round also verifies real
RCP-to-ArrayBuffer PNG decoding, freshly produced cold Web DOM and Back closing
an in-flight TLS image without retry. All owned app/key/mapping/listener cleanup
is independently verified. Cookie-authenticated private Web fallback, full feeds,
media transforms/rich comment-span parity and original Vanilla first/final
comparisons remain pending.
[Current bounded ledger](../../audits/wordpress_parallel_20261216/cloud-native-role-ledger-v15.json).
