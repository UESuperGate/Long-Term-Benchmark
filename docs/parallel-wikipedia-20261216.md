# Wikipedia 并行迁移记录（2026-12-16）

最新（2026-12-17 08:48）：Agent8正式生产队列3根→43资源、立即HOME、全资源原生SHA与断网真新PID冷Web PNG192/CSS computedStyle/真实MathJax4.1.3分式/Find整轮PASS；同冻v3此前双文章共享引用/取消与在途冷恢复分别PASS。origin4三身份与本地通知负例专项PASS，origin5真实退出Cancel/503 Confirm/4秒无RPC/冷签出Saved/匿名userinfo/重登同步/断网新PID冷Saved整轮PASS，所有已结束own包与临时边界均清理并独立absence。canonical后续legacy显示名与真实网络恢复接线247项host通过，未回写origin5冻HAP；新origin7 HAP已构建/冻结，系统网络Native仍待。origin4独立cold补证据、origin5远端kill、JPEG44资源、受控429真实用户Retry与14例/56正式四向仍待；全量客户端和自然OS投递不提升。

自然WorkScheduler仍是P0未闭环项。[官方当前指南](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/work-scheduler/)（2026-12-16查阅）说明活跃组最小2小时，其他组更长，资源和温度等可继续延迟。登记one-time任务不证明自然投递。旧Harmony只有持续传输，恢复轮公网429跳过，不能当通过；需要在不占住共享设备长队的观察窗口验证自然worker lease。

范围：独占 `clients/wikipedia-android`；保留全量客户端目标。`agent_result` 未启动，原 38 任务历史成绩、正式快照与任务绑定未改。

## 已完成

- ReadingLists 手动 401 恢复已取得两端受控证据：`harmony-readinglists-manual-auth-recovery-20261216-v2/report.json` 与 `android-readinglists-manual-auth-recovery-20261216-v4/report.json`（位于 `audits/wikipedia_full_migration_20261210`）。Android 后者由主代理收尾，退出 0、11 项行为通过；保留 404 待办，手动刷新恢复认证。三个冻结 Android 版本在清除 IN_PROGRESS 之前调用 manualSync，自动重试被抑制。不能改成自动恢复；400/405 确认删除、404/403 保留待办。
- 任务04精确源码与 14 用例角色账本：`task04-source-contract-20261216-v1/report.json`。base `8b7427f178b619aeb585fbcbb8a02e5ea0f0b68c`，final `12d1dd2bffea3db7ead5a69b2025bcbf287fe64d`；冻结 8 个路径两个版本的存在性、源码与 SHA256。14×4=56 次精确原生观察均保留 pending，源码缺失不当作 base 运行失败。
- 修复产品 SaveArticleSheet 使用 IdentityRedirectResolver 绕过真实重定向查询的问题。Runtime 现调用 MediaWiki.pageInfo；传输失败保留原题并允许存入默认列表及后续集合，其他错误继续传播。依据 final SaveArticleSheetViewModel.resolveRedirect 的 IOException 回落。首版入口仍受既有 profile 门控。
- 新增核心回归覆盖离线原题与跨集合传播、联网重定向、协议错误不修改数据。170/170 通过，日志 `work/wikipedia-core-20261216-direct.txt`。首次 Node 子进程模式受环境 EPERM 阻止，失败日志保留 `work/wikipedia-core-20261216.txt`；直接运行相同测试文件通过。

## 尚未完成

Saved双页、独立排序、150ms debounce、批量删除/undo、缺失集合no-op、精确base/final候选及持久下载意图已有实现与阶段证据。尚需14例/56精确四向原生观察，尤其冷/warm订阅时刻、独立排序、真实认证刷新及缺失集合竞态。候选profile不代表完整版本快照，HTTP边界Mock通过不替代真实MediaWiki全流；不能登记task04通过。

阅读器/离线继续依据 `wikipedia-reader-offline-plan.md`。Earth resource-complete 原生报告已通过，但不能代表动态资源、所有媒体语言、自然后台调度或存储故障矩阵全部完成。设备测试必须沿用已有 hash 锁，不得绕锁。

正式客户端构建已在全局构建锁内成功完成，退出 0（BUILD SUCCESSFUL）。归档于 `audits/wikipedia_full_migration_20261210/task04-redirect-core-20261216-v1/build-receipt.json`，同目录保留 170 项 TAP、失败启动记录与修复源码摘要。此包未作新的设备验收。

第二批：修复同步删除集合后排队点击仍尝试写入的问题，按 frozen ViewModel 缺失行返回且不发事件。已验证集合列表、成员、事件保持原值；核心仍 170/170（新增断言在同一场景中）。第二批正式构建退出0；独立回执、源码摘要、完整构建日志与170项TAP归档 task04-missing-collection-core-20261216-v1。尚无新设备证据。

第三批进行中：新增SavedCollectionsController与产品双页UI，150ms非空搜索、清空立即生效、标题去重音匹配、仅按活动页作用域搜索、default-only依据全部成员关系、独立持久排序、可见去重行select-all与响应式数据重读。旧helper错误的描述和集合成员标题匹配已按final源码纠正。新增task04_base/final候选profile绑定精确commit，不代表全产品快照已验收。172项核心通过。主产品/隔离final构建在原全局锁中排队，Android精确final v2与base v1沿Android锁排队；final v1属性适配失败留证。Saved原生烟测runner已写，尚未运行。

需保留时序差异：canonical冷订阅100ms空态与warm149ms不发新结果应分别验证；产品不能为了孤立case在输入时清空既有行。

第三批主产品构建成功，证据 task04-saved-collections-core-20261216-v1，HAP 2a3db1144dd2e80a146f99089c20fd92b8214f4309f27c667d3d83151fc1c576。172核心通过。随后新增去重文章跨所有集合事务删除及幂等撤销恢复成员关系，172核心再通过，产品构建1607排队。隔离final v1不含后续undo，设备报告将严格绑定其回执。
Android精确final v2与base v1确认旧8.14工具链不满足冻结AGP；已保留失败，改使用各自wrapper（final9.7.1、base9.6.1）。final v3已下载9.7.1并进入配置，base v2仍沿Android锁排队。

原生Saved烟测v1已通过5项：空态、UI创建集合、冷启动持久化、集合搜索、跨页作用域。证据 harmony-task04-saved-smoke-20261216-v1/report.json；随后在hash锁中核验bundle不在安装清单，cleanup-verification.json uninstalled=true/absenceVerified=true。不代表14例完整验收。
第五/六批：原生Refresh已接永久账号登录提示与force同步，保留当前tab；集合限额计入默认Saved（DAO SELECT *），173核心通过；全量主产品构建均通过，证据 task04-saved-refresh-build-20261216-v1 与 task04-saved-limit-label-build-20261216-v1。去重文章现显示真实集合成员和离线状态。Harmony精确base/final隔离候选v2均构建通过，尚未新增设备验收。
按用户新要求，新Saved烟测及Android/Harmony ReadingLists runner已改为安装前核验包不存在，保留既有安装；检查安装文本而非只看退出码；finally清理本轮新包并核验absenceVerified，未核验清理不能成功结案。设备空间清理由主代理负责，等待通知后续设备轮次。

正式源/历史adapter审查：task04-contract-source-review-20261216-v1保存冻结Fragment/ViewModel、canonical及历史SavedActionPrefix摘要和两个方法摘录。历史adapter直接写入预设JSON切页及100ms空rows，不作为完整产品源运行证据；历史成绩不改。正常Warm搜索保留之前uiState，刷新保留当前tab；Cold订阅与真实重建另留证。
设备空间主代理已恢复，Saved smoke v2（新清理规则）在hash锁中排队。最新runner支持精确base候选的旧Saved界面烟测，等final v2结束后再单runner运行base。Android精确final v3已进入compileProdDebugKotlin，base v2仍在原构建锁队列；不占设备等构建。

精确Android final完整prodDebug（67任务、24m51s）构建成功，android-task04-final-build-20261216-v3。原生Saved烟测v2通过真实双页、创建集合与强停重开；v1现代Onboarding控件差异失败保留。Harmony final v2烟测5项、base v2烟测4项通过，所有这些新轮均确认preInstallPresent=false、installed=true、uninstalled=true、absenceVerified=true。仍不是14例/56观察验收。
MediaWiki HTTP宿主出现500/超时，SQLite quick_check正常且同PHP直接CGI siteinfo0.68秒200。经主代理协调，核对后仅重启18765宿主（1260→3448），隐藏窗口、日志重定向；数据库/配置不变。恢复后HTTPsiteinfo/login-token均200。证据mediawiki-cgi-recovery-20261216-v1。真实文章fixture v3已通过未登录独立读回；前两次服务错误/尾换行标准化差异失败保留。
搜索结果保存已接统一界面；保存界面新集合改为名称/描述表单与取消，命名unsave支持显式取消。Runtime库变更即时通知UI及打开的保存界面；HTTP临时错误保留状态码，保存界面只在真正IO失败回落原题。新发现集合创建并发时错误取最大ID，已改为确定请求的唯一标题对应集合，174核心通过；该最后修复待下一批构建。完整文章流runner已准备（UI保存、多成员去重、取消、默认筛选、可见选择、删除/undo冷恢复），待final v5构建后运行，严格只读核对私有库实际成员。


后台自然观察v2仍运行，独立包org.wikipedia.harmony.integration.natural20261216v3保留至该长测试结束，等待期间设备锁已释放。Earth实际246资源、233提交，余13真实429带退避，不称全量ready；appGroup查询202，分组未知，真实1041两小时周期登记不证明投递。源码证据offline-backoff-lifecycle-20261216-v1确认冻结SavedPageSyncService暂态失败结束本轮并取消通知；迁移continuous把纯退避当active导致保留lease，现主源区分immediateWork与持久pending，纯退避/全队列cooldown结束持续传输并交回调度。当前冻结自然候选未改，设备lease释放仍待新候选验证。

Android原版Wiki残留ANR清理证据android-wikipedia-anr-cleanup-20261216-v2：系统Window标题精确绑定org.wikipedia.integration后才点击自己的Close app；ownershipVerified/closed/dialogAbsenceVerified/packageAbsent均true，未停止其他应用。Android Saved runner finally已加入同一归属核验清理；后续Android轮暂停给主代理Signal。

主产品与final v7已统一前后台MediaWiki origin，保存界面成员变化对当前已打开文档可排入离线；搜索直接保存且无文档仍缺持久文章准备队列，保留P0缺口。主产品原文章工具栏已统一final Save入口。最新私有MediaWiki搜索预检v3部分30秒500，v4两路200且1.9/1.5秒；服务间歇延迟保留，不修改客户端超时来掩盖。

后台生命周期第二轮：download_lifecycle.test.cjs直接转译并调用产品Runtime（仅替换原生边界），4/4通过：纯退避进入后台停止服务并持久登记/释放锁；真实传输retained后转退避交回锁；前台退避停止服务但保留前台写锁；草稿写失败仍停止并释放。离线43/43通过，证据offline-backoff-lifecycle-20261216-v2。新增被动download-lease-events.jsonl只在真实lock/unlock成功后记录，当前自然v3不改。新的主源增加suspend finally显式transfer.stop，待第二轮构建；已排队文章流23555仍绑定旧v8回执，不冒充包含第二轮。

持久文章准备已接产品与真实Worker：saved-downloads.json把尚无正文的保存成员变为持久意图，逐文章去重；元数据暂态失败保存deadline，Wi-Fi等待不耗尽重试；仅取得真实article后加入资源队列，绝不提前标ready。首版DAO offline=false持久移除、自动读取只选offline=true；新exclude因此跨重启/跨集合保留，只由明确下载request恢复，metadata在途移除/unsave不迟提交。9项意图/网络条件、5项直接Runtime生命周期、1项捕获真实MathJax transport通过，主产品与final v9构建成功，证据saved-download-intent-core-20261216-v1。早一轮download_transport缺MATHJAX_FIXTURE失败保留，设现有真实捕获后通过。原生验证仍pending；文章流23555仍绑定v8，未安装、等设备锁。后续runner已增加可选真实search-save准备/移除冷恢复/手动重下观察。当前主源额外新增准备任务状态/重试/移除界面，待下一构建。

主源与final v10构建通过（saved-download-intent-source-20261216-v2），准备任务界面与关闭自动下载时新成员的online-only持久选择均已包含，10项意图+5项Runtime生命周期+1真实捕获MathJax传输通过。受控独立资源故障服务仅HTTP边界，40个已捕获真实MathJax资源SHA全验证；18768系统拒绝绑定保留，v2使用OS分配1880，graph文章envelope为构造fixture，结果只能network_mock_only。队列/时钟/WorkScheduler不改。23555现已取得设备锁开始v8真实UI；新mock设备轮未启动。

23555已取得设备锁，真实v8文章流已完成初始Saved空态、创建集合及冷重开，继续搜索/多成员/删除undo；最终结果未出，不提前计通过。主代理普通聊天音频49684已完成释放，其他路线暂停新增，当前只保留本轮UI加独立自然仅读。受控资源故障服务v2已健康预检（1880，40资源），v1绑定失败已保留startup-failure；候选v2在构建，尚未新增设备轮。

真实v8文章流23555最终FAIL（harmony-task04-article-flow-20261216-v4），9项行为通过，删除已清空两成员，但Undo未被观察。失败树显示系统com.huawei.hmos.inputmethod占底，app裁到1398；driver旧隐藏只识别KeyHideKbd且缺失目标不滚动，不能直接判产品Undo失败。已修本地driver按真实IME bundle使用Back隐藏并滚动缺失下方控件；finally uninstalled/absenceVerified=true。
后台交接另修登记竞态：全部pause/flush/stop后先release再schedule，避免立即OS回调撞旧锁。5项实际Runtime host、主源与隔离故障v3构建通过，offline-handoff-order-20261216-v1。1660是新唯一UI轮harmony-resource-backoff-saved-flow-20261216-v1（mock_only），同时验证40真实捕获资源/一次429/真实90秒/原生锁释放/冷恢复与Saved/移除意图；退避等待释放设备锁。自然45328仍保持旧包仅读，不改当前候选。

1660阶段已取得原生HTTP429与交接证据：40真实资源先提交1，Home后foreground lease released=1797420311033，scheduler observation=1797420311254，pending=true且1041+1042存在；释放早于登记221ms。真实90秒等待期间释放UI设备锁，随后正常排队冷恢复，已实际ready且40/40资源提交。仍为HTTP外部边界mock_only，不称自然OS投递。完整Saved后段/移除下载仍在继续。
主源另把downloadRequested与offline readiness分离并随SavedPage持久保存，新增集合/批量转移/删除undo/冷重启保留用户移除意图；Undo立即reconcile。175核心+11意图+5Runtime通过，saved-download-desired-ready-20261216-v1已有首批构建；最新增加前台/真实Worker按明确false意图清除资源（修复在exclude之后崩溃的半程），第二批待构建。当前1660冻结候选不改。

1660完整结束exit0/mock_pass，harmony-resource-backoff-saved-flow-20261216-v1/report.json共17行为全true，uninstalled/absenceVerified=true，资源最终40/40。真实延迟357.126秒含释放UI锁后的正常排队，不称自然调度。已停止本轮独立资源服务PID24916（核对脚本+evidence归属后），共享MediaWiki与自然包不动。
Android精确base诊断22927已沿独立Android hash锁启动（android-task04-base-saved-smoke-20261216-v5），新runner在安装前核验自己的旧ANR不存在，遇自己新ANR会立即保存lastanr/owned traces再失败，finally核验包与对话框都消失。不是基于环境失败登记base负例。下一真实MediaWiki final v11已构建，先做匿名精确API健康预检，再补非Mock完整Saved/意图。

MediaWiki可选OPcache共享补丁由主代理审核并应用，revalidate_freq=0、mtime/consistency检查保留。首空目录启动siteinfo30秒500，按约回退22148→无选项15556，失败日志完整。通过单独CGI同目录匿名预热后，经主代理协调再次核对15556实际cwd/root/port，隐藏替换为10152；HTTP四探针全200（siteinfo1.015/prefix1.813/fulltext0.875/login-token0.625秒），mediawiki-opcache-host-recovery-20261216-v2。DB/LocalSettings未手工更改，令牌值不落盘。真实final v11文章流v5恢复执行，沿hash锁，非Mock。
正确自然v4新包natural20261216v4已设置并进入无UI锁等待（53547，harmony-natural-scheduler-fixed-20261216-v2）；Azimuth实际99/93，余6真实429，foreground原生release后48ms pending=true登记1042；早期callback run_failed未获lease，不算自然通过。旧v3（45328）继续原样等待；两个包都属于未结束长测试，不能清理。初次新自然启动因默认HAP错指main被hash护栏在设备前拦截，准备失败留v1，修正默认随project派生后才安装。
Android v7实际通过base旧Saved与创建UI，冷恢复遮挡是源码的Sync onboarding Not now而非数据丢失；修真实可见关闭并等行，v8排队执行。所有已结束轮包/ANR均absence核验。

非Mock final v11文章流v5仍因实际API30秒超时失败，前5行为通过、finally卸载absence=true；首轮HTTP健康不能证明空闲后稳定。并发隔离探针表明首个原生headers请求26.828秒、紧随两并发0.734/0.765秒，不支持简单并发锁假设，继续调查CGI冷启动/文件读取。独立持久PHP FastCGI真vendor原型14452/53561（不动当前10152）首四探针通过，76秒后重试0.094/0.063/0.187/0.078秒；独立HTTP适配原型6148/44839待更长空闲验证。DB/LocalSettings不改，token值不存，两个原型属于未结束服务诊断。
Android v8错误随机进入调试LeakCanary Leaks，未触产品Main，正常卸载/ANR absence；冻结APK AAPT组件摘要已归档android-task04-base-launcher-20261216-v2，DefaultIcon→org.wikipedia.main.MainActivity且exported=true。v9 PackageManager原样字符串验证未通过已清理，修输出strip/唯一DefaultIcon匹配并保留launcherQuery，v10继续；没有把这些setup失败记作合法base负例。


20:28阶段：独立FastCGI持久PHP真vendor原型>395秒闲置后的4HTTP均200，reader双hash与原服务逐字一致，真实POST/cookie鉴权/logout验证通过。主代理只读复核并授权后，严格核验10152的cwd/root/port/PHP/profile。activation-v1全部服务验证通过，但清理原型相对service路径保守护栏触发，按约自动回滚24556并保留失败；修为按实际cwd解析严格绝对路径后activation-v2成功，当前18765 facade15476→backend14452，旧44839原型6148已停止且absence核验。证据mediawiki-persistent-host-activation-20261216-v2；mock=false，数据库/LocalSettings/客户端未因服务问题变更。两个进程是当前服务组成，不属于设备安装包。
源码补充核对冻结ReadingListBehaviorsUtil：bulk Undo实际创建新ReadingListPage(PageTitle)，mtime/atime及下载默认按当前Prefs重建。此前把用户移除下载意图延伸到bulk Undo不符源码，现已纠正：普通跨冷启动/新增成员/转移保留明确false，bulk Undo重建按当前全局偏好。175核心+11队列+5Runtime仍通过，主源构建通过；final v12构建中。自然v3/v4冻结候选不变，仍在未结束无UI锁等待，包继续保留。Android base v10沿正常hash锁排队，尚未把setup失败计产品负例。

20:35：Android精确base完整原APK v10三项真实UI全部PASS：旧Saved、创建集合、强停冷启动集合保留；DefaultIcon明确启动Main而非LeakCanary。首次null-root dump暂态证据保留，最终uninstalled/absenceVerified/own ANR dialogAbsenceVerified全true。Android final完整文章流v1因am start等待超时护栏失败，实际Activity已是本轮InitialOnboarding；无自有ANR，正常卸载absence核验。v2允许该已归属Activity的Status:timeout继续等待真实fresh UI，最终行为仍必须真实控件证明，不能仅登记启动。
额外订阅语义补齐：冻结final ViewModel采用WhileSubscribed+空ReadingListsUiState初始值；首次非空query在首次debounce发射前应为空，warm新query则保留已发射内容。SavedCollectionsController新增首次内容发射门，正常UI已warm路径不变。核心176/176通过（直接node执行；首node --test因进程spawn EPERM失败证据保留），main+final v13正沿共享锁构建。v12现有Saved轮和两自然包不改。Android原版文章流增加真正只读Room快照（临时main/WAL+quick_check，不写app DB），仅保存fixture成员摘要，结束清理临时快照。

20:41：Harmony非Mock v6服务查询已恢复，实际搜索/直接Save成功；添加集合后双成员断言失败，UI显示Added to collection与Saved，但旧runner未留失败library快照，暂不定产品原因。finally卸载absence=true。下一轮保留每次真实lists/saved快照并有界等待，不降低双成员断言。
利用本轮v12新Worker诊断，在其自有锁内被动读取真正1041回调：callback_start→lease_attempt→run_failed(errorCode13900010,pid8048)。这解释旧自然run_failed的一个可复现竞争路径：DownloadLease只识13900034，而实际FileIO以13900010 Try again返回非阻塞竞争。官方错误码https://raw.githubusercontent.com/openharmony/docs/master/en/application-dev/reference/apis-core-file-kit/errorcode-filemanagement.md 已核对。主源改为13900010或13900034返回busy，权限/磁盘满/IO错误仍抛；实际DownloadLease转译6测试通过，主源+v14以BelowNormal沿共享锁短构建。两natural冻结源和已结束v12不改；真实忙结果不冒充Worker获lease或自然完成。

20:48：修正版v14真实1041 callback_start→lease_attempt→lease_busy(pid10669,errorCode0)，不再run_failed13900010；前后原生证据归档native-lease-contention-20261216-v1/native-after-report.json。仅证明正确让出竞争，不冒充Worker获lease/自然下载完成。v7新增sort driver把文字项误交id选择器失败，首5行为通过；正常卸包absence=true，修下一轮tap_text，原失败留存。
旧natural45328真实9001.5秒等待结束FAIL：233/246资源、余13公网429，naturalDelivery/workerLease/ready均false，未强制触发；cleanupUninstalled/absenceVerified=true，subjectHapPresent=false。证据harmony-natural-scheduler-unlocked-20261216-v2/report.json。旧候选continuous持lease和EAGAIN缺口不能由429跳过掩盖。新53547仍未结束且保留自己的包。
主源另补1041/1042 stop归属：仅active且workId匹配才取消，避免迟到/忽略job的stop取消另一工作；真实DownloadWorker转译3竞态测试PASS。此主源改动尚未重构建，现有v14/两自然冻结不改。遵照低负载窗口协调，下一候选仅准备；当前v8使用已建v14仅排唯一设备轮，无新编译。

20:52：v8独立排序与冷恢复已有严格实机证据：readingPageSort1/readingListSort0，集合Alpha/Saved smoke/Zoo正序、默认Saved仍持久但不显示；真实非Mock search Save后只读快照匹配[0,1]且offline=true。继续后段，未提前记全通过。主机资源由0.76GiB空闲恢复到6.45GiB、CPU32.1%，按主代理保留的低负载窗口仅启动原版Android final文章流v3，不叠ArkTS/Gradle构建，源和APK不变，用于区分BIND_APPLICATION_ANR与资源压力。

21:00：非Mock Harmony完整Saved v8已exit0/PASS，16行为全true，uninstalled/absenceVerified=true，真实Worker竞争同样lease_busy。不是14例56观察完整校准。原版Android v3/v4/v5低负载两次启动Status ok，无新增ANR，均完成final双页/创建/冷恢复；后续harness故障逐项保留：v3 sqlite context manager未显式close导致Windows临时快照清理失败，改contextlib.closing并单独核验旧临时目录absence；v4仍用旧Explore ID，v5 final Search tab实际是HistoryFragment而无EditText。按冻结NavTab/MainFragment/HistoryFragment源码校准Search卡入口，并明确长按page_list_item_title而非同文EditText，IME仅实际显示才Back。v6沿唯一Android锁继续，所有失败轮包/自有ANR absence核验。
下一源新增集合范围事务删除Undo，保留其他集合与远端tombstone；恢复新Page按当前Prefs。新旧Undo均按冻结5000ms到期并校验真实deadline，组件离开清timer；177核心PASS。下一候选v16仅准备未构建，含此前1041/1042 stop匹配修正。v14已验收阶段证据与自然v4冻结不改，无新构建叠压。

21:06：main+v16短建PASS（31639退出，无ArkTS/Gradle在跑），177核心+4实际UI撤销方法时序测试通过；worker job-id scope3项另列。每端唯一UI轮开始：Android65987/v7（严格自有Widget标题Close后第二次Search标签），Harmony14417/v9（完整真实Saved+集合Undo和真实5秒到期，无产品时钟变更）。53547仍未结束，独立自然包保留，不与UI争锁。

21:30：完整原版Android文章流v9实际Search→Save→default+custom Room双成员通过；随后发现源UI Add/Remove named membership都Snackbar后dismiss，迁移UI此前停留Sheet不符源。这是全量实机揭示的差异，不能以阶段PASS掩盖；已按冻结Dialog修正并补View集合5000ms入口、相应driver改真实重开Saved Sheet。继续细读ViewModel确认default-only移除不发Dismiss、Sheet保持；空列表重存才Dismiss；总collection limit反而Dismiss，单collection article limit保持。下一源已纠正，177核心+7实际Index呈现方法契约测试通过。候选v18准备并短建中；v17仅含前一批dismiss修正已构建，当前不拿它冒充完全对齐。
受控自然17484已用唯一bundle org.wikipedia.harmony.integration.naturalcontrolled20261216v5完成真正UI注册并进入9000秒无UI锁等待（约21:28起→23:58）：40资源提交1后真实一次HTTP429/Retry-After90，pending=true登记1041+1042，真实1041竞争lease_busy，group202未知。独立服务9768/39371保留；9保护源码逐hash等于冻结已建main v16，只有HTTP路由/bundle/profile差异。最高mock_pass，真实OS获lease+ready/progress及40文件hash独立核验才算，绝不把登记代投递。结束finally清包/absence并严格PID创建时间+脚本/cwd/evidence核对后停自有服务；公共53547原样继续。

22:13纠正：完整源码与新APK实机确认default-only移除确有_events.emit(Dismiss)，此前我在截断片段里漏看，改成保持Sheet的判断是错的。此错误改动已从主源撤回，恢复默认移除Dismiss；错误v18/expectation原证据保留并加save-sheet-source-presentation-20261216-v1/correction-default-dismiss.json，不将该22项当最终源对齐。正确Add/Remove named关闭、View/限额、5秒反馈/Undo仍保留。恢复后177核心+7实际呈现测试PASS，main+v19短建中。
透明绑定重建23680于21:54成功，9m53s/67任务；新原版final APK c81ed2a6f2451396627c126897d7ca2a9771ab70d9ae681ff307762478ac2921，122194196字节。v11真实Saved header/默认成员删除证明HTTP/en Room身份恢复，失败仅来自我的错误stay期望，卸包absence=true。原版v12/67516当前已按正确Dismiss→正常重开Sheet自动重存跑到双成员成功，继续后段；没有改生产converter/equals/isSaved。
自然22:13状态：公开53547等待139.6分钟/剩10.4，预计22:23:27收尾，93/99无新增worker lease；受控17484等44.5/剩105.5，预计23:58:36收尾，1/40仅initial lease_busy。两者都无UI锁，仍为未结束测试保留包；我不在22:18后加Harmony UI竞争公开收尾，完成后立刻按hash短锁卸包+absence，受控还停自有服务。

22:22：原版Android final完整APK文章流v13已PASS，10项真实UI/只读Room观察包括双页、创建/冷恢复、默认移除Dismiss/正常重开自动存、多集合/Cancel、All去重、default-only过滤及最终冷恢复。证据android-task04-article-flow-20261216-v13/report.json；uninstalled/absenceVerified/own ANR dialogAbsenceVerified全true，reverse仅清本轮创建项。不是14例56观察完整校准，base完整绑定重建仍待安排。
已建main+final v19成功，恢复正确default-only Dismiss，177核心/7呈现方法PASS；下一Harmony完整轮待公开自然53547收尾后开始。新轮安装前在设备锁内立即核验available>=2048MiB，不足写resourceDeferred并退出释放锁，不等内存；不改已冻结v19包。后续未建候选遵循root新资源约束：HAP available>=2560MiB、显式hvigor nodeOptions768/16、parallel:false/daemon:false、Java512MiB/1CPU，沿SDK共享锁；通用受限包装器已读。
自然22:22：公开53547约148分钟/余2，93/99、无后续lease，预计22:23:27短锁收尾卸载+absence；受控17484约53分钟/余97，1/40、initial lease_busy，预计23:58:36收尾并独立40资源hash/卸包absence/停严格核验的自有HTTP服务。两者仍未结束，包保留且无UI锁；无强制OS投递。

22:26：公开自然53547已正常进程退出并完整收尾：9002.4秒自然观察，verdict=FAIL，93/99，downloadWorkerLeaseProven/naturalWorkSchedulerDelivery/ready均false，无强制投递。六项公网429可作为外部边界，但不能抵消OS后续lease缺失。report/installation-state确认uninstalled/absenceVerified/cleanupUninstalled=true，subjectHapPresent=false，testStillRunning=false，证据harmony-natural-scheduler-fixed-20261216-v2。受控17484仍未结束（预计23:58:36），自己的包及9768服务保留，无UI锁；其最高只能mock_pass。WP原版Android正在启动，按协调先留60秒低负载再启动已建v19唯一Harmony完整轮。
未来新候选prepare_local_integration.py已仅对不存在的新目录输出显式768/16、serial/no-daemon配置并记录before/after hash；现有冻结候选不改。Android两Saved runner与Harmony完整Saved runner均加入设备锁内即时2048MiB安装门槛并落report，低内存立即defer释放锁，py_compile通过。

22:30：新生产调度修复已落主源，冻结natural controlled v5与已建Saved v19均未改变。新增BackgroundWork按仍有下载意图的真实saved key过滤资源/metadata，合并offline nextDownloadAt、job nextAttempt和metadata nextAttempt；到边界才用Date.now换算相对earliestStartTime。原1041周期条件不改。Worker lease_busy和完整pass后均重新读取持久状态登记剩余下载，并用正常30秒重试底线让消费回调退场，释放writer后才登记；active callback在登记结束前仍序列化。Worker自重登includeSync=false，不能仅以sync.enabled制造认证自动重试循环，原手动刷新/周期同步路径保留。
证据background-scheduler-recovery-20261216-v1：实际转译产品代码的6调度边界、3Worker归属、5Runtime生命周期与177核心全部PASS；涵盖真实持久deadline→90000ms OS相对delay、只读队列、busy回调重新登记、终态/明确移除/metadata耗尽不重排。原生OS投递仍pending，不能把host回归计自然完成。主源hvigor新资源配置已显式768/16/serial/no-daemon；不修改旧冻结包。
修正后v19完整Saved原生v12仍正常进行，22:29已到默认移除Dismiss、命名成员删除/正常重开恢复、All去重后段，只有该唯一UI轮，无新编译。v11因受限进程打不开既有AppData SDK锁在设备前失败，preparation-failure保留且没有安装；v12经授权使用原锁正常执行。旧受控17484当前60.6分钟/余89.4，仍1/40且无后续lease，23:58:36正常收尾不变。

22:33：正确final v19完整非Mock Saved原生v12已22/22 PASS，哈希5a3dab2261a05f5aacf55ce0454cd862390b807057ddc9199040f00168cfb225；uninstalled/absenceVerified=true，安装前available2163MiB符合2048门槛。新增native-corrected-confirmation.json明确取代v18错误default-only期望，旧失败/错误证据保留。新生产后台修复候选recovery-production-v1已准备，首次受限构建available2510MiB<2560即时resourceDeferred=true/buildStarted=false，无SDK/设备等待，不计编译失败或通过；等root单C++自然结束释放内存后重试独立v2证据。新HTTP-only候选将逐hash保护全部runtime源码（除WikiHttp transport），不是仅9个局部文件。旧受控17484冻结不变，23:58:36结束才卸包/absence并停自己的HTTP服务。

22:36：后台修复生产隔离候选受限构建v2已PASS（50.7秒），SDK实际node堆768/单CPU观察匹配，wrapper source unchanged、进程结束、SDK锁释放；Element rooms→root gzip依次接短构建。生产候选_sources/wikipedia-harmony-recovery-production-20261216-v1仅独立bundle/first_version声明，公网origin不改，用作新完整runtime编译回执，不因编译就计自然后台通过。
下一受控自然候选_sources/wikipedia-harmony-natural-controlled-recovery-20261216-v1已准备，唯一bundle naturalrecovery20261216v1，新独立HTTP服务7608/48289（natural-controlled-recovery-http-service-20261216-v1）仅为本轮尚未开始的测试准备。100个实际runtime源码逐hash与刚构建新生产回执相等，唯一runtime差异WikiHttp网络边界；原40真实MathJax字节+构造envelope仍最高mock_pass，Scheduler/clock/queue不为测试改变。等待既定SDK次序再建HTTP候选，安装前2048MiB门槛，失败/中断独立收尾；不动旧17484服务9768/39371与冻结包，旧轮23:58:36正常结束。

22:47：原版Android v14新增删除验证在选中断言失败，完整前10行为仍通过；fresh XML明确长按打开真实ReadingListItemActionsDialog（Select/Remove from collections），不是直接选择。已在driver补实际Select步骤，无产品改动，v14 uninstall/absence/ANR absence全true；下轮待新自然注册后再跑，不能将这次harness跳步计产品负例。
精确14的多语言准备：新增可选include-french-loopback，仅新APK候选显式声明anonymous French localhost:81及HTTP/fr Room回读，English localhost:80登录路径保留；Room converter/CookieManager/equality/业务不改。task04-french-loopback-source-audit-20261216-v1三个冻结pin替换适用静态审计PASS，nativeFrenchRoomIdentityPending=true，尚未重编或计任何14例。首脚本SyntaxError未触设备/源码替换，留v0失败。
HTTP-only HAP两次因实际preflight<2560即时defer（v1/v2）无构建；只读诊断后来定位正常WP短HAP正在编译，未停任何进程/未改门槛。WP76580 PASS后主动释放短窗，Wiki9117/v3已过门槛正常开始唯一768/512/1CPU构建，完成后新自然轮只等1800秒实际OS机会、无force且等待不持UI锁，最高mock_pass。旧17484预计23:58:36结束，仍独立保持，不因新候选改变。

23:11阶段：Android原版v15/session40556完整13观察PASS，新增真实操作菜单Select→1 selected→Unsave确认→Room零成员→Undo→双成员恢复→冷恢复保持；uninstalled/absenceVerified=true，无新ANR。原report的deleteUndoRealElapsedSeconds=7.062包含确认helper额外fresh dump和前后Room读取，不能当Snackbar寿命；另存undo-timing-interpretation.json，未来driver拆分实际点击间隔与整段时长，不变更产品5000ms。
真实订阅probe已准备：AndroidTest通过Main→Saved真实widget listener，观测同一实际Fragment VM/Room在50ms前后；另一个真实生产VM的cold首次订阅单列，不冒充warm UI canonical。隔离源副本v2的2002个app/src/main文件逐hash同已验完整final v4，仅androidTest新增，未编译/运行/nativePending；v1受限复制values-zh-rHK PermissionError留部分失败，v2经允许完整复制。重编包装器已准备，默认6144MiB门槛、4GiB/单worker/低优先级与原Android build锁，等待root协调窗口；不自行叠重编。
已按root要求补共享端口表Wiki18772/18792/1880/39371/48289与device80/81、历史18768绑定失败准备退役（归Matrix PG）；未来prepare资源port必填，服务默认OS端口且拒占保留表。未来resource HTTP改独占socket/健康源码hash，真实SO_REUSEADDR抢绑被Windows10013拒绝；完整小型HTTP预检PID6248/1372立即按PID创建时刻/脚本/cwd/evidence归属停止且processAbsenceVerified=true。两正在等OS的服务原加载源b3ad…已各自归档startup-source，未重启/未改fault状态，当前39371→9768、48289→7608单owner；18765→15476、53561→14452也单owner。新的exclusive MediaWiki入口仅准备未切换（不改原adapter/共享handler/PHP/DB/config），不宣称当前活跃facade已独占。
新修复自然59177已21.3分钟/余8.7，预计23:19:32按hash短锁收尾，仍1/40、没有新1042 callback，正确89433ms登记只证明deadline修复，不是OS投递验收。设备API23明确支持since22字段。旧17484已102.3/余47.7分钟至23:58:36，同样1/40、仍未结束且保留包/9768服务；两等待无UI锁，无强制调度、无产品时钟/队列/分组修改，最高mock_pass资格仍未获。公开53547已FAIL并卸包absence，不改历史38或14×4计数。

2026-12-17 00:13补录：自然后台三轮均已结束，当前没有未结束的Wikipedia长测试包。旧受控17484/v1为9001.9秒、1/40、没有后续OS Worker lease，mock_fail；uninstalled/absenceVerified=true，严格核验9768归属后停止，processAbsenceVerified=true。首修复59177/v1为1804.1秒，同样1/40且无后续1042，已卸包与7608服务absence。周期首次延后版本85189/v2为1800.8秒，1041 earliestStartTime=7200000、1042=89350毫秒已原生登记，initialPeriodicCallbackObserved=false，但仍未获得真正OS Worker lease、1/40，mock_fail；uninstalled/absenceVerified=true、2492服务processAbsenceVerified=true、本轮11086 reverse absence=true。不能以一次本地429已经解除或正确登记代替OS投递成功；保留所有失败，不再仅调earliest或重复等待两小时。旧39371/48289映射的创建基线未存，不盲删他人可能共享映射；冻结端口仍保留。

API23本机只读持久调度诊断permissionDenied；shell上下文Native NetConn四项查询返回2100208，querySucceeded=false，因此不把默认值0解读成无网或非计费。网络1042实际ANY、无充电/屏幕/空闲约束；kernel eth0不能推断framework bearer或metering。证据natural-scheduler-system-readonly-20261216-v2与native-net-capabilities-readonly-20261216-v2，临时原生查询文件清除absence已核验。

本阶段177核心、7实际转译调度边界、3 Worker归属、5 Runtime生命周期通过；新生产候选recovery-production-v2及受控v2完整HAP均已构建成功，OS自然投递仍失败。空周期回调可能消耗派发机会仅为推断，没有直接OS quota/group计数；不能将这一假设写成已证实根因。接下来按冻结Android CoroutineWorker/CONNECTED/2秒初始延迟/REPLACE和forced优先的真实语义核对后台系统托管下载：新增request.agent独立组件候选_sources/wikipedia-harmony-request-agent-probe-20261217-v1，独占端口51007（当前未启动），只准备了40份真实捕获资源的系统BACKGROUND任务、真实Home后开放网络、回前台前native SHA验证与精确finally卸包/映射/服务清理。尚未编译/装机，SDK通过也不等于产品离线队列完成。参考官方request API及backgroundTaskManager资料；平台托管能力和完整产品接入分别取证。

原版精确重编：base-v3/final-v5已完整准备，法语匿名localhost:81绑定不改DAO/Room/equality；final包含单独真实warm/cold订阅探针，尚未运行不计14×4。合批v1在源码hash复核后因受限进程不能打开AppData既有heavy锁而失败，buildStarted=false。经授权原锁重跑v2/session73003，base在available5403MiB下真实4GiB/worker1/单CPU开始，最终报告待收。Root5818在此前39秒夹具失败后已释放heavy锁，无并发Gradle；Android保存暂停由root77800维护，禁止另启VM。所有历史38/agent_result/task04 14×4=56观察状态保持不变。

2026-12-17 00:13：按冻结SaveArticleSheetViewModel init/CoroutineExceptionHandler与真实Compose初始值核对后，主源修复异步展示时机：Article与搜索Save入口先显示初始sheet，再异步解析/默认保存；非IO错误只日志，保留sheet。关闭或替换Controller立即失效，迟到metadata不得新增默认成员或触发离线意图；完成时只刷新仍属当前sheet的UI。v19与自然/SDK组件已准备副本均未改。save-sheet-async-lifecycle-20261217-v1：179核心、9实际Index呈现、3实际Runtime边界全PASS，含延迟解析/关闭/替换/HTTP503，不计原生或canonical完成。node --test子进程在受限环境spawn EPERM发生于测试体之前，保留边界记录；直接运行各node:test模块均通过。实际HAP/原生验证仍pending，下一新候选取证。

00:18补录：取消守卫进一步覆盖Library实际写队列：若metadata已经完成、默认保存尚排在另一次持久写之后，关闭sheet仍会在变更开始前取消该次保存，不只检查网络响应时刻。save-sheet-async-lifecycle-20261217-v2为180核心+9呈现+3 Runtime均PASS，真实HAP/native仍pending。新完整候选task04-final-20261217-v21已准备、未构建；中间v20仅准备并标注被v21取代，未安装/未造验收。canonical-mediawiki-fixture-20261217-v1使用createonly新增本地Ada_Lovelace/Paris并匿名独立readback，英语/法语客户端身份需新APK实际验证；不写Room或benchmark预期。

后续阶段：base-v3完整APK已PASS，fa58b27f5f461ecf27aa48713035b724f8b8a41c28b04c1705211aad010b0507/121528186B，证据android-task04-french-pair-build-20261217-v2/base。final v2/v3/v4在1747/3794/3925MiB诚实defer，均buildStarted=false；本方预检改1MiB流式SHA保留完整archive/逐文件核验，final v5/session63649在4336MiB下已实际4GiB/worker1开始，尚待结果，不降资源门槛。Android仍由root77800保存暂停，未排UI。
新异步sheet完整候选v22仅准备未编译；v20/v21保留中间源码，未装机、不计通过。save-sheet-async-lifecycle-v3补实际Runtime操作计数/drain，确保立即呈现结束后metadata仍在writer交接前排空；180core/9呈现复用源hash不变的v2日志，4实际Runtime重新通过，native pending。
法语UI入口核对发现独立18765无SiteMatrix扩展，action=sitematrix返回badvalue；不篡改原版业务/Room来跳过。真实公开API preflight-v1因本地失效环境代理Win10061失败，v2禁用代理后200，完整374语言、24602B/SHA b51d4cbf90caaffc1c6aeb90f97e3313f67f10b86f8f0be8f8a5b3173e61b867。root批准独立唯一端口辅助入口。task04-service-gateway-preflight-20261217-v1独占52216 live转发通过：真实18765 siteinfo/fulltext、summary/reader与直连正文双SHA相同、真实POST登录/cookie/注销均通过；sitematrix匿名转真实公开API全矩阵，所有响应未改写，未改18765/PHP/DB配置。预检结束自有process/listener absence均true，端口已保留；当前没有辅助服务常驻。captured-mock模式需显式指定完整官方响应并绑定SHA，若使用不得宣称live全服务。

00:51后续：final v5完整APK及独立订阅testAPK已整体Gradle PASS，session63649退出0，1233.391秒；final APK 38854f9a4bff7797f3ed4bfd0c614855f0ad0f999875b06a961f8611e212b9a2/122194221B，testAPK b25eb90a31bd90cb2f4c9589bf80204a142711221aeea675b357d68307a945c5/5350675B。加上已PASS base-v3，两份精确完整原版及原生订阅探针均可复核，但尚未安装/执行新Native轮，14例56观察仍未完成。
精确英法三身份完整UI driver（android_task04_language_memberships.py + task04_android_native_round.py）已准备/py_compile，未运行：真实创建People/Places、搜索保存en Ada/en Paris/fr Paris，通过实际语言设置+完整live SiteMatrix；为了建立fr仅Places，利用原版真实Add-to-Saved已有项→View collection入口，默认列表搜索后按Places芯片确定fr行，只删除默认成员而保留Places。新All renderer不显示语言徽标，不以Paris行位置猜语言；全部成员由实际Room只读快照核验。gateway模式默认live，captured-mock只能显式指定完整已捕获响应，报告networkMockOnly=true，不自动混用。finally覆盖本轮新包卸载/独立absence、80/81自创映射absence、owned ANR、独占gateway进程/listener absence；不触碰已有包和其他项目。root正协调两VM安全资源窗口，本路无设备排队，也未启动Node/HAP，不手启VM。

后续构建完成：SDK request-agent-v2与完整task04-v23两个HAP均PASS，按root新资源窗口CPU2/mask4、Node768/Java512/单核/SDK锁串行且均未提前装机。SDK构建47.406秒、available5417；full v23 wrapper116.61秒/SDK41.204秒、available4682，HAP 118c9cf7f97a1de2fcbbb8df1248aa8a5afa600388405fb6fe3e6f4fc751a96b/5166633B。完整runtime审计为101文件、99逐字主源一致，仅origin52216/profile task04_final两项声明例外，5个integration文件before/after全部核验。v22仅准备并被v23替代，未构建/未装机。新辅助服务按轮独占动态host端口，HAP内device52216/51007保持冻结，通过本轮新建映射相连；每个实例端口/源码摘要/所属轮次记录audit，结束进程/监听absence，避免以SO_REUSEADDR越过TIME_WAIT，历史host52216仍保留。
真实metadata外部边界预检v2通过503/延迟后原正文双SHA一致/真正RemoteDisconnected，三个独占实例1776/1780/1788均已停止并独立process/listener absence。完整HAP的非IO初始sheet、关闭后迟到响应取消、canonical Original_Title IO fallback三份Native driver已准备，尚未运行，不当作OS/产品通过。Original_Title仅经createonly API新增，Ada/Paris旧fixture内容未覆盖。
Android已恢复后的新base v1在1961MiB门槛前defer、未安装；APK校验改流式后base v2/session44281在2513MiB真实3/3 PASS：legacy Saved、正常创建集合、冷恢复。卸包/独立absence/own ANR absence均true。新final article+subscription v1因1759MiB门槛前defer、未安装，保持2048不降。Root 57154短Android注册先走，本路未堆Android第二轮，也未启动HARM新Native。
按root新明确授权执行历史清理：legacy-package-provenance-v2只读检索证明5个指定旧包的自有AppScope/当前SDK receipt精确SHA，并与历史归档SDK source digest及同目录已结束report绑定。cleanup-20261217-v1再次独立复核、排除活跃host test后持15555 hash锁精确卸载：integration、onboardingv3/v4、placesv1/v3全部uninstalled/absenceVerified=true，设备枚举67→62，其他枚举包完全一致。新task04final/agentprobe及其他项目明确排除，没有读旧应用数据。旧report成功或失败均按已结束处理；授权依据不是界面快照的包图标或字符串命中，collector自身test-source命中不用于清理判定，未来已排除自引用。Root正在协调短暂停空闲Harmony释放RAM，清理结束本路无设备/Node/JVM runner。历史38与task04 14×4=56观察状态均不改变。

第二次Harmony正常保存暂停窗口：本路无设备/构建runner，按root明确顺序Root47791→WordPress修复tiny→Wiki final等待，不排HARM。重新核对冻结final MainFragment/menu_main：实际menu_search_lists正调用ReadingListsFragment.startSearchActionMode，独立订阅probe入口正确，无需重编。Android轮runner进一步覆盖adb映射建立成功但响应丢失的清理窗口：创建前记本轮所有权尝试、实际清单核验，删除异常后仍独立枚举absence；业务APK/编译probe和源产品语义不变，py_compile通过。

文章后台接入设计约束（SDK Native尚待）：当前ResourceTransport.download(url)单资源Promise接口意味着仅把WikiHttp单请求换成request.agent，仍会在应用挂起后阻断后续资源的创建；不能把40个独立预登记文件的组件成功直接当文章动态图闭包成功。生产接入需持久化资源URL→系统taskId→目的文件关联，注册已知资源批次，真实CSS/MathJax/related/media解析产生新依赖后继续登记；冷恢复只在真实COMPLETED且内容/hash/配额核验后提交现有ResourceStorage。retain/remove/cancel必须依据仍被其他文章引用的资源集合撤销本轮系统task，防止用户明确移除后系统仍写入。429/Retry-After需独立观察SDK真实策略并保留队列deadline，不能用强制callback或把已有ReadingLists401恢复改自动。

Android final新完整APK实际轮18677 / android-task04-article-subscription-20261217-v2：available4790MiB，13项文章保存/成员去重/过滤/取消/删除Undo/冷恢复均true，生产包卸除及ANR/80映射absence均true；整轮FAIL，因为driver把testApplicationId猜成integration.test，实际二进制manifest经aapt确认org.wikipedia.test→target org.wikipedia.integration，订阅尚未启动。原失败report逐字保留，cleanup-identity-correction.json明确原probeAbsence只是错误猜测包名，不能证明实际test清理。独立android-subscription-owned-cleanup-20261217-v1在5554 hash锁内证明实际test firstInstallTime=lastUpdateTime=01:45:08严格位于本轮01:41:44～01:45:12，设备base.apk SHA逐字等冻结b25eb...，然后精确卸载；实际两包absence及其他枚举包不变均true。Root已接收设备交接。新runner不重编APK，改从实际二进制manifest读production/test package+instrumentation runner+target，安装前保护两实际包并归档完整包清单，后续finally覆盖实际test包。历史38与14×4观察计数不变。

修正实际包名后的v4 / session36980：13文章/成员/Undo/冷恢复再次全true，真实instrumentation现已启动；整轮仍FAIL，精确原因是主线程Handler安排的50ms观察实际落在150ms硬窗口之后，不放宽断言/不改产品。pre-install完整264包清单归档，实际production/test均absent；本轮finally两实际包、ANR、80映射absence全true，设备已交Element OAuth。现runner修正失败先pull独立measurement JSON再assert。新的只读observer在同一次实际setText/首次collect内按真实绝对50ms时刻安排StateFlow原子快照，避免排在UI主线程帧之后，仍要求真实elapsed<150，未替换任何生产clock/Room/dispatcher。Root批准仅缓存AndroidTest重编（2GiB/单worker/heavy/4096门槛）；android-subscription-observer-build-20261217-v1在3987MiB门槛前defer，未变任何v5源/testAPK、未启动JVM，不重编生产APK38854。后续事务脚本将新testAPK存独立audit，并finally独立恢复原probe源和原b25eb testAPK，逐SHA核验完整production source manifest及APK均不变。v3主机初始化错误在adb/设备锁之前，preparation-failure独立保存。

等待订阅test缓存构建期间补齐ReadingLists后续受控外部边界，未改共享脚本/18765配置/客户端：task04_readinglist_accounts.py复用现有dispatch协议，实际默认MediaWiki cookie→userinfo owner、checktoken验证CSRF，每owner隔离store并原子fsync日志持久化、重启恢复IDs/事件时间/墓碑。readinglists-account-contract-v2九项host测试PASS（显式synthetic-auth，含冻结临时账号命名边界）；readinglists-real-auth-boundary-v1真实18765五项PASS、logout及旧cookie失效核验。独立gateway可显式--readinglists-contract account-v1（默认none完全保留原路径）；真实HTTP account-contract-v2四项POST/PUT/DELETE/独立读回/持久owner检查PASS，退出后REST401，本轮54863 child/listener absence均true；v1/54685亦已清理。真实会话仅通过正常API创建/退出，未改已有内容或配置；不报告数据库运行时字节完全相同。账户层及既有contract源SHA与启动profile/归档源码逐字核验。以上全部是外部服务契约与bridge证据，不是Native客户端同步/切号完成，task04 canonical计数不改。

仅test缓存重编15752已PASS（android-subscription-observer-build-20261217-v2），277.266秒，门槛实测available8110MiB；仅assembleProdDebugAndroidTest --offline，实际daemon -Xmx2g/ActiveProcessorCount1/affinityCPU0/BelowNormal16384归档，原生产相关任务均UP-TO-DATE。新独立testAPK 49e8adc952ef4e661d99979e8d8df0ce2d89c36d40a70b1fdba39b7e4bc92443/5412814B，实际manifest org.wikipedia.test→target org.wikipedia.integration/AndroidJUnitRunner；新source f11e0e70098594602349de02e4b039aaa66f073bc181a2d71a2fa15f2df495e2。事务finally已逐SHA恢复v5旧probe源580066...和旧testAPK b25eb...，2626生产源manifest前后完全一致，生产APK38854...未变；自有构建进程及全部后代absence=true，heavy锁已释放并通知root恢复两维护设备。新探针Native仍待，不为构建成功提升case状态；此刻无Wiki运行/排队。

request.agent一次429观测补强：冻结HAP不动，HTTP边界logger增加真实monotonic时间，记录429开始发出时刻；native driver分别记录SDK是否真正自动重试、actualRetryDelaySeconds、retryAfterRespected，40 native文件字节成功与90秒策略分别保留，早重试不冒充产品退避通过。request-agent-service-boundary-20261217-v3真实一次429/Retry-After3预检PASS，实际间隔3.016秒、40捕获资源SHA全部一致，gate前不放行，独占动态监听及process/listener absence均true；该3秒仅host预检，Native仍固定90秒，未改生产时钟/队列/OS调度。French完整UI helper依原OnboardingFragment Skip按钮补实际首启入口，Sync collections两种No thanks/Not now标签均处理；只驱动真实控件，未写Prefs/Room，Native待，py_compile通过。

正式文章system agent生产集成已落主源：核心Offline新增批次登记/逐项commit清理/retain/retry/lifecycle接口，ArticleResourceAgent持久化canonicalURL→UUID私有文件→真实taskId，最多40初始化任务滚动分配，沿原串行start/Commons节流，不用组件40并发替代生产策略。原Core解析真实CSS/MathJax/metadata并发现新边，边与字节先持久再登记后续任务，ready仍要求完整hash/配额。Native回调只写内存，不越单writer lease写queue；核心cancel/remove保留共享引用，缺SDK响应时不把HTTP错误当成功。Runtime预备真实wantAgent，前台Save/显式下载在metadata等待前建立preparation资格，HOME后仅凭真实transfer/preparation继续SavedDownloads，不伪改foreground；关闭sheet资格幂等释放。180core+4sheet+3download lifecycle+2worker PASS；实际新Agent+Offline+Runtime十项host测试v6/v7均PASS（SDK边界mock，native未通过），含迟到CSS/MathJax、原taskID冷恢复、create→persist孤儿窗口、共享cancel、移除晚响应、quota、42990持久、40容量滚动、立即suspend后metadata晚到至最终释放lease以及loopback wire URL保留canonical身份。v1/v2/v4早期host失败分别为测试SDK UUID/File关闭签名与harness初始化顺序，失败证据均保留，未作为产品PASS。
完整新候选v2审计103runtime/101逐字主源一致，仅profile与ResourceTransportOriginConfig两项例外；正式HAP build-v1在2480<2816门槛前defer。build-v2/session48776实际尝试后ArkTS FAIL（字段参数声明及WantAgent类型导入），未装机，失败候选v2与日志原样保留；主源已改为显式字段/构造赋值及SDK命名WantAgent类型，准备新候选v3，同样103/101审计PASS，host十项v7 PASS。等待Root Ring/Profile批次释放后再申请SDK，不降门槛。
完整外部网络图fixture article_agent_graph_service：40真实捕获MathJax+有效嵌套CSS2+真实PNG1=43，初始仅2根。metadata必须实际HOME标记后放行，CSS须先独立读出客户端初始2根再放行。graph-service-preflight-v1经实际MediaWiki/Offline解析器真实HTTP闭合43并逐SHA一致，独占服务已process/listener absence；新增冷阶段资源503仅外部故障开关，不改客户端数据。harmony_article_agent_graph.py已准备正常HOME→后台43文件独立sha→UI owner在ready后释放lease→实际新PID冷Reader/无资源重下，以及移除downloadRequested=false+excluded意图跨冷恢复、可选下载中冷handoff三类；尚无该正式新HAP Native通过，不计完整迁移/14×4/38。


### 2026-12-17 正式文章 Agent v3 构建通过，完整资源图实机待恢复窗口

- `article-agent-product-build-20261217-v3/report.json`：28544 退出0，SDK 46.078秒；可用内存4248MiB≥2816，CPU2/mask4、Node768/Java512，构建子进程缺席核验通过。HAP 5242363字节，SHA256 `cc39c68b3e554c339d0f857949127313c9d735fa28c35eeb7dbf36df0f12cbb1`。冻结候选 `_sources/wikipedia-article-agent-20261217-v3`，生产103运行文件中101与主源逐字一致，只有已声明的profile/网络受控配置例外。
- 完整43资源正式队列driver已准备：保存后立即HOME，由真实UIAbility背景事件放行metadata，再由已持久的2个根资源状态放行CSS；核验动态闭包、后台所有文件hash、最终lease释放和实际冷重启。冷阅读检查进一步通过原生Web Find搜索正文短句匹配，避免只凭Web控件存在认定实际HTML加载。`py_compile`通过。
- 当前仅完成构建和host验证，尚未执行此候选的完整图native；HARM14767维护暂停期间不安装/启动设备。所有此前Wiki设备轮均已结束并精确卸包、独立absence核验；当前无Wiki设备或构建runner。canonicalCaseVerdict仍false，38历史计数和四向正式验收不变。

- `article-agent-graph-service-preflight-20261217-v2` 再验证通过：真实Core/MediaWiki解析43资源，冷缓存阶段资源GET确实503拒绝，独占服务process/listener均缺席。
- 后续主源健壮性修复：真实Agent response的畸形Retry-After日期原可产生NaN退避截止；现在仅接受有限delay，否则保留0并由既有429全局90秒策略处理。新增真实Offline持久重开有限deadline回归，`article-agent-contract-host-20261217-v9` 11/11通过（仅host SDK边界模型）；v8因node --test子进程spawn EPERM未执行已保留失败。冻结v3 HAP/候选不改，下一候选再包含此修复；正常200完整图native仍使用原v3，不额外重建。

- `task04-canonical-mediawiki-fixture-20261217-v3`：在真实18765 API中createonly创建Cafe、Tea、Default_only、Default_and_travel、Travel_only、Grace_Hopper、Synced_Article，独立匿名读回正文SHA，pageId133–139/revision198–204；Ada/Paris/Original_Title原夹具逐字一致保留。未写客户端Room/持久状态，不改数据库配置/LocalSettings；这是后续搜索/过滤/同步真实UI的服务夹具准备，不计canonical通过。Cafe的Café展示标题仍需按原契约另核对，不能仅凭Cafe页面存在当作该例完成。


### 2026-12-17 正式文章完整图首轮背景传输正证据，冷阅读夹具补正

- `article-agent-full-graph-native-20261217-v1` 在SDK锁打开前被当前受限执行拒绝，未安装/未触设备，保留PermissionError13失败。v2/22862按同一原有锁提升执行，不改变锁路径或命名。
- `article-agent-full-graph-native-20261217-v2` 整轮FAIL：可用4996MiB，真实保存→HOME仅0.563秒，实际背景UIAbility事件后放行metadata，捕获初始仅2根且均有持久真实native tid/file；最终动态闭包43个唯一系统任务completed与registered对应，所有43个原生资源文件SHA在回前台前逐一一致，foreground writer lease已释放。实际冷进程已更换PID。
- 严格冷Reader断言未过：首轮fixture仅资源GET503，而summary/metadata/mobile-html仍可200，产品正常进入在线Reader，无离线徽标。不能把此轮提升整轮PASS；失败UI/状态与所有背景正证据均归档。最终own包uninstalled/absence、reverse absence、独占服务process/listener absence、临时安装HAP缺席均true，锁释放。
- 独立fixture冷阶段已同时503拒绝本文章metadata/summary/mobile-html和资源；`article-agent-graph-service-preflight-20261217-v3` 正式解析43图及全部冷阶段503验证通过，服务清理核验通过。未改变共享18765、客户端HAP/状态、生产时钟/队列。v3同冻结HAP新轮26044正在原锁中进行；冷Web原生Find正文匹配和实际API拒绝日志均继续严格验证。


### 2026-12-17 正式文章 request.agent 完整43图原生闭环 PASS

`article-agent-full-graph-native-20261217-v3/report.json`（26044退出0），同冻结v3 HAP `cc39c68b3e554c339d0f857949127313c9d735fa28c35eeb7dbf36df0f12cbb1`，可用4532MiB。`productionQueueUsed=true`、`componentOnly=false`、`networkMockOnly=true`，只受控替代外部HTTP字节；未写客户端状态、未改生产时钟/队列或注入SDK回调。

- 真UI保存→HOME 0.594秒；真实UIAbility背景事件后才放行metadata，初始仅2根且都持久真实系统tid/file；CSS晚放行后由实际解析发现完整43资源。
- 43个唯一系统任务completed均对应真实registered；43个真实资源文件SHA逐项匹配，并且全部在任何回前台前完成。背景writer lease释放，系统任务manifest和临时文件已退休。
- 真force-stop/start更换PID；外部服务实际503拒绝文章网络，离线Reader徽标出现；实际Web原生Find查找正文短句结果1/1，不凭about:blank的Web控件存在认定加载。冷重启未重新下载资源。
- 结束立即精确卸本轮新包且独立枚举absence=true；自有reverse、服务process/listener、临时安装HAP均缺席。原有应用未卸，无Wiki设备/SDK/heavy队列。

此项闭合正式文章队列正常完整动态图与冷阅读，不替代传输中冷恢复、retain/remove-cancel、429真实退避专项或完整客户端/14×4验收。下一有限窗口可用同冻结HAP继续移除与传输中冷恢复，无需重建；38历史和canonicalCaseVerdict=false保持。


### 2026-12-17 正式文章单页移除与冷意图恢复 PASS；双文章共享引用已准备

- `article-agent-remove-native-20261217-v1/report.json`，23067退出0，RAM4409MiB，真UI保存→HOME0.593秒。真实两根系统tid登记后，原UI移除下载使队列/系统task manifest清空，库中downloadRequested=false、SavedDownloads.excluded持久化；实际更换PID冷重启后任务没有复活，没有资源重下，native临时目录空。结束own包uninstalled/独立absence、reverse、服务process/listener、临时HAP全true。此轮只证明单文章取消/持久意图与冷恢复，不冒称多文章共享引用或传输中task继承。
- 双文章共享引用新fixture仅增加第二个外部HTTP文章身份（不同pageid/标题，资源根完全相同），不改客户端HAP。`article-agent-graph-service-preflight-20261217-v4` 真实HTTP两文章元数据/同2根、实际Core43资源图和冷API/HTML/资源503全部通过，服务process/listener缺席。
- 新driver `--remove-before-css --shared-retain-before-css` 已prepare/py_compile：真实UI保存两篇并等待2逻辑job共用原native tid；移除首篇保留同tid与另一篇downloadRequested；移除最后引用记录实际removed事件、两排除意图，冷进程验证不复活。尚未native、不计通过，当前无Wiki设备/SDK/heavy队列，按父调度等待窗口。

- 后续共享/冷恢复driver进一步加严：共享CSS必须有真实HTTP requested且native.started>0，同时尚无response-start，证明移除前实际正在传输；最后引用移除在卸包前保存真实native removed事件与原tid对应。独立inflight-cold模式另要求原持久CSS文件UUID在冷进程最终completed中保留；系统若更换tid则必须有同UUID旧removed→新registered链，原tid是否复用单独诚实记录，不能只凭最终ready判恢复。以上只prepare/py_compile，未运行native、不新增通过计数。

- Android剩余Saved精确回归继续prepare：新增 `android_task04_independent_sort.py`，仅真实UI先临时save/unsave Ada使默认列表真实建立且为空，再建Zoo/Alpha，分别设置文章反序1/Collections正序0，读取实际Prefs仅归档2个sort键（不归档完整敏感偏好），核对UI Alpha→Zoo与Collections容器无默认Saved行，实际冷启动后重验独立模式与逻辑Room成员不变。默认Room listTitle可为空（已有真实v5 Room证据），不误当本地化Saved字面名。未执行native、不计case通过。
- `task04_android_native_round.py` 现从实际APK二进制manifest取包名并绑定原artifact SHA，归档identity源；安装前/卸包后均归档完整pm列表，要求包含android框架包并格式有效，保护实际预存包、独立absence核验。French/排序两个prepare driver的py_compile通过，无新APK/HAP重建或设备队列。

- `android-sort-preparation-20261217-v1/report.json` 只读实际aapt检查通过：完整final APK manifest包名org.wikipedia.integration、SHA仍38854f9a4bff7797f3ed4bfd0c614855f0ad0f999875b06a961f8611e212b9a2，三份driver/helper源SHA归档。preparationOnly=true、applicationInstalled=false、nativeClientPassed=false，未启动设备/构建。

- 共享专项避免测试UI自身撞生产45秒deadline：真实旧轮CSS在途17.398秒，重复搜索另耗27.7秒。现初始前缀查询实际返回两独立文章，返回原Search直接保存第二篇；不延长production timeout/不伪时钟。HTTP preflight v5已验证两个真实选择，仍待native。
- fixture HTML补充真实格式mw:pageId与revision来源，实际Core应解析主127/192、Shared128/193；Saved摘要临时pageId可为0，逻辑身份仍为语言+标题，不能误把它当Room id。v6 host预检发现有revision时media-list多一段而旧fixture404，失败保留且服务清理；仅独立fixture修正合法revision路径后v7完整43图/两文档真实metadata/冷API503均PASS，服务process/listener缺席。冻结HAP和生产源码未因本fixture变更。

- 小型Signal辅助任务已交回Root：新目录同签Instrumentation仅编译PASS，实际aapt/Dex/证书严格一致验证，未安装/未执行crypto；详见`audits/native_dependency_migration_20261210/android-profile-reference-prepare-20261217-v1/report.json`，不计Wiki或Signal原生完成。当前Wiki仍无设备/SDK服务队列。
- 中断收尾补强：reverse已创建而确认阶段KeyboardInterrupt时，`task04_hdc_mapping.py`仍返回已证明安装前缺席的精确attempt identity，让所有调用者的creationVerified断言中止并finally移除自己的映射。`mapping-interruption-cleanup-20261217-v1` 6/6 host边界测试通过，包含CtrlC/原有映射保护/ack丢失/卸除后fresh absence，未触设备。


### 2026-12-17 04:52 正式文章双引用 retain/remove-cancel 原生 PASS

`article-agent-shared-retain-native-20261217-v1/report.json`，96573退出0，121.563秒，RAM3808MiB，保存→HOME0.578秒；仍同冻结v3 HAP，productionQueueUsed=true、networkMockOnly=true。

- 原UI分别保存两个真实HTTP解析文档（127/192、128/193）；两个逻辑job共用同两原生tid/file，CSS实际requested/started且响应未发，最终在途28.985秒，未改变原45秒生产timeout。
- 真实UI移除首文章后，另一篇job和downloadRequested=true保留，原两个native tid均未变；移除最后引用后捕获2个真实removed事件，queue/native manifest为空，两个excluded意图持久化。
- 真更换PID冷启动后无任务复活/资源重下，临时native文件为空。结束精确own包uninstalled/独立absence、自有reverse、服务process/listener、临时HAP均缺席，HARM锁已释放。未运行在途cold或429专项，不冒称完整客户端/14×4完成，38历史不改。

Root短Avatar组件插入后再明确交inflight；Wiki当前无额外设备/SDK队列。辅助Signal device.py与独立v2 payment/avatar原类反射源只prepare/py_compile，v1小APK仍同签build-only、从未由Wiki安装；不计任何客户端原生结果。


### 2026-12-17 正式文章在途进程冷恢复整轮 PASS，后续配置源与host完成

- `article-agent-inflight-cold-native-20261217-v1/report.json`：53926退出0，148.391秒、RAM3737MiB、保存→HOME0.563秒，同冻v3/原45秒。真实CSS在途force-stop，PID13554→14054；原CSS tid实际复用、持久文件UUID保留，再次真实HOME后动态43资源全部系统completed/原生文件SHA一致并释放background writer lease。随后第二次真实冷PID，文章网络503独立记录，离线Web Find正文1/1、不重下、native临时文件空。own包卸载/独立absence、自有reverse、服务process/listener、临时HAP均缺席，HARM已交WP Reader。仍不是自然WorkScheduler投递或全客户端/14×4验收，38不动。
- 经Root明确同意，主源新增默认空 `ReadingListProjectOriginConfig.ts`：生产仍原public HTTPS，仅受控候选允许en=http://localhost、fr=http://localhost:81。两端wire project字符串一致，server未做平台分流或数据改写；配置覆盖的语言不会把public同名wiki当别名合并，其他语言public行为保持。当前未声明原冻结public身份已对齐。
- `readinglists-project-origin-host-20261217-v1`：5项新配置/真实Core协议roundtrip检查与原180项core全PASS，纯host边界、未安装。
- `project-origin-and-backoff-source-preparation-20261217-v1`：只准备未build两候选。`_sources/wikipedia-readinglists-project-origin-20261217-v1` 104运行文件100逐字同主源，4项声明配置差异（profile、MediaWiki API、ReadingLists API、project origins）；实际Android base/fa58与final/38854 WikiSite及remoteEntry producer源SHA/原APK SHA绑定。`_sources/wikipedia-article-agent-20261217-v4` 104运行文件102同主源，仅profile/transport配置不同；NaN Retry-After guard的Agent源SHA与host11通过的v9逐字相同。旧v3冻结候选/产物从未回写。
- 当前无Wiki SDK、HARM、Android、服务等待器。后续受控同步Native、429真实退避和精确56观察仍待，不以本批source/host替代。


### 2026-12-17 本地下载完成误触同步的定向修复（source/host）

- `readinglists-offline-retry-diagnostic-20261217-v2`：实际Runtime方法、从源码提取的Library callback绑定与真实Library，真实host计时无伪钟。401正确刷新CSRF后保留pending且无立即重试；随后仅setOffline(true)，2035ms后自动第二次setup并完成push（1→5请求），没有用户刷新。v1因host loader漏OriginConfig的模型失败保留，未冒作产品失败。
- 冻结Android `SavedPageSyncService`完成只调用Dao.updateReadingListPage；Dao.markPagesForOffline仅enqueue下载服务，不manualSync；新增/移动成员和重命名等真实远端变更才manualSync。Root明确批准按此来源定向修复。
- Library每次已提交本地更新仍保留原UI通知；新增独立readingListsChanged回调，仅9种真正列表/成员操作发通知，前后数据相同的noop不通知。Runtime只用该独立回调安排ReadingLists同步。本地离线、下载意图、设置、历史和内部sync ack不再偷偷重试；手动刷新及真实用户修改的自动同步保留，没有全局禁重试。
- `readinglists-local-notifications-regression-20261217-v2`：401后真实4.01秒观察offline/设置/历史/下载偏好，仍仅1请求且setupPending保持；手动刷新完成、真正新列表和新成员各自真实2秒自动同步正例通过。另4项通知原子性/noop/storage failure、原180core、5项project-origin检查全PASS。纯host，无Native验收提升。
- `readinglists-notification-download-regression-20261217-v1`：Agent11、SaveSheet生命周期4及原download/worker生命周期全部PASS，验证本地通知拆分未破坏已有下载管线。旧冻v3三轮Native下载/移除/cold通过保留，不撤回无关证据；新源尚未Native。
- 已新建未编译候选：project-origin v2（104运行文件100同主源，仅4配置例外），article-agent v5（104中102同，仅profile/transport），`project-origin-and-backoff-source-preparation-20261217-v2`逐文件SHA同时绑定已通过的Runtime/Library修复与NaN Agent源。之前未build的project-origin v1/agent v4保留为前修复准备记录；旧v3不回写。无SDK/HARM/Android/服务队列。


### 阅读器核心渲染仍待真实验收（不可由缓存/文本证明代替）

后续必须逐项验证真正offline Web图片naturalWidth/decoded（PNG/JPEG等二进制）、CSS computedStyle、MathJax实际使用。43系统下载与缓存文件SHA、冷离线Web Find正文1/1，只证明各自行为，不折算这些渲染通过。当前ArrayBuffer→WebResourceResponse.setResponseData源路径需继续核实际SDK版本支持；保留全部原候选和报告，不转Text伪造图片、不用假decode、不裁数学/图片正文范围。Root明确先source/driver前检，不排SDK/设备。

- `web-response-arraybuffer-source-review-20261217-v1`：本机Huawei SDK24及OpenHarmony SDK23的component/web.d.ts均明确setResponseData(string|number|Resource|ArrayBuffer)，ArrayBuffer为原始二进制、since11；since23是crossplatform附注。当前Wiki compile24/compatible23，非旧Object签名猜测。官方同义说明：[WebResourceResponse](https://developer.huawei.com/consumer/en/doc/doccenter-references/api/arkts-basic-components-web-webresourceresponse)。只证明接口支持依据，不证明图片decode/CSS/MathJax，三项仍待Native。WP已共享同SDK结论并准备独立RCP私图natural1×1验证。


### 2026-12-17 05:50 两件修复候选完整短HAP已冻结；Reader observer只源/host

- `readinglists-project-origin-build-20261217-v1`：origin v2短HAP PASS，RAM4385MiB、CPU2/mask4，实际24次Node768/Java512观测；5249126B，SHA `6c37c9fd812b8498cc103ec31d12d52ca8bccf2d0e5726b6044c19fa198d73f2`。
- `article-agent-product-build-20261217-v4`：Agent v5短HAP PASS，RAM4520MiB、相同资源限制，实际24次Node观测；5248838B，SHA `f2aa75e18089f132cb477540598ec13fae1228ec0ff02328f5f0eaa907ce6ee3`。两件SDK退出/资源匹配/147编译输入SHA绑定和冻结均通过，未安装、不计Native，SDK锁已释放。两件各含本地通知定向修复；旧v3不变。
- `reader-render-observer-preparation-20261217-v1`：原APK38854内无打包JS/CSS/HTML；golden为captured官方Wikimedia mobile MathJax 4.1.3，实际1702534B/SHA97704496…51a；PNG实际192×192。不是APK内置math资源。
- `reader-render-observer-source-20261217-v1`：仅新主源加入默认false的只读诊断；真实onPageEnd采样0/250/1000/3000/10000ms，前后document generation+screen guard，私有有界JSONL，实际resource边界记录ArrayBuffer/byteLength/mime。只读JS不调用typeset/typesetPromise/image.decode、不写DOM/发onload、不把missing变ready。exact脚本host只读fixtures与missing状态检查通过，原180core PASS。ArkTS编译与真实渲染仍pending；刚冻结origin v2/Agent v5未回写observer。两件HAP再次SHA验证一致。
- 当前无Wiki设备/SDK/service等待器；维护由Root统一控制，等待明确Native窗口。图片naturalWidth/decoder、CSS computedStyle和真实MathJax生成结构仍为三个独立阅读器验收待办，缓存SHA/Find不能折算。38与14×4正式计数不变。


- 后续受控同步司机 `harmony_readinglist_project_origins.py` 已仅prepare/py_compile并重新核对origin v2全部147编译输入，证据 `readinglist-project-origin-native-preparation-20261217-v1`。计划真实UI登录与en Ada/en Paris/fr Paris保存→同一真实cookie/CSRF验证服务的三精确project/title回读→本地设置真实4秒不触remote-sync→冷启动保留语言身份。密码UI dump脱敏；完整PM预存保护、安装前标记、独立卸包absence、reverse/service/temp收尾，尚未运行。
- 未来Reader渲染候选 `_sources/wikipedia-article-agent-20261217-v6` 仅源准备：107运行文件104同主源，仅profile/HTTP transport/只读observer配置三差异，未build/install。preparation-v1因审计误拼ProductProfile.ts文件名失败保留；v2核实际ProductProfileConfig.ts后PASS，不是产品失败。
- `reader-render-driver-preparation-20261217-v1`：可选--render-probe仅向真实HTTP文章输入增加PNG img和MathML mfrac，继续真实官方MathJax4.1.3/原192px PNG，无stub JS/手动typeset/假onload；默认原2初始root不变，新专项3初始root但最终仍43真实资源。新driver在全网503+真实冷PID后、Find前要求新鲜私有DOM证据同时满足ArrayBuffer/准确binary byteLength、complete/natural192×192及非零布局、CSS实际rgb(18,52,86)、真实MathJax SVG mfrac/glyph非零。仅语法/源准备，HTTP/Core preflight和新ArkTS/native均未跑，不能上调渲染待办。


### 2026-12-17 显式列表同步意图与失败pending分离（新主源/host）

- `download-worker-sync-boundary-diagnostic-20261217-v1` 保存实际DownloadWorker.run旧源诊断FAIL：没有新请求的失败pending状态，1042下载恢复仍调用sync一次，1041一次；模拟平台边界，未触发真实OS callback。另Runtime.pendingBackgroundWork/BackgroundWork把enabled直接当立即恢复，会让下载退避被同步状态压成now。旧Native43图/共享/inflight证据未覆盖该缺口，不撤无关通过。
- `readinglist-sync-demand-android-source-20261217-v1` 精确base/final源：登录明确manualSyncWithForce；BaseActivity仅首次已登录条件触发，ReadingListsFragment每次resume不manualSync；下载完成服务不manualSync；Adapter真正请求OneTimeWorkRequest/REPLACE，finally重试早于IN_PROGRESS清除而被拦截。未把现1041当新验证的Android PeriodicWorkRequest。
- 经Root明确指示，新主源在Library真实用户列表/成员变化同一原子写中持久requestSequence，真正网络attempt前claim attemptSequence；失败数据保留，但不凭enabled/data pending再造1042。旧claim不会抹去后到新用户请求；cold保留已消费状态，不猜自动回滚。显式登录仅检查服务器、enable才setup，手动刷新仍直接attempt；load/resume只调度已有明确请求。1042只明确demand/下载，1041保留独立机会。Worker rearm只会看到未claim的新请求。
- `readinglist-sync-demand-regression-20261217-v1` 首198项197通过，旧lease-busy测试仍断言includeSync=false而失败已保留；新政策允许includeSync但仅显式demand，修正该测试边界后v2 198/198 PASS。actual Runtime/Library/ReadingListSync真实host timer401后4019ms本地离线/设置/历史/偏好不多一次请求，手动恢复、真实2秒新列表与成员正例PASS。新增atomic失败写/并发claim/冷请求/账号generation保护4项。
- `readinglist-sync-demand-source-20261217-v1`：实际worker controller新源无demand1042=0、1041=1、有demand1042=1，仍host platform模型、非OS投递。AndroidX WorkManager2.11.2进程死亡/claim恢复依赖源码未核，保留明确缺口，不自动unclaim。全部新源未HAP/Native；旧冻origin v2/Agent v5及v3不动。

### origin v2 首原生轮真实服务失败与收尾

`readinglist-project-origin-native-20261217-v1` /82971真实登录HTTP502，gateway三次真实upstream ConnectionRefusedError，失败165.812秒、RAM3538；没有通过身份/设置断言。核18765/53561均无listener且原PID15476/14452均缺席，原因尚不明，不能当公网429跳过。own包卸载与full inventory独立absence、52216→4216映射absence、gateway进程/listener4216、UI临时dump及安装HAP缺席均true，HARM锁释放。新司机已加安装前真实上游siteinfo/login-token检查及显式HTTP错误即时失败，gateway health不能代替真实服务预检。正在按原vendor/PHP/cache/profile仅恢复自有服务，DB/LocalSettings及其他服务不动；未健康不装下一轮。


- `mediawiki-persistent-service-recovery-20261217-v1` 正常恢复PASS：只启动本项目原vendor/PHP/cache的backend14232:53561与facade13188:18765，旧两PID不存在/两端口缺席已先核；hidden独立stdout/stderr。四真实HTTP、原summary/mobile-html两SHA逐字一致、真实POST登录/cookie/userinfo/logout全过，LocalSettings SHA前后不变，未手改数据库或配置、未停其他服务。当前两服务为 ongoing migration retained，不是本轮临时服务待卸。
- fresh origin v2第二轮73237已沿SDK冻结→设备锁开始；06:09:10真实上游siteinfo+login-token双200通过才安装，06:09:17 fresh UI。仍只当前一轮，不触新demand源码/旧冻包，明确只验证项目身份与前台本地设置，不称全同步策略已对齐。等待实际结果及finally。


- `readinglist-project-origin-native-20261217-v2` /73237实际登录通过、en Ada/en Paris UI保存通过，但fr落到Hybrid lexical UI而无普通search-save-fr-Paris，等待deadline后364.563秒FAIL，三身份readback/4秒/冷身份未运行。06:15:14全部own包PM absence、52216→42408 reverse、gateway进程/listener、UI临时dump、安装HAP均缺席，HARM释放。不能把部分登录/保存冒作专项通过。
- source定位为真实激活缺口：MediaWiki originOverride覆盖所有语言；旧Runtime/UI却默认hybridEnabled=true且硬编码remoteEnabled=true/lexicalsemantic，fr直接走公共Hybrid叶绕过本地MediaWiki。冻结final Prefs默认false、showHybridSearch默认false，需remote-config+非control AB组；final支持en/pt/fr/el而迁移旧helper仅fr/el。后续修源/真实偏好与版本门控；不改旧FAIL，不靠selector绕过后冒称Search完成。
- `readinglist-workmanager-process-death-review-20261217-v1`：实际冻结final38854 APK内work-runtime/ktx META-INF版本2.11.2；精确原缓存AAR和classes.jar SHA绑定，只读javap128MiB。ForceStopRunnable.cleanUp明确getRunningWork→ENQUEUED→markScheduled(-1)；WorkerWrapper Result.Success→SUCCEEDED，Wiki401最终Result.success。仅依赖字节码核，不是新OS投递证据。
- 据此新主源补attemptInProgress区分中断与正常401：claim写true，正常返回/401 finally按owner+account generation+claimed sequence写false，旧完成不能清新attempt；下一独占queue lease owner打开库时才恢复true的中断claim，新用户request已存在则合并不清。OS stop保留unfinished；纯data pending/已完成401绝不恢复。`readinglist-sync-demand-interruption-regression-20261217-v1`200/200 host PASS，actual Runtime401后4002ms本地负例与并发真新请求2035ms正例均PASS。`readinglist-sync-interruption-source-20261217-v1`归档新源，未build/native，OS重新投递仍待。此前source-only origin3/Agent7和render-v6为较早两序列准备，保留不冒称含该后续修复；当前冻origin2/Agent5不动。


### Search激活缺口修复及下批完整源码冻结（未HAP/Native）

- `hybrid-search-source-review-20261217-v1` 核base/final：Prefs Hybrid默认false、SearchResultsFragment showHybridSearch默认false，只有语义入口点击置true；remote config真实开关与持久AB非control组共同门控；两版支持en/pt/fr/el，RemoteConfigRefreshTask每6小时成功刷新。主源新建完整原JSON持久缓存，异步真实feed/configuration刷新不阻塞startup，失败/stale保留旧值；未声明整个RemoteConfig所有consumer和analytics已完成。
- 持久AB组按原Kotlin Random(Long) XorWow/nextInt(Int.MAX_VALUE).mod(3)，原2.3.21与2.4.0 JVM真实类10个公开seed向量逐字一致，128MiB低优先级单CPU host验证；首次Popen参数错误未起进程的失败记oracle-build-attempt-v1.json。未伪时钟/未Native/未将cohort强设active。
- UI偏好默认false并冷恢复原真实选择，opt-in只保存偏好；实际点击新的semantic入口才切Hybrid，返回标准不关偏好。task04词法叶通过所选WikiSite origin，semantic公共URI保持；没有server按平台分流或数据改写。`remote-hybrid-policy-host-20261217-v1`7/7 PASS，含从真实Index.search提取的方法、真实Runtime factory；此前6+180core=186 PASS。包装器在Node exit0及UTF8证据已写后打印checkmark遭cp1252异常，独立note保留，不误记测试失败/重跑。
- `next-full-source-freeze-20261217-v1`：下一两件仅源码冻结，zero SDK/device队列。优先 `_sources/wikipedia-readinglists-project-origin-20261217-v4` / `org.wikipedia.harmony.integration.projectorigin20261217v4`，109运行文件105同主源、4配置例外；入口harmony_readinglist_project_origins.py，真实预检后身份/前台本地4秒/cold。其次 `_sources/wikipedia-article-agent-20261217-v8` / `org.wikipedia.harmony.integration.articleagent20261217v6`，109中106同主源、profile/transport/只读observer3例外；入口harmony_article_agent_graph.py --render-probe，先HTTP/Core preflight后真43图/冷PNG192/CSS/MathJax。每件source-freeze.json绑定所有输入SHA，包含demand+中断claim+Search修复；200项同步核心文件与Runtime关键方法逐字同通过源。原准备/冻包全部保留，ArkTS/Native/真实OS投递仍pending。
- driver报告已改为动态actualInitialRootCount；render模式真实3根，不再写“two roots=true”；旧2根模式兼容旧字段。无生产源码再改，无正式14×4/38成绩提升。


### 2026-12-17 两件新完整HAP PASS，SDK窗口交回

- origin-v4 `readinglists-project-origin-build-20261217-v2`：RAM5953MiB，42.828s，mask4，实际28次Node768/Java512观测、资源匹配/退出true；HAP5304933B，SHA `1f1da9ab2297147c406ac0a472edd1837026871820242197095b01eed2792aed`。
- Agent-v8 `article-agent-product-build-20261217-v5`：RAM5862MiB，40.844s，mask4，26次Node观测、资源匹配/退出true；HAP5304675B，SHA `14899e67f5abcdaad04a971c2dc9c301b98783fe7ff0e1820bedfc02e782eaa5`。两件各151冻结输入前后SHA及152编译输入均通过，已在同一SDK锁内冻结HAP/receipt/source-freeze/integration-binding；未安装，SDK明确release给Root→WP→Element批建。新源ArkTS编译已过，Native仍pending。
- `article-agent-render-http-core-preflight-20261217-v1` PASS：可选render模式真3初始根最终43，HTTP文章含真实PNG img/MathML mfrac，无observer/typeset stub；actual Core解析与全资源SHA通过，cold阶段资源及文章API/HTML真实503，服务process/listener均清理。不是图片decode/CSS/公式渲染证据。
- `readinglist-native-local-event-preparation-20261217-v1` 仅准备可选后续Native401专项；默认即将origin4轮不变。可选external setup401仅在真实cookie/CSRF验证之后一次返回，不改MediaWiki/账号数据、不按平台分流；5项synthetic host fault约束与默认9项account合同PASS。v1测试误以重复setup=200而失败保留，v2以原默认合同409精确对照通过。计划真实UI设置/实际阅读历史在401后4秒不重试、手动恢复、真实新列表自动同步并记录实际HTTP延迟；未执行/不声称offline flag transition。所有候选与设备状态不改。

### 2026-12-17 07:04 origin-v4 三身份与前台本地通知原生 PASS；冷 UI 独立补证据待跑

- `readinglist-project-origin-native-20261217-v3` /34598退出0，384.469秒，RAM5924MiB，同冻结HAP `1f1da9ab…92aed`。真实UI登录、en Ada/en Paris/fr Paris保存后，同一认证HTTP服务精确回读en=http://localhost、fr=http://localhost:81三身份；同标题两语言保持独立。真实本地设置观察4.000秒，ReadingLists请求5→5，没有偷偷重试。
- own包卸载与full BM独立absence、52216→58894映射、gateway进程/listener、UI临时dump及安装HAP全部缺席；锁已交回Root，未保留Wiki设备/SDK等待器。
- 原报告 `coldRestoresDistinctLanguageMemberships=true` 的实际证据只包括force-stop/start命令及持久Library读回，**没有证明旧PID缺席、新PID归属或fresh cold Saved UI**。原报告保留，不能据此宣布完整冷UI通过。
- 新独立 `harmony_readinglist_cold_ui.py` 已准备/py_compile：外部另一设备夹具经真实账号cookie/CSRF HTTP准备4成员/3复合文章，由真实客户端同步落盘；之后服务503、确认旧PID缺席、新PID归属、fresh Saved All三行及成员ID保持。无客户端文件/偏好注入，不冒称重跑原UI创建身份全链，未安装/运行。
- `readinglist-cold-fixture-preflight-20261217-v1` host PASS：真实MediaWiki登录及验证、独立读回4成员/3文章、自己的准备session logout通过；ReadingLists网络gate 401→503→401。临时网关process/listener独立缺席，未接触设备。只验证新夹具/故障边界，不算cold Native。

### 2026-12-17 ReadingLists remote kill 与显式 teardown 意图修复（新主源，冻包不变）

- `remote-config-reading-sync-kill-diagnostic-20261217-v1` 保留实际缺口：cached disableReadingListSync=true仍产生user1/token1/REST2。冻结Android Adapter在账户/token/REST之前直接Result.success，新主源Runtime与Worker均先消费明确request、正常结束，不以data pending或enabled再造1042；下载队列仍执行。v2实际Runtime诊断零RPC PASS。
- 本地关闭同步现在原子持久enabled=false/setup=false/teardownPending=true及新请求；kill skip保留远端ID/本地数据/删除意图。真正attempt才按原Adapter清remote IDs并调用teardown，成功仅清pending，保留本地列表/成员/cursor/旧tombstones。401刷新认证一次后仍待手动或周期机会，不自动恢复；用户重新Enable可明确取消旧teardown，generation/claim防旧完成清新状态。
- `readinglist-remote-kill-real-http-host-20261217-v2` PASS：actual Runtime/Library/Core与真实loopback HTTP，kill零HTTP、claim正常结束；policy重新开放后2254ms无自发重试，手动请求真实HTTP成功；真实新列表2061ms自动同步。teardown401后本地离线/历史2263ms无重试，手动teardown真实成功且本地数据保留。共19请求、自己的listener关闭及absence通过；backend是显式synthetic外部服务，不是Native认证账户证据。
- `readinglist-kill-policy-regression-20261217-v2` **212/212 host PASS**：180core、6 demand、4本地通知、7后台策略、3实际worker生命周期、7Search策略、5kill/teardown；当前完整运行源逐文件SHA归档。单Node128MiB/CPU3 BelowNormal，同进程串行12.469秒、进程缺席。v1因Node测试隔离spawn EPERM未执行，失败证据保留；v2不改测试断言。没有OS callback、HAP或Native验收提升。
- 上述kill/teardown为origin-v4/Agent-v8冻结之后的新canonical源，**两已建HAP未回写，也不声称已包含此修复**。当前Element原生窗口期间Wiki仅source/host，无SDK/设备队列。全阅读器PNG/CSS/MathJax实际渲染、独立cold/401及14×4仍待；38历史不改。

- `readinglist-kill-policy-regression-20261217-v3` 后续 **213/213 PASS**，仅新增同一账号重新Enable与在途teardown迟到回执竞争用例：旧generation不能清新setup/demand或新用户数据；源码未再改，5.750秒/Node进程缺席。
- `task04-cafe-gateway-host-20261217-v1` 真实HTTP+actual Core parser PASS：默认网关与真实MediaWiki JSON一致；显式 `--cafe-variant-metadata` 仅补Cafe.varianttitles.en=Café，API title/pageid/revision与Tea页面一致，Core仍key=en:Cafe/display=Café。选项默认关闭，配置与夹具源SHA绑定；两个临时gateway的process/listener、Node128进程均缺席。此为批准的外部metadata Mock，不改原站数据/Room/原APK，不计双端实际搜索通过。
- 原版Android通用司机新增真实上游siteinfo/login-token安装前检查；仅网关health不再够用。未运行的独立排序司机已准备旧PID缺席、新PID与实际包一致的冷进程取证，独立XML缺席收尾；可选Cafe metadata配置不影响现有默认轮。仅py_compile/源准备，未安装任何包。

### Saved 显示标题的真实源差异与新主源修复（未HAP/Native）

- Cafe前检继续揭示源差异：原final ReadingListPage.accentInvariantTitle来自fromHtml(displayTitle)，Saved搜索/名称排序与PageRow标签使用显示标题；Sheet使用PageTitle.displayText。迁移旧源却使用API title，并在pageInfo漏Service原有inprop=varianttitles|displaytitle。
- `readinglist-display-title-regression-20261217-v1` 保存 **213通过/3真实失败**：请求无inprop、sheet显示Z_api而不是Álpha、Saved排序按API而非显示标题。新canonical补原metadata参数，并统一Saved/Sheet显示标签、去重音搜索和名称排序的displayTitle输入；成员复合key、control ID、导航和持久API title不变。旧origin4/Agent8冻包未回写。
- `readinglist-display-title-regression-20261217-v2` **216/216 PASS**，6.031秒/单Node128/CPU3 BelowNormal/进程缺席。新增路径覆盖metadata→实际redirect resolver→Library保存，sheet显示、冷Library元数据保留、display搜索/排序、跨列表去重与无成员变更。仍为host，不是原生UI或正式14×4通过。
- `readinglist-display-title-source-review-20261217-v1` 原final五源SHA与精确片段归档：ReadingListPage、ReadingListsViewModel、SaveArticleSheetViewModel、Service、MwQueryPage。原MwQueryPage当前语言variant→API title的fallback保持；未自行把displaytitle字段设为新优先级。现有htmlText仅覆盖常见HTML/实体，不冒称已等价Android全部fromHtml实体/空白输入。新源ArkTS与Native待后续候选，设备/SDK窗口仍由Root统筹。

### 退出账户/重新登录的同步生命周期与下一源码候选（未HAP/Native）

- `readinglist-logout-source-review-20261217-v1` 绑定base/final各4原源：LogoutPreference确认后关sync/清lastSyncTime；WikipediaApp从远端请求invokeOnCompletion清本地账号/cookie/通知，包含网络失败；Adapter本地未登录直接Success；LoginActivity置enabled并清两删除ID偏好后manual force。不能用旧迁移测试“失败保留会话”替代冻结产品语义。
- 新canonical补原确认弹窗；确认后原子关sync/清cursor、signedOut标记与generation，保留本地文章、远端ID及独立teardown待办。未登录状态不产生ReadingLists RPC或1042恢复自旋，下载队列仍运行；旧回执不能写新状态。API远端退出失败仍清本地session，安全存储自身清理失败继续抛出；重新真实登录恢复eligibility并按原清两删除ID偏好。没有新账号/凭据注入。
- `readinglist-logout-regression-20261217-v1` 保存3处缺口；v2保存218/219及旧core相反预期失败。按两冻结源纠正该旧预期后，v3 **220/220 PASS**（7.484秒/单Node128/CPU3/进程缺席），包含实际Worker签出后跳过RPC但运行下载、Library冷状态与迟到回执、远端失败和本地清除失败分支。实际确认/取消UI、Asset清除失败Native、双端退出重登仍待，未提升整域验收。
- `_sources/wikipedia-readinglists-project-origin-20261217-v5` 已source-only冻结：109运行文件105同主源、4声明配置例外，7项integration输入验证；逐文件匹配刚过220项的全部生产源。`readinglist-policy-source-freeze-20261217-v1` PASS，freeze SHA `fd06e48bdf06670d8f03a24ff913d9831282362bb00731d85fec001b5a2253d3`。包含kill/teardown、display标题、logout/login，未HAP/安装，不占SDK/设备队列；旧origin4/Agent8保持。下一仍优先旧Agent8真实渲染与origin4独立cold/401，Root统一排程。

- `readinglist-logout-regression-20261217-v4` 后续 **221/221 PASS**（10.469s/ownedProcessAbsent），仅新增actual Runtime.logout编排：API退出前已关本地账号资格，之后manual/enable两路signed-out零RPC/不新建timer，通知缓存清理完成；生产源与origin5冻结逐字一致。
- `readinglist-cold-fixture-preflight-20261217-v2` PASS：新增默认关闭的API网络gate（仅自有account-v1网关），真实siteinfo 200→503→200，ReadingLists401→503→401及真实认证4成员/3文章仍通过，3.063s、own进程/listener缺席。用于后续真实退出请求网络失败专项，未改18765/DB/配置，未Native。API fault启用时只记录userinfo匿名布尔/是否有cookie头，绝不记录cookie/token值。
- `article-agent-http429-platform-source-review-20261217-v1` 保留公开平台研究边界：本机SDK仅描述后台retry；公开OpenHarmony6.0及master下载代码把429等非408客户端错误归ProtocolError，不能只改retry=true冒称修复。公开分支尚未commit固定/未绑定实际HARM二进制，不算OS投递证明；45秒请求、90秒退避和此前自然OS失败均保留，生产代码/冻包未改。

### origin-v5 新完整HAP已编译、冻结并交回窗口（未安装）

Root明确短SDK窗口后，`readinglists-project-origin-build-20261217-v3` 首次因受限执行打不开工作区外原共享锁PermissionError，0.156s、零Node、进程缺席；失败记录保留。未换锁/绕锁，v4经批准提权访问同原锁后成功。

`readinglists-project-origin-build-20261217-v4` **PASS**：RAM9007MiB、35.719s、CPU2/mask4、实际22次Node768/Java512观测、资源匹配与构建进程缺席。`frozen/freeze.json` 在同SDK锁内核验151全部source-freeze输入及152编译回执输入、所有观测自有候选进程缺席后复制实物：**5323908B，SHA `68d66bae4e5840cae139de95f06aa223f0180a02d8b6174a7022acf3ce90a916`**。bundle projectorigin20261217v5；HAP/receipt/source-freeze/integration-binding均归档。新kill/teardown/display/logout源已ArkTS编译，但实际Native仍待；没有安装/设备锁，SDK已明确release给Root恢复窗口。Agent8未重建，原冻结Reader渲染仍优先，历史38不变。

### 2026-12-17 07:46 完整生产文章图与冷离线 PNG/CSS/真实MathJax 原生整轮 PASS

`article-agent-render-native-20261217-v1` /26180退出0，**148.641秒**，安装前RAM5575MiB；同冻Agent8 HAP `14899e67…eaa5`，151源预检逐字一致，真实UIAbility前台07:44:01.499/PID3946，首60秒独占冷稳窗口，未重建/改生产时钟或45秒请求时限。

- 真实搜索保存后 **0.547秒 HOME**，3个初始根有持久真实tid；后台动态完整43资源实际系统completed、原生文件全SHA一致，writer lease释放。此前43缓存/Find证据仍保留，此轮新增实际渲染，不能混为此前已验证。
- 真新冷PID **4241**，文章网络与资源均受控503。实际Web私有只读JSON显示PNG complete=true、natural **192×192**、非零布局；真实resourceResponse边界ArrayBuffer=true且byteLength等于原PNG；`.offlineAgent` computed color **rgb(18, 52, 86)**。实际MathJax **4.1.3**、startup document、mathItems=1、SVG container的mfrac/glyph/非零布局全满足。观察器没有调用typeset、改DOM、伪造onload或调用image.decode。
- 真实冷Web Find正文 **1/1**、无资源重下、native临时文件退役通过。卸包前保留9行真实reader observer与UIAbility/agent/lease事件；失败分支同样会先保留观测，未因最终PASS删除任何旧失败。
- own包卸载/full BM独立absence、52716→26100映射、UI dump显式ABSENT、自有服务进程/listener、安装临时HAP全部缺席。07:46:20收尾后HARM已明确交回Root，零Wiki设备/SDK/临时服务等待器，RAM5146MiB。

这是受控真实HTTP资源与完整生产队列的Native专项：明确补上本fixture PNG intrinsic dimensions、CSS生效、真实MathJax分式使用三个此前待办。**不等于JPEG/全部图像解码、所有动态字体都被使用、全部公式/PCS场景、真实90秒429后台恢复、自然WorkScheduler或全客户端/14×4验收**。最新origin5的同步/退出新策略仍待各自Native，38历史不改。

- `readinglist-cold-fixture-preflight-20261217-v3` PASS（3.328s）：同真实认证fixture、API200→503→200与ReadingLists401→503→401，加上实际上游永久账号/匿名userinfo的布尔观测验证；不记录cookie/token值，自有gateway进程/listener缺席。`readinglist-lifecycle-native-preparation-20261217-v1` 将默认独立cold司机与可选origin5退出专项分别绑定两已冻HAP/源码，语法及artifact SHA均验证，无安装/设备/SDK。
- 可选 `--verify-logout-lifecycle` 只供新origin5：实际取消、确认+API失败、真实4秒无ReadingLists请求、新PID签出Saved保留、恢复API后的实际匿名userinfo、真实重登同步，再主cold503流程。未执行，不能据source/host声称UI退出/重登通过；默认origin4补cold路径保持外部另一设备fixture范围，不冒称重跑原UI创建链。
- JPEG下一专项仅source准备：复用原Android `android-image-share-v3` 已通过的公开Ada gallery实际JPEG，SHA `e6bed21fa9337a80b5aadceb0ece7098cc46cdee34b11e80e80c4029d258ec7e`、344575B、1280×1657，非新造JS/假decode。可选 `--jpeg-render-probe` 沿同冻Agent8，不需重建；默认43图不变，新模式4根→44，要求新增JPEG实际ArrayBuffer/准确bytes与冷DOM complete/natural尺寸/非零布局，同时保持PNG/CSS/MathJax/冷Find/原45秒条件。仅改外部fixture/司机，尚未host preflight/Native，不抢Elementbase或WP窗口。

- Element明确其actual fresh+60已过后，串行 `article-agent-render-http-core-preflight-20261217-v2` 与 `article-agent-jpeg-http-core-preflight-20261217-v1` 均PASS：Node128/单CPU BelowNormal，前者原3根→43，后者4根→44，actual MediaWiki/Offline/Core全资源SHA与真实HTTP503边界验证；两个own服务process/listener全缺席。host不执行Web，JPEG实际渲染仍未验证。
- `article-agent-jpeg-native-preparation-20261217-v1` PASS只准备：逐字比较旧/新默认document完全一致，原43资源URL/SHA全一致，新模式只增加已绑定JPEG的一个资源；Agent8全部151冻结输入与已通过Native所用HAP SHA再次一致。未重建/安装、无设备/SDK队列，后续仍先独立cold/origin5生命周期，不把旧PNG通过折算JPEG。

### Legacy 阅读列表显示名分支的后续 canonical 修复（origin5冻包保持）

- `readinglist-legacy-display-source-review-20261217-v1` 继续绑定base/final ReadingList.sort、ReadingListPage、BehaviorsUtil、Fragment源。两个角色旧列表也按displayTitle去HTML/重音搜索和名称排序。NamedList实际调用全局searchListsAndPages，且onQueryChange.trim；**没有**把它改为当前列表内搜索，mode2/3旧页面的时间方向同样保留。
- `readinglist-legacy-display-regression-20261217-v1` 保存221/222及旧API名排序失败。仅canonical Library旧列表name sort/global search与旧搜索结果标签改用已有articleDisplayTitle，control ID/API identity/跨列表去重与持久成员均保持，v2 **222/222 PASS**（17.953s/Node128单CPU/进程缺席）。这里仍只覆盖常见HTML/实体与所列重音输入，不声称所有Unicode casefold/fromHtml矩阵。
- 这项发生在origin5 HAP冻结后，**68d66b产物/候选不回写，不把它冒称已包含本修复**。新canonical与该冻包另有这项legacy差异，未新建HAP/设备队列；origin5后续退出/冷生命周期仍按其152实际编译源验收。当前无Wiki活跃测试包/临时服务，依Root顺序等待WP与Element收尾。

### origin5 退出专项首轮 FAIL 与司机修正（整轮未提升）

`readinglist-logout-lifecycle-native-20261217-v1` /44983，337.656s、安装前RAM3497MiB，08:14:53结束 **FAIL**。同冻68d66b，实际取消保留账号/成员、确认时真实API503仍清本地session、4.000秒无ReadingLists RPC、新PID签出Saved保留、恢复API后真实userinfo anonymous=true且requestCookiePresent=false、真实重登与4成员同步均已通过。

失败在最后一次冷启动取证：旧选择器仅找pid!=18550，若新foreground尚未append，已有journal `[18262,18550]` 会先选历史18262，随后/proc归属断言失败；最终cold缺少完整证据，不能把上述阶段提升整轮PASS。旧报告/失败UI保留；失败UI仍含本Wiki bundle，不把此诊断当App崩溃结论。

own包full BM独立absence、52216→13273映射、UI ABSENT、gateway进程/listener与临时HAP均缺席，HARM明确交Root短构建/Native，未遗留测试包。

`readinglist-cold-event-selection-host-20261217-v1` 5项回归PASS，直接以失败轮真实历史重现旧选择器竞争，再以显式modelled shell/new-event验证：历史/旧时间/其他bundle/旧PID仍live均拒绝，仅本次restart后未见过且live的目标新PID可接受。无Native/生产代码修改。

司机三处冷启动统一补journal集合+native时间界限+live PID/旧PID缺席，卸包前额外保存ability events。新一轮传入08:30:21真实维护截止，08:28:51后不再发新UI操作，预留90秒只做独立清理；不改产品时钟或任何功能断言。

`readinglist-logout-lifecycle-native-20261217-v2` /73318已实际fresh **08:18:38.531/PID21122**，首60秒到08:19:39，仍同HAP/152编译输入，**当前未结束**，包为本轮新安装unfinished，不能提前清除或算通过。预计08:24–08:25全清后依剩余窗口再安排独立cold/kill，不能跨08:30:21硬边界。此轮没有Android安装。

### 远端kill真实Native路径准备（不伪造6小时时间）

原base/final RecurringTask仅在run成功后写lastRun；配置503抛出前不更新，下一次真实冷加载自然仍到期。新增默认关闭的自有网关policy选项先503，真实同步正remoteIds后才由外部恢复配置为kill=true；不写客户端缓存/偏好、不force刷新、不改时钟。`readinglist-policy-gateway-preflight-20261217-v1` 纯Python真实HTTP503→200、body SHA、四原源与当前RemoteConfiguration.ts/冻origin5逐字绑定通过，1.5s且服务process/listener缺席。

`--verify-remote-kill` 已prepare/py_compile：真实冷自然取配置并核persisted raw SHA，带正remoteIds实际Sync/Delete零userinfo/token/REST，4秒观察及第二次冷保留teardown与IDs/cursor、成功cache时间不变、外部服务状态SHA不变。独立于logout/defaultcold，不将小配置夹具称完整vendor配置，尚未Native；当前先完成上述v2，不抢设备或重编。

### 2026-12-17 08:24 origin5 真实退出/冷签出/重登与断网冷Saved整轮 PASS

`readinglist-logout-lifecycle-native-20261217-v2` /73318退出0，**363.453秒**，安装前RAM3435MiB，同冻结HAP68d66b/152编译源；08:24:31.443收尾，未触维护前90秒清理保留线。

- 真实账号HTTP同步4成员/3复合文章后，实际Cancel保留账号资格/成员；Confirm时真实API503仍清本地会话和同步资格，**4.000秒**没有ReadingLists请求。
- 签出后真新PID、fresh Saved仍有3去重行/4成员，恢复API后服务端真实userinfo **anonymous=true/requestCookiePresent=false**，不是只看登录表单。随后实际UI重新登录、真实服务同步恢复同4成员。
- 最后ReadingLists真实503再冷：**21382→22536**，旧proc缺席、本次新journal事件/live新PID属于目标bundle、fresh cold Saved3行及4成员/remote IDs逐一不变。复现竞争的首轮FAIL完整保留，不修改旧报告。
- own包uninstalled/full BM独立absence、52216→52974映射、UI dump显式ABSENT、gateway进程/listener、临时HAP均缺席；Android本轮无安装。HARM已明确交Element最小logout，Wiki零设备/SDK/临时服务/进程，RAM3227MiB。

这是**origin5独立外部另一设备fixture→真实客户端同步**的完整生命周期专项；不冒称重跑原origin4 UI创建身份链。origin4独立cold补证据、origin5 remote kill模式、JPEG44资源Native、完整HTML/Unicode输入、14×4及全域/版本验收继续待，不混成全客户端或38历史成绩。新canonical后续legacy display修复也未由此HAP覆盖。依Root新安排本窗不再起新Wiki设备轮，维护08:30:21前保留交接预算。

### 2026-12-17 08:30 原base/final下载429与真正重新触发范围核对

`saved-download-retry-source-review-20261217-v1/v2` 均为**source-only审计**，未设备/SDK/Node/JVM执行、未修改生产或冻候选。v2分别SHA绑定两版11个完整原源与直接相关cache/download测试，30项静态断言通过；v1保留，v2额外收紧用户强制保存的实际guard，不把简单重复enqueue写成必然恢复。

两版SavedPageSyncService单pass返回Result.success，CONNECTED OneTimeWork为2秒initial delay/REPLACE，无本worker Result.retry、Retry-After解析或固定90秒429自动恢复。reqSaveFiles里的isRetryable只是向外重抛；429经原UnsuccessfulResponseInterceptor成为HttpStatusException，原offline/timeout/network判断不把它当transient，外层可能STATUS_SAVED而失败资源没有进入successful-only offline cache。这是原版源推导的容错/完整性缺陷，不是原版设备429已执行，也不把Harmony改为伪ready。

真实offline→online、DAO增删移动/离线意图、ReadingListSyncAdapter finally清IN_PROGRESS后、通知resume都会enqueue，但**不会自行把STATUS_SAVED行重新改为待下载**。原DAO forcedSave也受`offline不同或!forcedSave`保护；已经offline=true再相同forced=true不重排，真实移除下载→下载的用户意图变化才能走该重置路径。原cache测试只有header eligibility，download设置UI测试覆盖开关；所列测试没有429/Retry-After用例，未执行，不泛化为全仓不存在。

下一受控429专项调整为原源对齐的实际用户Retry/移除再下载、缺失资源不ready与全SHA/冷渲染；网络/DAO/sync-finally分别观察实际enqueue机会、传输和完成，不能混称固定90秒或自然OS投递成功。已有控制429/natural FAIL完整保留，公网429可跳边界不覆盖loopback429。Agent8实际PNG/CSS/MathJax PASS与新logout PASS均不撤回，14×4/38/全量状态不改。

审计解释：`audits/wikipedia_full_migration_20261210/saved-download-retry-source-review-20261217-v2/interpretation.md`。当前Wiki无设备/SDK/临时服务队列，两冻HAP不动，依Root等待双端普通Chats与后续窗口；origin4独立cold、origin5 kill与JPEG仍待各自Native。

- 下一受控429司机已**仅prepare**：`article-agent-controlled429-user-retry-preparation-20261217-v1/preparation.json`，同Agent8 HAP14899e与152 receipt源逐字验证、没有重建/安装/启动HTTP。新增显式`--render-probe --controlled-429-user-retry`只让动态依赖nested CSS真实HTTP429，外部恢复前持续拒绝；要求实际持久缺失且非ready→真实Downloads Retry UI→HOME正常系统下载43资源及全SHA→原冷PNG/CSS/MathJax/Find。默认43/JPEG/旧模式不启此故障；原45秒生产时限不变，报告明确AfterActualUserRetry，不把第一次前台前已完成的旧字段误写true。两个司机py_compile通过，HTTP preflight及Native均NOT_RUN，不能据此通过429或自然OS。

- Root允许pure Python小HTTP并发后，`article-agent-controlled429-http-preflight-20261217-v1` **PASS2.656秒**：独占动态端口，nested CSS连续两次真实HTTP429，外部仅恢复fixture响应后200且原CSS准确SHA/字节数；3根/43资源仍不变，own服务进程/listener均缺席。不执行客户端/SDK/设备/Retry UI，不能提升Native/用户恢复结果。源核还确认现冻Core Retry不会绕过queue-wide nextDownloadAt冷却；后续真实UI轮按原真实cooldown等待，不清私有deadline、不改时钟，也不把这个迁移额外策略当原Android90秒契约。

- 429准备v2明确收紧**前台用户恢复**边界：真正Retry后保持前台经过原剩余cooldown，43资源全SHA完成后才HOME/lease释放/断网冷渲染。若Retry后立即HOME，仍处纯cooldown会把本专项额外变成未闭合的自然OS redelivery，并非原版固定时限契约；因此不把这条路径悄悄捆成用户恢复前置。`article-agent-controlled429-user-retry-preparation-20261217-v2`保留v1并绑定新driver SHA，py_compile过；生产/冻包/冷却deadline不改，Native仍NOT_RUN，纯后台cooldown恢复/自然OS旧FAIL继续单列。

### 2026-12-17 08:42 真实系统联网变化接线缺口与canonical修复

继续按原ConnectionStateMonitor重触发源核查发现：此前Runtime只传事件处理，未提供平台probe，core默认isInternetAvailable恒true/无registerNetworkListener；全ets只有enable，故旧组件host不能当真实系统联网回调已接通。旧冻结origin5/Agent8及其既有Native证据不回写，真实系统网络恢复Native此前仍未完成。

canonical新增ConnectivityProbe：实际connection.createNetConnection()无specifier订阅默认网络、真实netAvailable/netLost，初始化与每分钟探测用hasDefaultNetSync+getDefaultNetSync/getNetCapabilitiesSync的NET_CAPABILITY_INTERNET（不是仅有网络就判可上网）。现有GET_NETWORK_INFO权限已具备，无新权限。core接受真实异步注册promise，注册失败后可在后续enable重试；旧失败listener的迟到事件不能冒作新监听事件。

Runtime联网恢复等待真实ready，前台begin/endOperation保护内reconcileOffline并offline.start；签入的恢复触发不会重开ReadingLists认证pending。后台UI进程已交回worker lease时不会写队列或假装OS投递；后台系统网络约束/自然投递仍另列未闭合。首次enable离线与真实联网边沿、重复事件、异步注册失败重试、旧回调拒绝、原生探测无INTERNET能力、实际Runtime ready/前台操作drain/后台零队列写入/失败释放操作均有实际源host覆盖。

`connectivity-production-regression-20261217-v1`232/232 PASS9.437s保留；进一步对齐原INTERNET能力而非仅hasDefaultNet后，v2 **233/233 PASS9.313s**。两轮Node128单CPU3 BelowNormal、完整源SHA快照、owned进程缺席；均hostOnly/nativeClientPassed=false。尚未构建HAP或运行真实网络切换，不能称系统Native已通过；该新canonical连同此前legacy display修复需后续新候选，不挤Root当前WP优先SDK批。

SDK精确声明来自本地`D:/Envs/Huawei/Sdk/default/openharmony/ets/api/@ohos.net.connection.d.ts`：createNetConnection120、getDefaultNetSync196、getNetCapabilitiesSync368、hasDefaultNetSync520、netAvailable1293/netLost1373/register1441、networkCap1847/INTERNET1964。无specifier关注默认网络同时核对[官方网络连接文档](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-references/js-apis-net-connection/) 。平台回调的真实投递仍须Native，不以host模拟代替。

- 后续source-only `origin6`已准备冻结：`_sources/wikipedia-readinglists-project-origin-20261217-v6`、独立bundle `org.wikipedia.harmony.integration.projectorigin20261217v6`。`readinglist-network-source-freeze-20261217-v1` PASS，110 runtime/106与canonical逐字相同、4个显式runtime集成差异/全部7集成输入验证，并绑定233项实际host通过。包含legacy display与新真实系统网络接线，保持同两原Android受控WikiSite字符串和gateway52216，原旧5/8产物不动。当前hapBuilt/applicationInstalled均false；未请求SDK锁或设备，只在后续Root窗口再构建，优先级不越过WP预取。

- 网络等待deadline后续定向修复：仅明确资源`waiting`走原真实retry，metadata用新增持久`waitingForNetwork`标记网络deferred；真实联网边沿只恢复该网络等待，不碰HTTP429/普通失败退避、用户excluded、旧未知分类持久状态，更不触ReadingLists认证pending。`connectivity-production-regression-20261217-v3` **247/247 PASS10.313s**，包含原saved_downloads全套与新增冷持久/网络唤醒/429负例，Node128单核/进程缺席。真实网络边沿与在途网络变化竞态仍需Native专项，不把host模拟当系统投递。

- `origin6`是保留的未构建中间source冻快照；后续拟构建项更新为 **origin7**：`_sources/wikipedia-readinglists-project-origin-20261217-v7` / `org.wikipedia.harmony.integration.projectorigin20261217v7`，`readinglist-network-source-freeze-20261217-v2` PASS/110 runtime、106 canonical逐字、4显式差异、7集成输入与247host绑定。该候选含legacy显示名/真实网络probe/明确等待恢复，hapBuilt=false/native pending，不修改旧5/8，不排SDK或设备。其网络路径Native仍待，不冒称原版下载完整对等。

### 2026-12-17 08:48 origin7 新网络恢复候选真实HAP PASS并冻结

Root在Element两版Conversation全批release后明确给独占SDK窗。`readinglists-network-origin-build-20261217-v1` /1404实际**PASS44.781秒**，RAM8480MiB、原SDK锁require_escalated、CPU2/mask4、28次真实Node768观测、Java512、单worker/daemon=false，resourceLimitsObservedMatch与ownedBuildProcessAbsent均true。新ConnectivityProbe与void|Promise注册接口实际ArkTS编译通过，不只是TypeScript转译。

同原SDK锁内`freeze_completed_policy_hap.py`逐字核152 source-freeze输入、153编译receipt源，保留独立产物/回执/源freeze/integration副本；HAP **fa6072052d8da314f1f6c26970b3326d7bf88cf13352cebb6f9ca0cf8a4c20f2**、5332398B，bundle `org.wikipedia.harmony.integration.projectorigin20261217v7`。观察到的本候选build进程亦全部缺席，Root已收到SDK release；没有安装、没有拿设备锁、没有恢复VM或启动HTTP服务。

origin7包含前述legacy display+真实默认网络/INTERNET probe与定向network-deferred唤醒，247host仍是host范围；**系统真实网络切换/kill/其他UI专项均待Native**。旧origin5/Agent8哈希与通过/失败全部保留，origin6未构建中间源freeze不覆盖7。当前Wiki无SDK/设备等待器，等Root恢复原VM后明确窗口，不以HAP通过提升14×4/38或全量。

### 2026-12-17 08:56 Saved选择菜单的后续canonical修复（冻7保持）

源核发现final All-articles ActionMode原有Add to another list、Save/Remove offline，迁移All-articles只有Delete；原Android语言司机还需Add picker含默认Saved及View进入默认列表，才能用真实范围删除建立fr:Paris仅Places的精确setup。`readinglist-saved-selection-source-review-20261217-v1`分别绑定base/final ReadingListsFragment、ReadingListFragment、AddToReadingListDialog、BehaviorsUtil、PageDao五源/关键行；不给原身份专项补盖完整canonical setup。

canonical新增All-articles `Add to another collection`，真实选择目标含默认Saved0、创建集合、Cancel结束选择不复制；Library新原子去重复制按language+API title保留所有原成员及显式下载排除，不移动原成员。原Dialog即便目标已存在也显示View，默认目标0不可按falsy丢弃；实际Index helper保留五秒View并可进入legacy默认列表。保留原requested数量在去重前与5000 cap比较、100总集合限制，cap拒绝结束picker/选择，不显示假成功View；无客户端私有状态注入。

`readinglist-saved-selection-regression-v1`252项PASS11.141s，补原cap拒绝dismiss分支后v2 **253/253 PASS10.953s**。新测试执行真实Library与抽取的实际Index方法，覆盖跨语言去重/原成员保持/default0 no-op无remote demand/下载排除/容量与持久失败原子性/View与拒绝结束选择。Node128单CPU、owned进程缺席，均hostOnly，UI渲染/默认列表范围删除Native仍待。

这是**origin7冻结/构建之后**的canonical Library/Index差异，fa6072旧包不回写/不冒称包含本菜单；未新建candidate或追加SDK。All-articles批量离线两个入口还需原WiFi→移动数据确认与forcedSave真正生产策略，不能只补按钮或临时关全局WiFi设置冒称完成。14×4/38/全量仍不提升。

### 2026-12-17 09:12 批量离线两入口与持久forced策略完整源码收口（318 host，Native仍待）

Root明确继续完整架构、不能临时关全局wifiOnly凑按钮。按两原源：off-WiFi且WiFi-only的用户下载先真实移动数据确认；Cancel零意图/任务变化，确认forcedSave=true；在WiFi时forcedSave取自动下载开关的反值。新增源链实际接通：

- Index选择离线/移除离线、Downloads metadata Retry/失败Retry/Update经真实确认方法；许可只传该次选中文章，不改全局WiFi偏好。选中逻辑文章去重，默认集合和语言身份仍保留。
- forcedSave持久于SavedDownloadIntent、OfflineJob，metadata与图扩展传同一标记；自动下载关闭时普通意图/资源队列不启动，明确forced意图可网络等待/冷恢复。旧未知字段不推测强制许可；用户exclude清许可，generation挡迟到metadata写回。
- 每次初始与动态CSS/MathJax/metadata扩边持久后，先从所有仍有效owner计算forced资源集合，再实际request.agent.create的ANY/WIFI。共享资源有forced owner才允许ANY；最后forced owner移除会真实remove旧ANY task，保留同file UUID意图，再按WIFI重登记新ID。已COMPLETED文件保留复用，不能把已完成缓存当待传输撤权删除。
- 1042只在仍有forced pending时ANY，1041继续原WiFi偏好；原真实cooldown/相对deadline不改。后台UI无lease不写资源队列，OS实际投递仍不以登记替代。

`saved-forced-download-regression-v1`保留247/253 FAIL（新增真实模块/方法的旧边界mock未更新）；v2保留315/317 FAIL（模型依赖和API题名空格/underscore输入定位）；v3 **316/317 FAIL**发现真实动态边首次登记漏owner policy、产生3次而非2次task；修为持久扩边后先同步policy，不放宽原断言，v4 **317/317 PASS23.937s**。后续增加force升级写盘失败原子性：失败回滚内存flag且不触任何native task/policy，v5 **318/318 PASS26.0s**。

全部Node128单CPU3 BelowNormal、owned进程缺席，新增实际生产Agent/Offline仅替换SDK与文件边界的模型，以及真实Runtime/Index方法、metadata冷持久、Cancel负例、ANY撤权同UUID新WIFI ID、动态ANY、完成文件不重下、自动开关负例和forced后台计划。**这些是host模型，不是Native、不是自然OS，更不代表14×4或全量。** 先前真实Agent8/退出/共享/冷渲染证据与所有FAIL完整保留。

中间source-only origin8/Agent9绑定317，保留不构建（原子性补例后不回写freeze）。最终source-only一次冻结为 **origin9** `_sources/wikipedia-readinglists-project-origin-20261217-v9`（bundle…projectorigin20261217v9，110/106/4）与 **Agent10** `_sources/wikipedia-article-agent-20261217-v10`（bundle…articleagent20261217v10，110/107/3，仅52716 transport及只读reader observer差异）。证据`saved-forced-origin-source-freeze-v2`与`saved-forced-agent-source-freeze-v2`均绑定318实际host全部生产源SHA；hapBuilt/applicationInstalled/native=false。

当前无Wiki SDK/设备/服务队列，两VM由Root维护暂停、原8.28 APK在其重编窗口。旧origin7 HAPfa6072、origin5 HAP68d66b、Agent8 HAP14899e均保持可测；新两候选等待Root下一明确SDK批，后续用真实UI确认/原生网络配置+字节传输/冷恢复/共享撤权验收，绝不提前把318登记为真实全量通过。
