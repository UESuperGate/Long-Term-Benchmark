# Code review and repair, round 1

Code Context: holistic (no commit_id). Scenario document: `.hometrans/tcg/combined-SPEC.md`, crosswalk `.hometrans/tcg/index.json`. Captured pages: `.hometrans/ui_info/page_0001_LoginActivity`, `page_0002_LoginActivity`, `page_0003_HelpActivity` (screenshots, XML, measurements, index).

## Summary

| Stage | PASS | PARTIAL | FAIL | UNABLE TO VERIFY | Total |
|---|---:|---:|---:|---:|---:|
| Before repair | 45 | 16 | 2 | 0 | 63 |
| Interim after first fixes | 58 | 5 | 0 | 0 | 63 |
| Final controlled scope | 63 | 0 | 0 | 0 | 63 |

Verdicts cover the controlled local provider and ArkUI paths by static trace and compilation. External services and device visuals are separate gaps below. Thirteen scenario verdicts improved in the first fixes; the five interim partials were closed in the follow-up repair pass.

## Numbered scenario coverage

| # | Source and scenario | Before | Interim | Final | Traceable evidence / finding |
|---:|---|---|---|---|---|
| 1 | .hometrans/tcg/combined-SPEC.md:3 — 按状态浏览 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:252; entry/src/main/ets/pages/MigrationWorkspace.ets:280; entry/src/main/ets/core/StatefulMigrationProvider.ts:514 |
| 2 | .hometrans/tcg/combined-SPEC.md:13 — 按标题筛选 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:252; entry/src/main/ets/pages/MigrationWorkspace.ets:280; entry/src/main/ets/core/StatefulMigrationProvider.ts:514 |
| 3 | .hometrans/tcg/combined-SPEC.md:23 — 忽略过期搜索结果 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:252; entry/src/main/ets/pages/MigrationWorkspace.ets:280; entry/src/main/ets/core/StatefulMigrationProvider.ts:514 |
| 4 | .hometrans/tcg/combined-SPEC.md:33 — 加载下一页 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:252; entry/src/main/ets/pages/MigrationWorkspace.ets:280; entry/src/main/ets/core/StatefulMigrationProvider.ts:514 |
| 5 | .hometrans/tcg/combined-SPEC.md:43 — 发布草稿 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:252; entry/src/main/ets/pages/MigrationWorkspace.ets:280; entry/src/main/ets/core/StatefulMigrationProvider.ts:514 |
| 6 | .hometrans/tcg/combined-SPEC.md:53 — 提前发布定时页面 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:252; entry/src/main/ets/pages/MigrationWorkspace.ets:280; entry/src/main/ets/core/StatefulMigrationProvider.ts:514 |
| 7 | .hometrans/tcg/combined-SPEC.md:63 — 移至回收站 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:252; entry/src/main/ets/pages/MigrationWorkspace.ets:280; entry/src/main/ets/core/StatefulMigrationProvider.ts:514 |
| 8 | .hometrans/tcg/combined-SPEC.md:73 — 恢复页面 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:252; entry/src/main/ets/pages/MigrationWorkspace.ets:280; entry/src/main/ets/core/StatefulMigrationProvider.ts:514 |
| 9 | .hometrans/tcg/combined-SPEC.md:83 — 复制页面 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:252; entry/src/main/ets/pages/MigrationWorkspace.ets:280; entry/src/main/ets/core/StatefulMigrationProvider.ts:514 |
| 10 | .hometrans/tcg/combined-SPEC.md:93 — 同步失败后重试 | PARTIAL | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:252; entry/src/main/ets/pages/MigrationWorkspace.ets:280; entry/src/main/ets/core/StatefulMigrationProvider.ts:514; retryPages retains title filter |
| 11 | .hometrans/tcg/combined-SPEC.md:103 — 写入失败 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:252; entry/src/main/ets/pages/MigrationWorkspace.ets:280; entry/src/main/ets/core/StatefulMigrationProvider.ts:514 |
| 12 | .hometrans/tcg/combined-SPEC.md:113 — 冷启动恢复 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:252; entry/src/main/ets/pages/MigrationWorkspace.ets:280; entry/src/main/ets/core/StatefulMigrationProvider.ts:514 |
| 13 | .hometrans/tcg/combined-SPEC.md:123 — 限制无权操作 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:252; entry/src/main/ets/pages/MigrationWorkspace.ets:280; entry/src/main/ets/core/StatefulMigrationProvider.ts:514 |
| 14 | .hometrans/tcg/combined-SPEC.md:133 — 从帮助与设置进入统一支持 | FAIL | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:344; entry/src/main/ets/core/MigrationController.ts:392; entry/src/main/ets/pages/MigrationWorkspace.ets:326; Index:150 mounts only after initialization |
| 15 | .hometrans/tcg/combined-SPEC.md:141 — 按分类浏览常见问题 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:344; entry/src/main/ets/core/MigrationController.ts:392; entry/src/main/ets/pages/MigrationWorkspace.ets:326 |
| 16 | .hometrans/tcg/combined-SPEC.md:149 — 查看应用诊断日志 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:344; entry/src/main/ets/core/MigrationController.ts:392; entry/src/main/ets/pages/MigrationWorkspace.ets:326 |
| 17 | .hometrans/tcg/combined-SPEC.md:157 — 新建工单绑定当前站点 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:344; entry/src/main/ets/core/MigrationController.ts:392; entry/src/main/ets/pages/MigrationWorkspace.ets:326 |
| 18 | .hometrans/tcg/combined-SPEC.md:165 — 无站点或无工单能力时限制提交 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:344; entry/src/main/ets/core/MigrationController.ts:392; entry/src/main/ets/pages/MigrationWorkspace.ets:326 |
| 19 | .hometrans/tcg/combined-SPEC.md:173 — 用户明确同意附带诊断日志 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:344; entry/src/main/ets/core/MigrationController.ts:392; entry/src/main/ets/pages/MigrationWorkspace.ets:326 |
| 20 | .hometrans/tcg/combined-SPEC.md:181 — 空白问题内容阻止提交 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:344; entry/src/main/ets/core/MigrationController.ts:392; entry/src/main/ets/pages/MigrationWorkspace.ets:326 |
| 21 | .hometrans/tcg/combined-SPEC.md:189 — 有效工单成功提交 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:344; entry/src/main/ets/core/MigrationController.ts:392; entry/src/main/ets/pages/MigrationWorkspace.ets:326 |
| 22 | .hometrans/tcg/combined-SPEC.md:197 — 连续点击提交只创建一张工单 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:344; entry/src/main/ets/core/MigrationController.ts:392; entry/src/main/ets/pages/MigrationWorkspace.ets:326 |
| 23 | .hometrans/tcg/combined-SPEC.md:205 — 网络失败后保留草稿并重试 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:344; entry/src/main/ets/core/MigrationController.ts:392; entry/src/main/ets/pages/MigrationWorkspace.ets:326 |
| 24 | .hometrans/tcg/combined-SPEC.md:213 — 冷启动恢复未提交工单 | PARTIAL | PARTIAL | PASS | entry/src/main/ets/core/MigrationController.ts:344; entry/src/main/ets/core/MigrationController.ts:392; entry/src/main/ets/pages/MigrationWorkspace.ets:326; read-only orphan draft from account snapshot, MigrationController.ts:344-356 and MigrationWorkspace.ets:354-363 |
| 25 | .hometrans/tcg/combined-SPEC.md:221 — 显示可用站点及当前站点 | PARTIAL | PARTIAL | PASS | entry/src/main/ets/core/MigrationController.ts:172; entry/src/main/ets/core/MigrationController.ts:183; entry/src/main/ets/pages/MigrationWorkspace.ets:246; Add site action routes to onboarding, MigrationWorkspace.ets:283-285 and Index.ets:1036-1038 |
| 26 | .hometrans/tcg/combined-SPEC.md:229 — 按名称或地址搜索站点 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:172; entry/src/main/ets/core/MigrationController.ts:183; entry/src/main/ets/pages/MigrationWorkspace.ets:246 |
| 27 | .hometrans/tcg/combined-SPEC.md:237 — 置顶站点 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:172; entry/src/main/ets/core/MigrationController.ts:183; entry/src/main/ets/pages/MigrationWorkspace.ets:246 |
| 28 | .hometrans/tcg/combined-SPEC.md:245 — 取消置顶站点 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:172; entry/src/main/ets/core/MigrationController.ts:183; entry/src/main/ets/pages/MigrationWorkspace.ets:246 |
| 29 | .hometrans/tcg/combined-SPEC.md:253 — 切换当前站点 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:172; entry/src/main/ets/core/MigrationController.ts:183; entry/src/main/ets/pages/MigrationWorkspace.ets:246 |
| 30 | .hometrans/tcg/combined-SPEC.md:261 — 重复选择当前站点 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:172; entry/src/main/ets/core/MigrationController.ts:183; entry/src/main/ets/pages/MigrationWorkspace.ets:246 |
| 31 | .hometrans/tcg/combined-SPEC.md:269 — 切站后页面内容严格隔离 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:172; entry/src/main/ets/core/MigrationController.ts:183; entry/src/main/ets/pages/MigrationWorkspace.ets:246 |
| 32 | .hometrans/tcg/combined-SPEC.md:277 — 切站后统计内容严格隔离 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:172; entry/src/main/ets/core/MigrationController.ts:183; entry/src/main/ets/pages/MigrationWorkspace.ets:246 |
| 33 | .hometrans/tcg/combined-SPEC.md:285 — 切站后域名内容严格隔离 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:172; entry/src/main/ets/core/MigrationController.ts:183; entry/src/main/ets/pages/MigrationWorkspace.ets:246 |
| 34 | .hometrans/tcg/combined-SPEC.md:293 — 站点列表刷新失败后重试 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:172; entry/src/main/ets/core/MigrationController.ts:183; entry/src/main/ets/pages/MigrationWorkspace.ets:246 |
| 35 | .hometrans/tcg/combined-SPEC.md:301 — 冷启动恢复当前站点与置顶顺序 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:172; entry/src/main/ets/core/MigrationController.ts:183; entry/src/main/ets/pages/MigrationWorkspace.ets:246 |
| 36 | .hometrans/tcg/combined-SPEC.md:309 — 进入统计页查看当前站点概览 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:431; entry/src/main/ets/pages/MigrationWorkspace.ets:397; entry/src/main/ets/core/StatefulMigrationProvider.ts:138 |
| 37 | .hometrans/tcg/combined-SPEC.md:317 — 按日查看统计 | PARTIAL | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:431; entry/src/main/ets/pages/MigrationWorkspace.ets:397; entry/src/main/ets/core/StatefulMigrationProvider.ts:138 |
| 38 | .hometrans/tcg/combined-SPEC.md:325 — 按周查看统计 | PARTIAL | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:431; entry/src/main/ets/pages/MigrationWorkspace.ets:397; entry/src/main/ets/core/StatefulMigrationProvider.ts:138; Monday anchor and seven-day label |
| 39 | .hometrans/tcg/combined-SPEC.md:333 — 按月查看统计 | PARTIAL | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:431; entry/src/main/ets/pages/MigrationWorkspace.ets:397; entry/src/main/ets/core/StatefulMigrationProvider.ts:138; natural month length |
| 40 | .hometrans/tcg/combined-SPEC.md:341 — 按年查看统计 | PARTIAL | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:431; entry/src/main/ets/pages/MigrationWorkspace.ets:397; entry/src/main/ets/core/StatefulMigrationProvider.ts:138; natural year range |
| 41 | .hometrans/tcg/combined-SPEC.md:349 — 查看来源及热门文章详情 | PARTIAL | PARTIAL | PASS | entry/src/main/ets/core/MigrationController.ts:431; entry/src/main/ets/pages/MigrationWorkspace.ets:397; entry/src/main/ets/core/StatefulMigrationProvider.ts:138; scoped source/post detail dialog, MigrationWorkspace.ets:61-69,521-528 |
| 42 | .hometrans/tcg/combined-SPEC.md:357 — 选择合法日期范围 | PARTIAL | PARTIAL | PASS | entry/src/main/ets/core/MigrationController.ts:431; entry/src/main/ets/pages/MigrationWorkspace.ets:397; entry/src/main/ets/core/StatefulMigrationProvider.ts:138; DatePickerDialog with future-date limit and cancel, MigrationWorkspace.ets:46-59,455-457 |
| 43 | .hometrans/tcg/combined-SPEC.md:365 — 隐藏和重新显示统计卡片 | PARTIAL | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:431; entry/src/main/ets/pages/MigrationWorkspace.ets:397; entry/src/main/ets/core/StatefulMigrationProvider.ts:138; Hide/Add changes rendered cards |
| 44 | .hometrans/tcg/combined-SPEC.md:373 — 调整统计卡片顺序 | PARTIAL | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:431; entry/src/main/ets/pages/MigrationWorkspace.ets:397; entry/src/main/ets/core/StatefulMigrationProvider.ts:138; cards render in saved order |
| 45 | .hometrans/tcg/combined-SPEC.md:381 — 统计加载失败后重试 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:431; entry/src/main/ets/pages/MigrationWorkspace.ets:397; entry/src/main/ets/core/StatefulMigrationProvider.ts:138 |
| 46 | .hometrans/tcg/combined-SPEC.md:389 — 快速切换站点丢弃过期统计结果 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:431; entry/src/main/ets/pages/MigrationWorkspace.ets:397; entry/src/main/ets/core/StatefulMigrationProvider.ts:138 |
| 47 | .hometrans/tcg/combined-SPEC.md:397 — 冷启动恢复统计偏好 | FAIL | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:431; entry/src/main/ets/pages/MigrationWorkspace.ets:397; entry/src/main/ets/core/StatefulMigrationProvider.ts:138; compact/custom restore synchronizes inputs |
| 48 | .hometrans/tcg/combined-SPEC.md:405 — 查看当前站点域名列表 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:471; entry/src/main/ets/core/MigrationController.ts:540; entry/src/main/ets/pages/MigrationWorkspace.ets:495 |
| 49 | .hometrans/tcg/combined-SPEC.md:413 — 查看域名登记与解析详情 | PARTIAL | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:471; entry/src/main/ets/core/MigrationController.ts:540; entry/src/main/ets/pages/MigrationWorkspace.ets:495; domain row opens scoped detail |
| 50 | .hometrans/tcg/combined-SPEC.md:421 — 刷新域名列表失败后重试 | PARTIAL | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:471; entry/src/main/ets/core/MigrationController.ts:540; entry/src/main/ets/pages/MigrationWorkspace.ets:495; refresh control and retry |
| 51 | .hometrans/tcg/combined-SPEC.md:429 — 搜索可注册域名 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:471; entry/src/main/ets/core/MigrationController.ts:540; entry/src/main/ets/pages/MigrationWorkspace.ets:495 |
| 52 | .hometrans/tcg/combined-SPEC.md:437 — 快速修改关键词时忽略过期搜索结果 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:471; entry/src/main/ets/core/MigrationController.ts:540; entry/src/main/ets/pages/MigrationWorkspace.ets:495 |
| 53 | .hometrans/tcg/combined-SPEC.md:445 — 搜索失败后保留输入并重试 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:471; entry/src/main/ets/core/MigrationController.ts:540; entry/src/main/ets/pages/MigrationWorkspace.ets:495 |
| 54 | .hometrans/tcg/combined-SPEC.md:453 — 登记资料不完整时阻止注册 | PARTIAL | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:471; entry/src/main/ets/core/MigrationController.ts:540; entry/src/main/ets/pages/MigrationWorkspace.ets:495; field-specific contact validation |
| 55 | .hometrans/tcg/combined-SPEC.md:461 — 完成域名注册并刷新列表 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:471; entry/src/main/ets/core/MigrationController.ts:540; entry/src/main/ets/pages/MigrationWorkspace.ets:495 |
| 56 | .hometrans/tcg/combined-SPEC.md:469 — 选择其他域名作为主域名并确认 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:471; entry/src/main/ets/core/MigrationController.ts:540; entry/src/main/ets/pages/MigrationWorkspace.ets:495 |
| 57 | .hometrans/tcg/combined-SPEC.md:477 — 取消主域名变更 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:471; entry/src/main/ets/core/MigrationController.ts:540; entry/src/main/ets/pages/MigrationWorkspace.ets:495 |
| 58 | .hometrans/tcg/combined-SPEC.md:485 — 主域名变更失败时回退 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:471; entry/src/main/ets/core/MigrationController.ts:540; entry/src/main/ets/pages/MigrationWorkspace.ets:495 |
| 59 | .hometrans/tcg/combined-SPEC.md:493 — 重复点击主域名确认只执行一次 | PASS | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:471; entry/src/main/ets/core/MigrationController.ts:540; entry/src/main/ets/pages/MigrationWorkspace.ets:495 |
| 60 | .hometrans/tcg/combined-SPEC.md:501 — 冷启动恢复域名草稿并隔离站点 | PARTIAL | PASS | PASS | entry/src/main/ets/core/MigrationController.ts:471; entry/src/main/ets/core/MigrationController.ts:540; entry/src/main/ets/pages/MigrationWorkspace.ets:495; restored query rechecks availability |
| 61 | .hometrans/ui_info/page_0001_LoginActivity — landing | PARTIAL | PARTIAL | PASS | CapturedLogin.ets:113-145; Index.ets:1023-1031; screenshot/XML/measure_pack: icon, title, artwork and two visible actions match the capture; workspace remains available by accessible long press. |
| 62 | .hometrans/ui_info/page_0002_LoginActivity — site address | PASS | PASS | PASS | PASS | CapturedLogin.ets:24; screenshot/XML/measure_pack: back, Help, address input, Continue state. |
| 63 | .hometrans/ui_info/page_0003_HelpActivity — Help | PASS | PASS | PASS | PASS | CapturedHelp.ets:1; Index.ets:46; screenshot/XML/measure_pack: toolbar, forum, FAQ, logs, version, navigation. |

## Confirmed defects and repairs

1. Cold Help-to-Support entry mounted a controller before initialization restored the selected site. Index now awaits a single initialization promise and sets reactive `migrationReady` afterward; Back/Close returns to the entry origin. `Index.ets:144-176,1035-1040`.
2. Page retry cleared the filtered query. `retryPages` keeps status and query; Refresh pages is reachable. `MigrationController.ts:252-261`, `MigrationWorkspace.ets:280-306`.
3. New pins were appended and stats preferences leaked across site switches. Pins enter first while preserving other pins; site changes reset stats before scoped restore. `MigrationController.ts:127-170,237-248`.
4. Compact month/year and custom windows did not restore editable dates. Inputs sync with committed windows; navigation uses committed dates, labels natural ranges, and week anchors are Mondays. `MigrationWorkspace.ets:20-112,397-430`.
5. Hidden and reordered cards did not change displayed content. Enabled cards now render in stored order; Hide/Add and refresh controls are reachable. `MigrationWorkspace.ets:397-493`.
6. Offline months had a fixed 30 points and compact versus dated periods aggregated inconsistently. Calendar generation uses natural lengths and matching aggregates, including leap February. `StatefulMigrationProvider.ts:138-194`.
7. Restored domain drafts did not recheck availability; registration accepted malformed email addresses. Saved queries re-search and price/availability are verified before submission; errors name the invalid field. `MigrationController.ts:471-583`, `StatefulMigrationProvider.ts:766-799`.
8. Sites and domains lacked explicit refresh controls; domain rows did not open details. Refresh actions and inline scoped details were added. `MigrationWorkspace.ets:246-263,495-528`.
9. Ticket forms displayed only a numeric site ID and allowed editing during send. The form names the site and disables body/log edits while sending. `MigrationWorkspace.ets:326-364`.

## Closed follow-up findings

- Scenario 24: inaccessible-site support drafts are read from the account snapshot and shown as read-only text with site ID and a site-selection action; submission remains unavailable. `MigrationController.ts:344-356`, `MigrationWorkspace.ets:354-363`.
- Scenario 25: an empty picker offers Add site, which returns to the existing address onboarding. `MigrationWorkspace.ets:283-285`, `Index.ets:1036-1038`.
- Scenario 41: source and post rows open a detail dialog bound to the active site and stats window. `MigrationWorkspace.ets:61-69,521-528`.
- Scenario 42: start/end date controls open a native DatePickerDialog capped at today; cancel leaves the committed window unchanged. `MigrationWorkspace.ets:46-59,455-457`.
- Captured page 61: the landing has the two captured visible actions again; workspace access remains on an accessible long press. `CapturedLogin.ets:113-145`.
## External and device verification gaps

Real WordPress.com OAuth/REST/FluxC, support backend, domain billing, configured gateway endpoints, and on-device visual/keyboard/accessibility behavior require live services or a HarmonyOS device. These do not change controlled-path counts.

## Verification and files

`hvigorw.bat assembleHap --no-daemon`: BUILD SUCCESSFUL; `.hometrans/review-round-1/build.log`. Parent performs final clean rebuild. No Git commands or commits were used.

Modified source: `entry/src/main/ets/pages/Index.ets`, `MigrationWorkspace.ets`, `CapturedLogin.ets` (landing spacing adjusted by parent), `entry/src/main/ets/core/MigrationController.ts`, `StatefulMigrationProvider.ts`. Artifacts: this report, build log, commit info.

Overall verdict: PASS for the controlled local scope, subject to the external and device verification gaps above.


