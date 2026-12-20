# 10 个任务 real-ui 补齐与双平台校准

日期：2026-12-09。执行环境：当前 Windows 主机，Android API37（emulator-5554）和 ArkTS API23（127.0.0.1:10178）。

10/10 个任务完成，40/40 组 base/final 校准完成。共 131 个 canonical 用例、524 次用例观察：final 262/262 通过，base 262/262 按预期语义失败，not_scored 为 0。

| 任务 | Android base / final | ArkTS base / final | 证据 |
|---|---:|---:|---|
| signal-android/01_media_keyboard | 0/13 · 13/13 | 0/13 · 13/13 | [校准记录](signal-01-calibration.json) |
| signal-android/02_sticker_management | 0/13 · 13/13 | 0/13 · 13/13 | [校准记录](signal-02-calibration.json) |
| signal-android/03_media_editor | 0/13 · 13/13 | 0/13 · 13/13 | [校准记录](signal-03-calibration.json) |
| signal-android/06_numberless_registration | 0/13 · 13/13 | 0/13 · 13/13 | [校准记录](signal-06-calibration.json) |
| signal-android/07_voice_note_waveforms | 0/13 · 13/13 | 0/13 · 13/13 | [校准记录](signal-07-calibration.json) |
| wordpress-android/01_pages_list | 0/13 · 13/13 | 0/13 · 13/13 | [校准记录](wordpress-01-calibration.json) |
| wordpress-android/02_unified_support | 0/13 · 13/13 | 0/13 · 13/13 | [校准记录](wordpress-02-calibration.json) |
| wordpress-android/03_site_picker | 0/13 · 13/13 | 0/13 · 13/13 | [校准记录](wordpress-03-calibration.json) |
| wordpress-android/04_new_stats | 0/13 · 13/13 | 0/13 · 13/13 | [校准记录](wordpress-04-calibration.json) |
| wikipedia-android/09_notification_experiment | 0/14 · 14/14 | 0/14 · 14/14 | [校准记录](wikipedia-09-calibration.json) |

用户操作通过挂载页面上的控件和真实系统触摸、键盘或拖动输入触发。服务响应、时钟、生命周期和后台转码继续使用任务约定的可控外部依赖。base 的语义失败属于预期对照结果。

本轮同时补齐 Windows 构建与设备运行支持，修复 WordPress 03/04 和 Signal 06 的固定结果表，恢复其 ArkTS 有效状态。Signal 03/06 的缺失用例和页面交互已覆盖；历史 agent 结果的有效性不因本轮校准而改变。

最终检查：任务目录校验通过；固定结果表审计通过；84 个证据文件的哈希及压缩包完整性通过；95 个上游源文件与来源清单逐字节一致；canonical、上游不可变源码和 agent 结果没有 Git 内容变更。界面输入、审计和嵌套字段评分的 8 项回归测试通过，另对 8 组既有 ArkTS 原始观察进行了离线重新评分。

Windows 检出的 CRLF 已恢复为清单要求的 LF 原始字节。Signal 01/02 的四组 Android 校准在恢复后重新构建和执行；旧尝试仍保留在 `eval_runs/real_ui_remaining10_20261209/`。

**agent_result 未启动。** 本轮没有运行模型 agent、no-change agent control 或更新历史 agent 输出。各任务 `manifest.json` 和 `execution.json` 的当前状态明确记录为校准完成、agent 延后。

机器可读汇总：[completion.json](completion.json)；任务进度：[progress.json](progress.json)；评分回归：[scorer-regression.json](scorer-regression.json)；测试日志：[checks/](checks/)。各任务目录保留对应的四组报告与原始证据。

后续仅重跑校准时，入口 `scripts/run_multi_project_eval.py` 必须显式使用 `--phase calibration`，并用重复的 `--task` 限定范围。当前 Windows 环境使用 JDK 17 构建 Signal/Wikipedia、JDK 21 构建 WordPress、Gradle 8.14.3，以及本机 Android/DevEco SDK。agent 阶段留待后续单独启动。
