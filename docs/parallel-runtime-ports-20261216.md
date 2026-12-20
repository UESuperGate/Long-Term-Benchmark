# 四路迁移的测试服务端口

这些是保留给已冻结客户端或当前回归的主机端口。某一时刻没有监听，不代表可以分配给另一个项目。不得使用任务预期结果决定服务响应。

| 主机端口 | 所属项目与用途 | 规则 |
| --- | --- | --- |
| 18773 | Signal 既有默认外部服务入口 | 保留旧配置；不凭当前空闲挪用 |
| 18783 | Signal 鸿蒙受控 HTTP 消息/附件服务 | 与 Android TLS 服务共享同轮外部状态，端口分别保留 |
| 18784 | Signal Android 受控 TLS 注册/消息/附件服务 | 新原版 BuildConfig 与 Native SDK 都必须绑定这里；不与鸿蒙 HTTP 复用同一监听 |
| 18788 | WordPress 鸿蒙 Cloud/Insights 冻结服务 | 专属保留，Matrix 已迁出；旧冻结 WP 包不因此改端口 |
| 18766 | WordPress 本机数据库持久服务 | configure/install_wordpress_service 使用；保持共享服务，不因单轮结束停止或挪用 |
| 18767 | WordPress 私有站点 PHP/XML-RPC/REST/域名受控路由持久入口 | 多个既有冻结包依赖；不更换端口、不随单轮停止，凭据保持私有 |
| 18775 | WordPress 既有 Jetpack 外部子集夹具 | wordpress_jetpack_mock.py 默认端口，保留历史配置；不当作完整 Jetpack/真实云产品支持 |
| 18779 | WordPress Android Cloud/Insights 及原版域名受控 overlay | 与鸿蒙端口分离；WP 单 runner 防同路夹具冲突，归 WP 路维护 |
| 18787 | Element X 既有 HTTP 空账户子集服务 | 不当作真实房间完整支持 |
| 18768 | Element X 真实 Matrix 服务的 PostgreSQL 后端 | Dendrite/旧 Sliding Sync 依赖；不为单轮测试停止或清数据 |
| 18769 | Element X 真实 Dendrite Client-Server 后端 | 各版本真实账号、房间、密钥与密文共享底座，保留已有数据 |
| 18770 | Element X 旧版 SDK 的 Sliding Sync 代理 | 保留旧冻结配置；不是现代 NativeSSS 服务 |
| 18785 | Element X 早期独立 opaque rendezvous 运输夹具 | 保留旧配置；当前 OAuth gateway 的 rendezvous 路由使用其各自 gateway 端口 |
| 18786 | Element X 既有 verified-HTTPS OAuth/QR gateway | 稳定本轮根证书与旧设备证据绑定，不为新 HTTP 轮重启或再生成证书 |
| 18886 | Element X 新真实房间/密文增量 HTTP 服务 | 代替冲突的旧 18788；后续产品 UI 从输入绑定新地址 |
| 18887 | Element X 真实 OAuth HTTPS revocation 端点 | 与 18886 同轮真实状态共享；独占监听、SDK显式夹具根证书，验证链和主机名；不代表 HTTP issuer 全链 TLS |
| 18889 | Element X 外部真实 SDK peer 私有 PNG 运输 | 每轮 opaque 随机路径、独占监听；仅运输真实产品截图，不替代 SDK 解码/会话/密码学或 SUT 相机证明 |
| 18765 | Wikipedia 真实 MediaWiki 持久服务入口 | 继续保留既有共享服务，不为单轮结束停止 |
| 53561 | Wikipedia 内部 PHP FastCGI 后端 | 既有服务依赖，不当作可分配端口 |
| 18772 | Wikipedia 旧 ReadingLists 外部 Mock 入口 | 多个已冻结 ReadingLists/task04 候选绑定，保留旧源与失败证据；最高 mock_pass，不替代完整真实 Saved |
| 18792 | Wikipedia 手动鉴权恢复 ReadingLists 外部 Mock 入口 | 冻结 resume-v1…v5 与 Android 手动401/duplicate/404观察依赖；不能改为自动鉴权恢复 |
| 1880 | Wikipedia 既有真实资源字节的 HTTP-only 退避夹具 | resource-fault-v2/v3 冻结候选依赖，旧轮已结束；不能因当前无监听挪给其他项目 |
| 39371 | Wikipedia 旧受控自然后台轮（已结束） | 17484于23:58完成mock_fail/卸包absence/9768进程absence；保留冻结地址，不挪作其他服务 |
| 48289 | Wikipedia 首轮调度恢复自然回归（已结束） | 59177于23:19完成mock_fail/卸包absence/7608进程absence；保留冻结地址，不挪作其他服务 |
| 11086 | Wikipedia 周期首次延后后的第二轮自然回归（已结束） | 85189于23:59完成mock_fail/卸包absence/2492进程absence/自有reverse absence；保留冻结地址 |
| 51007 | Wikipedia request.agent 独立SDK组件设备端口 | v2正常40资源native已PASS并卸包/absence，设备51007曾映射本轮独占host32359，mapping/process/listener均已清理；冻结候选保留绑定。只验证SDK托管传输，不等同产品离线队列 |
| 52216 | Wikipedia task04 语言矩阵辅助入口 | live预检通过后已停止且process/listener absence；未来轮独占复用。其余HTTP/POST/cookie透明转真实18765，sitematrix匿名转真实公开完整374语言矩阵；captured fallback需明确mock，不改共享PHP/DB/客户端状态 |

这不是所有服务端口的完整清单。各路新增固定端口前同时检查本表、冻结配置和当前监听，并把分配写回本表。临时端口也要记录实际实例、代码摘要及所属轮次。设备侧的 adb reverse / hdc rport 是另外一层映射，应逐条确认并只清理本轮创建的映射。

Windows 服务使用独占监听，不能以 SO_REUSEADDR 允许重复占用。启动后用自己的健康检查核对服务身份及实际加载源码摘要；已有服务冲突时立即失败，不能继续等待另一个服务的业务响应。

2026-12-16 的 Matrix/WP 18788 冲突已纠正。旧失败和已冻结证据保留，并注明当时环境边界；未来 Matrix 使用 18886。Signal 早期现代 JNI 的 18783 仅为未构建准备副本，后续新候选改用 18784，旧准备记录不覆盖。

Wikipedia 补录：历史 resource-fault-v1 曾准备 HTTP 18768，但服务绑定失败、没有有效原生验收，不重启该准备候选；18768 按上表归 Matrix PostgreSQL，未来资源夹具准备已改为必须显式传入健康服务的实际端口。39371 属旧自然轮17484（预计23:58:36收尾），48289 属新修复轮59177（预计23:19:32收尾）；两服务均为独立 PID/创建时刻/脚本/cwd/轮次绑定，未结束不得停或复用，时间为2026-12-16本地时间。设备侧 English Wiki 的 tcp:80→18765 与拟用匿名 French 的 tcp:81→18765 是另一层映射，81尚无新APK实机验收；不得将设备端口写成新的主机监听或接管原有映射。

Wikipedia 新account-v1 gateway仍采用每轮exclusive port=0，client固定device80/81或52216不变；本轮主机54685（readinglists-account-http-contract-20261217-v1）与54863（v2）均已结束、process/listener absence=true，保留为已归档端口不复用。后续实例实际host端口、account/dispatch源SHA、契约开关与清理均写本轮service.json/report.json；account-v1只在显式开启时替代ReadingLists REST，普通Wiki/API仍转真实18765，默认none不启用该Mock。

| 52716 | Wikipedia 正式文章request.agent完整客户端新候选设备端HTTP boundary（articleagent20261217v1）；只映射到本轮独占动态host端口，不建常驻host52716监听；未开始轮不占用。 |

Wikipedia request.agent正常40组件轮的动态host32359已结束且process/listener absence，设备51007 reverse已移除；正式43资源生产轮使用设备52716→新exclusive port=0，每轮实际host/profile与卸包/absence独立归档，不复用任何活跃轮端口。
