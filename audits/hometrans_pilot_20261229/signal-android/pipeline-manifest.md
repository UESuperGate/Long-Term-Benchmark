# Standard HomeTrans • Signal • SDK 23
2026-12-29 Asia/Shanghai. Source v8.34.0 at 6932f89, UI APK 8.39.5. skip_test=true. Unsigned. Build complete, functional status partial.

## Duration Summary
Wall-clock boundaries rounded to seconds using observed local clock and artifact modification times. Host verification and documentation overlap and are excluded from build times.

|Stage|Start|End|Elapsed|Outcome|
|---|---|---|---:|---|
|Resource conversion and capture|prior run|prior run|unavailable|validated existing evidence|
|Batch UI and unified build|16:50:27|16:54:24|237 s|1/1 static|
|Specs and graph|16:54:24|16:57:21|177 s|7 specs, stale index|
|Test cases and review|16:57:21|17:00:03|162 s|74 cases|
|1 context builder|17:00:03|17:00:33|30 s|plan ready|
|1a logic coder|17:00:33|17:04:35|242 s|local checkpoint|
|2 compile and repair|17:04:35|17:05:46|71 s|successful after fixes|
|3 review and repairs|17:05:46|17:11:02|316 s|one round, includes intermediate build and targeted tests|
|3b final rebuild|17:11:02|17:11:15|13 s|successful, Hvigor 11.075 s|
|4, 4a, 4b|—|—|0 s|skipped per request|

## Defect Summary
|Stage|Found|Fixed|Open|
|---|---:|---:|---:|
|Baseline static gates|3|3|0|
|Dependency and resource blockers|3|3|0|
|Semantic test review across successive drafts|44 then 7 then 0|all|0|
|Stage 2 numbered compiler errors|5|5|0|
|Round 1 non-pass scenarios|31|4 fully closed|27 partial|
|New host regression suite|1|1|0|
|Device|not run|—|—|

Independent initial verdict 43 PASS, 29 PARTIAL, 2 FAIL. Post-repair 47 PASS, 27 PARTIAL, 0 FAIL, 0 UNABLE TO VERIFY. Full closure 4/31 (12.90%). No device pass rate. Static candidates 6. Compiler warnings remain. Baseline tests 95 passed, 2 fixture errors, 7 separate missing transition inputs.

## Inventory
- REQ.txt, decoded_apk/, signal.apk, records.json, resource_conversion_report.md, icons.json, fidelity.json, ../resource_mapping.md. original-resources.zip, renames.json and inventory.json preserve the comparison.
- ui_info/index.json, report.html, page_0001_RegistrationActivity/, batch_progress.json and batch_report.md under ui_info. batch-static.log and batch-build.log.
- graph-status.log, query-*.log and specs/01_media_keyboard-SPEC.md, 02_sticker_management-SPEC.md, 03_media_editor-SPEC.md, 06_numberless_registration-SPEC.md, 07_voice_note_waveforms-SPEC.md, 08_passkey_2fa_lifecycle-SPEC.md, 09_paged_media_viewer-SPEC.md.
- ui_elements.json, testcase-output/test_case.md, pre_test_case.md and review_notes.md. tcg-work/all-SPEC.md renumbers the 74 scenarios in file order for validation. cases-report.json, md-report.json and verify1–3.json are in tcg-work.
- logic/plan.md and commit-info.md. Target has no Git repository. The optional agent precheck used an isolated baseline diff and a local copy of the checker with dependencies. precheck3.log points to the two missing tool backends.
- build-errors.log, build-stage2.log, review-round-1/code-review-report.md, scenarios.md, code-review-commit-info.md, workflows.test.cjs, workflows.log, host/tests.log, host/sig*.log, static.log, ohpm-final.log, build.log, inventory.log, STANDARD_MIGRATION_SUMMARY.md.
- ../entry/build/default/outputs/default/entry-default-unsigned.hap, 34,319,255 bytes, ZIP tested, ets/modules.abc present, no .so entries.

## Round 2 deepening · 2026-12-29

Round 1 records above remain historical. The independent gpt-6-sol reviewer retained 47 prior passes and closed 23 additional scenarios. Round 2 has 70 PASS, 4 PARTIAL, 0 FAIL and 0 UNABLE TO VERIFY. IDs 52 and 58–60 require platform Passkey and relying-party integration beyond the tested controlled credentials. The configured logic-context-builder and logic-coder roles handled planning and implementation batches.

- Scope and evidence are in logic/round2-plan.md, review-round-2/code-review-report.md, ROUND2_DEEPENING_SUMMARY.md and r2-delta.json. A pre-edit snapshot supplied the baseline because the target has no Git worktree. Application and configuration changes cover 9 added and 16 modified files (+1709/−87 lines). Five new host files add 850 lines. Including documentation, 17 files added and 17 modified (+2,760/−87 lines, net +2,673).
- Node 24.19.0 ran 31/31 new tests and 8/8 original workflows successfully. See r2-tests.log and r2-workflows.log. Run node --test ".hometrans/tests/*.test.cjs" and node --test .hometrans/workflows.test.cjs from the target. Use Node 24 for the TypeScript checker and tests. A preliminary Node 18 run yielded 94/97 on both baselines, with an additional outgoing waveform assertion failure.
- node .hometrans/tests/run-baseline.cjs runs the preserved suite and a copy against current application sources. Both Node 24 runs passed 95/97 with identical missing backup and profile fixtures. The seven standalone contracts stopped before evaluation because transitions.json is absent. See host/r2-baseline.log, host/r2-current.log and host/r2-sig*.log.
- Static check of 52 ETS files returned [GATE] 0 and [CANDIDATES] 6. SDK 23 ohpm install and hvigorw.bat assembleHap --no-daemon succeeded with compiler warnings. See r2-static.log, r2-install.log and r2-build.log.
- ../entry/build/default/outputs/default/entry-default-unsigned.hap is 34,576,897 bytes. All 1,611 ZIP members verified, ets/modules.abc present, no .so entries. SHA-256 885df20e941bacc9b849bcc358542d6daf4a38ca12850d4ee90b9338875b820e. See r2-zip.log and r2-cpp.json for native preservation evidence.
- AccountAuthority.ets and VoiceHistory.ets expose trusted HTTPS build settings ACCOUNT_AUTHORITY_ORIGIN and VOICE_GATEWAY_ORIGIN. The media catalog endpoint is saved in sticker settings. Empty settings use app-private controlled providers. Voice delivery checks network availability and keeps attachment keys local. The optional PUT receiver acknowledges the client ID and encrypted attachment digest.
- Device and live service checks were skipped (skip_test=true). No device or model API key was available. Native libsignal, RingRTC and SQLCipher remain unavailable. The MP4 edit list retains out-of-range frames. A second device must synchronize deletions into the local catalog for the file watcher to observe them.

## Full-client expansion · 2026-12-30 Asia/Shanghai

Signal-Android v8.34.0 → OpenHarmony SDK 23. The [full migration summary](FULL_MIGRATION_SUMMARY.md) records detailed evidence, scope and limitations. The prior rounds above are historical.

| Stage | Observed local interval | Elapsed | Result |
|---|---|---:|---|
| Native and source inventory through spec emission | 09:20:30–09:22:25 | 115 s | Six specs, 108 new scenarios |
| Test generation through final validation | 09:22:25–09:33:31 | 666 s | 108 records, 100 ordinary, 8 SKIP. S5 findings 79 → 4 → 0 |
| 1 context | 09:33:31–09:36:00 | 149 s | logic-full/plan.md |
| 1a coding through first build launch | 09:36:00–09:41:26 | 326 s | Shared shell and six modules |
| 2 compile and repair | 09:41:26–09:42:19 | 53 s | Fixed typed reaction callbacks and two component property collisions, build succeeded |
| 3 review and repair through final ledger | 09:42:19–09:52:55 | 636 s | 99 PASS, 9 PARTIAL, 0 FAIL, 0 UNABLE TO VERIFY |
| 3b clean and rebuild, overlapping review | 09:51:18–09:51:58 | 40 s | Clean 12.800 s, assembly 27.518 s, both successful |
| 4, 4a, 4b device loop | — | SKIPPED | skip_test=true, no device or model API key |
| Host verification through baseline comparison | 09:51:59–09:56:19 | 260 s | 61/61 new, 8/8 Round 1, 31/31 Round 2, baseline 95/97 on both copies |

Intervals are rounded estimates from observed events and artifact timestamps. Review finalization overlapped build verification and host test preparation. All active HomeTrans role assignments used gpt-6-sol.

- Thirteen specs and 182 scenarios/case records including the seven preserved specs with 74 cases. Each set passed validate.ts cases 10/10 and md 5/5. The preserved 70/74 review retains four platform Passkey/WebAuthn gaps. New outstanding IDs 22, 76, 83, 84, 88, 90, 97, 98 and 104 cover background deadlines, live calling, provisioning and remote privacy. See [audit](review-full-round-1/code-review-report.md).
- Source delta in entry/src/main/ets including vendor is 18 added, 5 modified, +14,235/−10 lines versus pre-expansion and 40 added, 7 modified, +18,354/−521 versus 2962d9b. Excluding vendor the net changes are +3,915 and +7,523 lines. Native SHA-256 parity is 15/15. The two unchanged baseline failures lack canonical-backup.binproto and native-result.json.
- Static check of 61 ETS files gave [GATE] 0 and [CANDIDATES] 5. hvigorw.bat assembleHap --no-daemon reported BUILD SUCCESSFUL with 418 warning lines (343 ArkTS, 73 media, one app_name conflict and one missing signing configuration).
- entry/build/default/outputs/default/entry-default-unsigned.hap is 36,002,607 bytes. All 1,612 ZIP entries passed CRC and size checks. SHA-256 is 7c8908bf68cc64f7f2bc3f1afcbd04de1937a0fe9f4429f9a16bfc17476a7fd6. No .so entries. Live Signal servers, native libsignal/RingRTC/SQLCipher, production WebAuthn, signing and on-device execution remain outside this verification.
