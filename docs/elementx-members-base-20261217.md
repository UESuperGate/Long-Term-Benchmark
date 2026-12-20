# Element X base：成员阳性与注销失败

2026-12-17。[`base-product-members-device-v1/report.json`](../audits/elementx_modern_20261216/base-product-members-device-v1/report.json) 整体为 **FAIL**，runner 13561 退出1。07:50开始，约08:00正常收尾；4753 MiB起装，90次实际输入、316条布局摘要。报告 SHA-256：`f1ea818e50ad3ea1ec354f7459785e3b06286fbee152547609c791fd38c5a36f`。

## 固定输入

| 输入 | 值 |
|---|---|
| Android | 26.05.0 / `cc65a0f114fbfc5ef706527eeeceb6b105e5274d` |
| SDK | 26.05.6 / `d0cb6648ecd92023afdc10f6213e2bbc8077a169` |
| 候选 | `work/elementx-modern-product-base-members-20261217-v1` |
| 产品HAP | `22c5b05deb1a95c193005acb2479d9647515b347dc4e4614c62cb762be6284b5` |
| 实际SDK ELF | `a4066e7b5012359e32e776a567902abf7862bb38bae275e454c691ae0771eeae` / 118957512字节 |
| 实际桥 ELF | `eed8f4fdc6d21027ad5697538d8fee7dc2aaa245248e02ef0a23e7fa75cf506b` / 1159360字节 |
| 独立SDK peer | 原有正常权限final peer，HAP `ffde229c…` / 自身桥 `a1cacdde…` |

[`base-members-failed-round-native-runtime-v1`](../audits/elementx_modern_20261216/base-members-failed-round-native-runtime-v1/report.json) 已把实际执行两HAP各自绑定到ALLOC、程序头、动态符号及字符串等价证明。该报告的 `artifactIdentityVerified=true` 只证明身份，`deviceRoundPassed=false`、`sdkLogoutPassed=false` 保持失败。新Conversation/typing/unread源码不在本轮冻结HAP中。

## 已实际成立的前段行为

实际SDK OAuth与恢复初始化、默认QR隐藏/真实开关/冷恢复/关闭隐藏、真实SDK配对与签链/独立peer恢复/非法QR拒绝、双向Megolm密文和peer独立解密回发/产品冷历史均通过。

SDK资料写入与独立读取、SDK邀请通知开关及加密默认模式修改、独立后端规则、Profile/通知冷恢复均成立。base按原factory不请求Profiles扩展：`baseSdkProfilesExtensionAbsentFromAcknowledgedSync=true`，检查的是本owner token与连接的已ACK状态，不接受同用户final peer的扩展。`productNativeProfilesIncrementAcknowledgedPass=false` 是版本差异，不能改成final的增量ACK成功。

成员通过实际产品UI邀请、独立REST participant加入、真实SDK角色/power与独立房间状态比较、原生Cancel保持join、Remove变leave、Ban变ban且独立加入403、Unban变leave、重新邀请加入、生产5秒自动刷新和成员页冷恢复。没有按Refresh people。额外participant只代表本地owned REST身份。

## 注销失败的确切边界

已经实际点击Sign out。随后等待homeserver入口时，驱动立即读到产品 `client-error`，并非等待结束后忽略错误。独立whoami断言尚未执行，不能宣称观察到其返回200，也不能宣称SDK成功撤销。

[`base-members-signout-failure-diagnosis-v2`](../audits/elementx_modern_20261216/base-members-signout-failure-diagnosis-v2/report.json) 按本轮公开failure布局摘要选择唯一私有栈；client-error摘要为 `8f8872d667d2b6dcd5e904486c654f5480a3c206c194210d111ebf2f579516c6`。后续只读分类确认真实SDK OAuth报 `failed to revoke token`，授权服务返回 `server_error`。base/final精确Rust实现均撤销当前access token；错误来自实际撤销future，未改为本地成功。

[`base-members-logout-local-service-correlation-v2`](../audits/elementx_modern_20261216/base-members-logout-local-service-correlation-v2/report.json) 只读关联私有AS记录和Dendrite日志，公开只保留角色、状态及哈希。owner/peer各自access与refresh记录仍存在；23:59:23 UTC有同owner设备的POST /logout进入PerformDeviceDeletion。Dendrite源码该日志位于函数入口，**不代表事务已提交**。原始AS/后端HTTP状态与异常类没有归档，因此现有证据不能确定是后端非200/401，还是传输/解码异常映射为服务错误。

## 清理与后续观测

finally已卸载安装前不存在的产品和peer，分别枚举 `absenceVerified=true`、`peerAbsenceVerified=true`；主账户和额外成员账户均停用，密码清空，图片运输与本轮映射清理。主账户停用属于兜底清理，不能充当SDK注销成功。本轮没有安装Android包。

新独立撤销观测服务候选 `work/elementx-oauth-revocation-observed-service-20261217-v1` 只新增阶段、HTTP状态、异常类、owner/token哈希，无原文token。14项实际Handler新旧差分宿主检查通过：成功、后端错误、连接中断、状态消费失败和归属错误仍保持原协议结果，没有吞SDK/backend错误或造成功。

[`revocation-observed-service-maintenance-v1`](../audits/elementx_modern_20261216/revocation-observed-service-maintenance-v1/report.json) 正常切换了无活跃owner的专属18886/18887服务；SQLite所有表逐行摘要/计数和既有TLS文件前后完全一致，HTTP与严格证书校验的TLS metadata读取通过。新gateway `499ebf24…`、audit `5b17af4d…` **不是本轮运行的旧gateway `80ed4689…`**，不倒改本轮输入或失败结果。下一步先安排真实产品SDK最小冷恢复/注销定位轮，再按真实原因修复并独立复验长链。

## 新最小真实SDK冷owner注销轮

[`base-sdk-cold-signout-diagnostic-device-v1`](../audits/elementx_modern_20261216/base-sdk-cold-signout-diagnostic-device-v1/report.json) 于08:25:35左右实际开始，50165退出0，3215 MiB起装。复用同一22c5 HAP，只做真实OAuth、Asset冷owner恢复、注销前独立whoami200、实际产品UI SDK logout和注销后whoami401；没有driver HTTP logout，没有QR/成员流程。08:26:09.418进入finally清理，早于08:28:45硬截止；自身包独立缺席、账户停用和映射清理均成立，没有安装peer或Android包。

报告 SHA-256：`8696b1f345fd29b0d23cde164ca71fd08d25717f490e562a3f8f22d090fe647b`。

[`base-sdk-cold-signout-observation-binding-v1`](../audits/elementx_modern_20261216/base-sdk-cold-signout-observation-binding-v1/report.json) 绑定实际HAP的eed8/a406身份，并选择唯一实际SDK撤销操作的7个观测阶段。SDK提交token、独立签发owner token和AS所用后端token三个摘要相同；后端真实logout200、状态消费完成、AS完成200，无异常记录。该路径证明本次冷owner的真实SDK撤销成功，旧长链错误在此最小场景没有复现。

观测候选没有修改协议结果，因此不能声称修好了旧502、不能确定旧错误为暂态，也不能把旧长链前段与此次最小退出拼成整轮PASS。长链仍需独立复验。

本记录不升级完整客户端、原版对照、34例四向任务、真实相机、ARM真机或历史38项成绩。
