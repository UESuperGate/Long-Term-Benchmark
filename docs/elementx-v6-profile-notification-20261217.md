# Element X v6：真实 SDK 设置、配对与消息完整回归

日期：2026-12-17。范围是精确 final 版本的独立产品回归，不是完整客户端或已接纳任务验收。`fullClientParity`、`completeTaskPass`、`agentResult` 均保持 `false`。

## 本轮结果

[`final-product-profile-qr-timeline-device-v2/report.json`](../audits/elementx_modern_20261216/final-product-profile-qr-timeline-device-v2/report.json) 为 `passed=true`，runner 52756 退出 0。05:53:51 开始；安装前可用内存 4787 MiB。报告有 67 次真实用户输入动作，全部 `performed=true`，247 条布局摘要观察。布局原文、授权参数、口令和恢复密钥留在私有夹具或受保护存储中，公开报告只保留状态及摘要。

报告 SHA-256：`03a5d5f1a8ca5c47a0023530fdfd836b69418908686850b0de56a614fd6d16c6`。

本轮实际通过：

1. SDK OAuth 登录、独立后端身份核验、真实恢复密钥初始化。
2. QR 实验默认关闭时入口隐藏；真实 Developer options 开关启用；force-stop 后保持；关闭后入口隐藏；再次真实启用建立测试前置。
3. SDK 二进制 QR 渲染、独立正常权限 peer 从真实图片解码、真实配对会话/确认码/授权/Done。
4. 独立后端两设备身份、Ed25519 设备签名及交叉签名核验；peer 受保护会话冷恢复；SDK 拒绝 3 个非法 QR 输入且既有会话仍有效。
5. 真实加密房间及产品 Timeline 发送；后端仅保存 Megolm 密文；peer SDK 独立解密同一消息并回发；产品实际显示；force-stop 后恢复两条解密历史。
6. SDK 修改显示名后独立后端读回；独立后端修改资料后，owner token/连接绑定的 MSC4262 响应被 ACK；产品经真实 SDK 刷新得到新资料。
7. SDK 修改邀请通知规则，产品显示和独立 `/pushrules/` 读取一致；加密群组默认模式先改为仅提及、再改为全部消息，SDK 结果与后端 actions 一致。
8. 资料、邀请规则及默认通知模式 force-stop 冷恢复；再次恢复 Chats；SDK 经 TLS 撤销会话，独立 owner `whoami` 返回 401。

## 输入与冻结身份

| 项目 | 固定输入 |
|---|---|
| Android 来源 | 26.08.2，`3ea75416287ed2ba9ef741f86cbd470943014a4e` |
| Matrix SDK 来源 | 26.08.19，`136d7cd7df1b08e9cf0dd1047a7ee6ec673b21f6` |
| 实际架构/设备 | OHOS x86_64，`127.0.0.1:15555` |
| 产品候选 | `work/elementx-modern-product-final-profile-20261217-v6` |
| 产品包名 | `io.element.x.harmony.modern.productfinal` |
| 产品 HAP SHA-256 | `f4f11be9d52a0f747500cfea7ea2df6e74761582ce487fc9da5105dff1c9041f` |
| 产品桥源码 SHA-256 | `3003d1de8fc8bc6834935f2a49aa232d15c5530fa5150098688c6f18559b242c` |
| 正常权限 peer 候选 | `work/elementx-modern-external-peer-final-20261217-v4` |
| peer 包名 | `io.element.x.harmony.modern.externalpeer` |
| peer HAP SHA-256 | `ffde229c2302aa0ffd16af5caf24a6b3865c69db96417eec25dd2fb3bca59a42` |

原生准备记录为 [`final-product-profile-sync-native-prepare-v6`](../audits/elementx_modern_20261216/final-product-profile-sync-native-prepare-v6/report.json)，receipt `a9650ac56b95710963a3b393825bbe625adced782ed4ac40fc04e240c27f81b7`。实际 HAP 构建记录为 [`final-product-profile-sync-arkts-v5`](../audits/elementx_modern_20261216/final-product-profile-sync-arkts-v5/report.json)，4499 MiB、CPU 2、Node 配置 768 MiB、Java 配置 512 MiB、单任务，58 个源文件。配置限额不等同于进程 RSS 测量。

执行轮归档了自身 `build-receipt.json`、`source-snapshot/`、`subject.hap`，以及独立 peer 冻结包和实际执行的 QR/peer/Timeline/Profile 驱动源码。未来成员域源码不在此 HAP 中，不能归入本轮。

## HAP 内真实 ELF 绑定

[`final-profile-notification-args-candidate-native-runtime-v1`](../audits/elementx_modern_20261216/final-profile-notification-args-candidate-native-runtime-v1/report.json) 检查实际 ZIP 成员，对各自原输入逐项核验全部 ALLOC section、程序头、动态符号与字符串一致。不是只记录打包前未 strip 的输入 SHA。

| 产品实际 HAP 成员 | 实际 SHA-256 | 实际字节数 | 打包输入 SHA-256 |
|---|---|---:|---|
| `libmatrix_sdk_ffi.so` | `310660f12bba7e0ebdb86413f077de3361c5d1d37a835d92a9aa1cb8b14e1df6` | 125333416 | `9bc51de300bed65346cefb412136dba8be86caf02180b2b1b6f89a740e89629d` |
| `libmatrixclient.so` | `a3addec3443e461c179ac846a3275211d35e355d15b7b3b0a1b078459e05048a` | 1130752 | `4bb318019004a0d7a7255225d72891b0fa355ac99f2c64f063855773ff791d02` |

[`final-profile-notification-executed-native-runtime-v1`](../audits/elementx_modern_20261216/final-profile-notification-executed-native-runtime-v1/report.json) 将本轮报告和实际执行 HAP 分别绑定到上述产品证明及 peer 自身证明。peer 桥仍是其自身 `a1cacddee9ef6a96965d23ae4504a7fa530988862abef8a11d78fa8f86901f51`，没有用新产品桥替代。`directInstalledAppCodeRead=false`，不声称直接读取了设备安装目录代码。

## 真实后端和允许的外部运输边界

房间、资料、推送规则、设备、密文和注销状态来自保留原数据库的真实 Dendrite v0.15.2，后端 `127.0.0.1:18769`，PostgreSQL `18768`。Dendrite 二进制摘要为 `91a40ca694860e9cb2a4a8efc7d1561b00cf14e24edb551c6275866217c34a16`。

受控外部 OIDC/rendezvous 与真实后端适配器在 `18886`，TLS 撤销入口为 `18887`；图片运输仅在本轮 `18889` 传递实际公开 QR 的 opaque 数据。协议、会话、PKCE、数字确认、秘密导出与密码学仍由真实 SDK 执行，不由夹具给客户端写入成功状态。

执行轮归档加载中的四个夹具源码及 startup 摘要，并在安装前检查加载版本与当前输入一致：

- gateway：`80ed468969d8293edb769b05ec19ea411f6e873bacb7827971374db5b38a030d`
- Native room adapter：`df9955b977cea00a58df890a775824461651cea2426743486b3f3293cf5e36a5`
- Native base adapter：`8003bf1ae5416955f25f343e0eac03d499cf7965a604d37c853e180399f24113`
- Native profiles adapter：`c4ec136d41edb7c94e67e129aeb5328351dc8670d7d9a8b0989af7df273e422c`

Matrix/同步入口仍是受控 loopback HTTP，整体 `tlsTransportClaim=false`；只对实际 TLS 撤销路径记录成功。资料响应 ACK 是运输观察，不冒称 SDK ProfileListener 回调。没有新增自定义 status/call 资料字段证明。

## 失败、修复与清理

前一轮 [`final-product-profile-qr-timeline-device-v1`](../audits/elementx_modern_20261216/final-product-profile-qr-timeline-device-v1/report.json) 仍为 FAIL。历史 ArkTS wrapper 传数字 `0/1`，当时 modern NAPI 分支要求 boolean，调用在进入 SDK 前被拒绝。真实只读数据库诊断确认旧邀请规则仍为 `true`；没有修改后端来使测试通过。

本轮修复为严格数字 `0/1` 解码，拒绝其他数值及类型；保留同一个 SDK NotificationSettings 实例并按生命周期 clone/close；Settings 展示实际错误，驱动遇到错误立即失败。生产参数分支 22 项宿主检查和旧真实失败布局回放各自留档；它们不替代本轮真实 SDK/后端/冷恢复证据。

本轮两个包安装前均不存在；正常 finally 后分别重新枚举，`absenceVerified=true`、`peerAbsenceVerified=true`。临时账户停用、图片运输停止，且仅本轮新建的 `18886/18887/18889` Reverse 映射已精确删除并重新列举核验。原有包、原有数据、其他项目映射均保留。本轮没有安装 Android 包。

## 未包含的验收

真实相机成功输入、原版 Android 完整浏览器流程及原版 Developer options 实际 UI 前置、34 例四向任务、ARM 真机、成员/权限新模块及其他保留客户端域，均不能由本轮自动判定通过。原版 QR 默认关闭已经用于本轮 SUT 前置验证，但 `experimentalFeatureGateParityClaim=false` 仍保留。历史 38 任务成绩、任务绑定与主计划状态没有修改。
