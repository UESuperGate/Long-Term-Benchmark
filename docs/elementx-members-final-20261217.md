# Element X final：成员管理与完整产品链实际回归

2026-12-17，约07:09至07:19。本轮只代表精确 final 候选的实际 Harmony 产品回归，`fullClientParity`、`completeTaskPass`、`agentResult` 仍为 `false`。base 候选尚未执行，不能借用本轮结果。

## 结果与输入

[`final-product-members-device-v2/report.json`](../audits/elementx_modern_20261216/final-product-members-device-v2/report.json) 为 PASS，runner 78980 退出0；安装前5256 MiB，90次实际用户输入动作全部执行，316条布局摘要。报告 SHA-256 为 `5a3dd1627b2a7bb8ea7fddc0f2d93a08c67bc88bc95678734d35f6ead45178e8`。

| 输入 | 固定值 |
|---|---|
| 原Android版本 | 26.08.2，`3ea75416287ed2ba9ef741f86cbd470943014a4e` |
| Matrix SDK | 26.08.19，`136d7cd7df1b08e9cf0dd1047a7ee6ec673b21f6` |
| 产品候选 | `work/elementx-modern-product-final-members-20261217-v1` |
| 产品包 | `io.element.x.harmony.modern.productfinal` |
| 产品HAP | `90004f8774ff7c64288673da85ddd296ccd100d721bc27c22d35f3525736c051` |
| 独立正常权限peer | `work/elementx-modern-external-peer-final-20261217-v4` |
| peer HAP | `ffde229c2302aa0ffd16af5caf24a6b3865c69db96417eec25dd2fb3bca59a42` |
| 实际成员驱动 | `d1e2dc81774da15ec4f4b7f0a2ab9b9f1def95156a2157430a0489beae7ae421` |
| 成员模块源 | `112a26536c1f22ae0bd62b08ebf090f1f51525fe8befa239fcf432dabb05670e` |

源冻结、构建和两个SDK分支细节见[两版候选记录](elementx-members-candidate-plan-20261217.md)。本轮没有修改冻结源，也没有把旧v6桥作为新成员代码的证明。

## 实际通过的成员行为

1. 产品UI真实邀请新建的本地owned participant；独立后端读取到invite，participant通过自身REST身份加入，后端成为join。
2. 产品People页通过实际SDK读取成员；角色和power与独立读取的真实房间版本、power levels比较。不是用合成Creator/Infinite样本代替真实房间预期。
3. 原生Remove确认框真实点击Cancel，独立后端仍为join；再次真实确认Remove，经SDK调用后为leave，People呈现Left。
4. 原生Ban确认后后端为ban、People呈现Banned；participant以自己身份实际重新加入得到403。
5. 原生Unban确认后后端为leave、People呈现Left；产品再次邀请，participant重新加入成功，People呈现Joined。
6. force-stop后真实冷恢复，重新进入People仍呈现真实成员和角色。

成员驱动没有点击Refresh people，观察生产已有的5秒自动刷新；SDK成员订阅和typed iterator实际运行。确认框必须匹配目标标题、唯一可用按钮且与背景People页隔离。额外participant仅使用独立REST身份，不冒充第三个原版应用或第三个SDK客户端。

## 同轮完整产品前置与收尾

本轮同时通过实际SDK OAuth和恢复密钥初始化；默认QR入口隐藏、真实Developer开关、冷恢复与关闭隐藏；真实SDK二进制QR渲染、独立peer解码、数字确认和秘密传递；独立两设备身份/Ed25519签链、peer Asset冷恢复及3个非法QR实际SDK拒绝。原120秒期限未延长，没有打开环境相机。

真实加密房间通过：后端只存Megolm密文，独立peer SDK解密产品消息并回发，产品呈现及冷恢复两条历史。资料写入/独立读取、owner token与连接绑定的MSC4262增量ACK、真实SDK邀请通知开关和两种加密默认通知模式、后端规则与冷恢复全部通过。最后冷进入Chats，SDK TLS撤销及独立whoami401成立。

受控OIDC/rendezvous/同步映射继续只承担外部运输和真实后端协议适配。房间、成员、权限、资料、通知规则、密文和撤销来自保留数据库的真实Dendrite；数字确认、会话和密码学由真实SDK执行。同步整体仍为loopback HTTP，`tlsTransportClaim=false`，仅撤销入口18887具有单独TLS证据。资料ACK不冒称SDK ProfileListener回调。

## 实际HAP内原生身份

[`final-members-executed-native-runtime-v1`](../audits/elementx_modern_20261216/final-members-executed-native-runtime-v1/report.json) 将本轮报告和实际执行HAP绑定到各自的ALLOC、程序头、dynsym/dynstr等价证明。

| 产品实际HAP成员 | 实际SHA-256 | 字节数 |
|---|---|---:|
| `libmatrix_sdk_ffi.so` | `310660f12bba7e0ebdb86413f077de3361c5d1d37a835d92a9aa1cb8b14e1df6` | 125333416 |
| `libmatrixclient.so` | `ef7f32a707377822e80d1c3088dfb0796d163cc2c0b287f1b659fd68a806340b` | 1165040 |

产品证明为[`final-members-candidate-native-runtime-v1`](../audits/elementx_modern_20261216/final-members-candidate-native-runtime-v1/report.json)，peer仍绑定自身旧桥 `a1cacddee9ef6a96965d23ae4504a7fa530988862abef8a11d78fa8f86901f51`，没有替换其身份。`directInstalledAppCodeRead=false`。

## 清理与保留失败

两个包安装前均不存在，finally卸载后分别重新枚举：`absenceVerified=true`、`peerAbsenceVerified=true`。主账户和额外成员账户均已停用，私有夹具中的密码清空；公开报告没有口令、授权完整query、恢复密钥或QR payload。本轮新建Reverse映射精确删除并重新列举，PNG运输停止。没有安装Android包，没有修改其他项目或预存包。

[`final-product-members-device-v1/launch-failure-report.json`](../audits/elementx_modern_20261216/final-product-members-device-v1/launch-failure-report.json) 保留首次主机权限失败：打不开共享锁目录，尚无租约、设备命令或安装，不虚写独立absence。其预置owned账户由随后唯一v2合法复用，保持到v2结束才停用，未提前破坏活跃轮。

## 仍待验证

base 26.05.6候选的同一完整产品轮、原Android成员角色对照、原Developer实验开关实际UI、真实隔离相机输入、34例四向关联任务、ARM真机及其余保留客户端域仍待执行。取消移除是本轮取消证据，不泛化为全部权限拒绝或所有moderation错误路径。历史失败、38项成绩与正式任务绑定保持原样。
