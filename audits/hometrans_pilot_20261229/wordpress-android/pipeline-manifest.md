# WordPress 27.6 HomeTrans pipeline

All times on 2026-12-29 in Asia/Shanghai. Stage windows include investigation and may overlap where a build ran in the background. No target Git repository, so the output ignore guard and Git commits are inapplicable. Comparison base is the supplied Harmony checkout. Agents use the installed role files on gpt-6-sol. Device stages 4, 4a and 4b skipped under skip_test=true.

## Duration Summary
|Stage|Start|End|Seconds|Result and evidence|
|---|---|---|---:|---|
|UI alignment|17:50:28|17:58:26|478|3 captures, ui_info/batch_report.md, ui-build.log. Removed unavailable OHPM dev dependency after 404. Original resources in resources-original.tar, net array change in resource-final.json.|
|Source and specs|17:55:10|18:00:02|293|HomeGraph status and queries in graph-*.txt. Five specs in specs/.|
|Case generation and validation|18:00:02|18:09:57|595|ui_info/ui_elements.json, testcase-output, tcg/combined-SPEC.md and index.json. 11 review findings resolved, 95 cases and 4 setup sequences. S4 and S5 pass.|
|1 Context builder|18:09:57|18:12:42|165|logic/plan.md covers 60 scenarios and original source mapping.|
|1a Provider, controller, native adapters and ArkUI|18:12:42|18:21:40|538|logic/ handoffs, GATEWAY.md. First compile found 3 field declaration errors, corrected. 22 development regressions pass.|
|2 Install and clean build|18:21:40|18:23:04|85|ohpm install and hvigorw assembleHap passed. pre-review.log, first-compile.log, install-pipeline.log.|
|3 Review and repair, one round|18:23:04|18:32:22|558|63 checks including captured states. See review-round-1/code-review-report.md. Interim rebuild 18:29:12 to 18:30:16 preceded closure of remaining five partials.|
|3b Final static and clean rebuild|18:32:22|18:33:25|63|GATE 0, 11 candidates. build.log BUILD SUCCESSFUL, 57.407 s assembleHap.|
|Host and package verification|18:33:25|18:33:52|28|31/31 supplemental, 66/66 final contracts, 152 baseline passed, 1 missing reference. verification.json and tests/*.tap.|

## Defect Summary

|Gate|Initial findings|Closed|Open|
|---|---:|---:|---:|
|UI static block comment|1|1|0|
|OHPM missing package and resource array type|2|2|0|
|Test-case semantic review|11|11|0|
|ArkTS field declarations|3|3|0|
|Round 1 non-passing scenarios|18|18|0|
|Baseline missing Android oracle|1|0|1|

The code review covered 60 scenarios plus three captures. Before repair 45 passed, 16 were partial and two failed. The interim check left five partials. Closure evidence in review-round-1/code-review-report.md records 63 passes. Static candidates are review prompts, excluded from defect counts. Self-test, self-test fixes and self-test rebuild skipped with skip_test=true.

## Artifact inventory

- Input evidence in REQ.txt, wordpress.apk, decoded_apk, graph-status.txt and five graph query files. No index sync was run.
- Resource evidence in resource_conversion_report.md, ../resource_mapping.md, fidelity-recheck.json, icons.json. The pre-adjustment archive resources-original.tar contains 2,046 files. resource-diff.jsonl includes the interim string-array experiment, reverted from archive. resource-hashes.json records the actual two differences, with the changed entry in resource-final.json. Original source PNG added as fallback.
- Three snapshots and measurement packs, batch_progress.json, batch_report.md, login.md, help.md and ui_elements.json under ui_info. UI checks ran with Node 24.19.0. UI shell compilation continued in the background during the initial source queries.
- specs/ contains five SPECs. tcg/ contains the merged spec, local numbering crosswalk, program reports and both semantic reviews. testcase-output/ contains the three deliverables.
- logic/ contains plan and implementation notes, commit-info.md and the three batch handoffs. Native configuration in GATEWAY.md. Read-only baseline reference has 98 ArkTS and TypeScript files in entry/src/main/ets. verification.json records the per-file comparison.
- install.log records the original 404. install-final.log, clean-final.log, build.log and static.log are final build evidence. DevEco Studio SDK 6.1.1(24) with compatibility 6.1.0(23). 124 ArkTS warning records and 118 missing-base warnings in the clean build. Unsigned package set contains one HAP and no HSPs. package-set/entry-default-unsigned.hap matches verification.json.
- tests/results.tap uses Node 24 with --test --test-timeout=4500 --test-reporter=tap .hometrans/tests/*.test.cjs. tests/baseline.ps1 invokes the original 24 baseline test files and five contracts through tests/redirect.cjs with write permission confined to tests/. It redirects legacy migration paths to the existing tasks/<id>/transitions.json and uses target sources. See tests/baseline.tap and tests/wp*.json. Original reader_media.test.cjs requires audits/wordpress_parallel_20261216/cookie-reader-extended-native-v6/native-reference.json, absent in the supplied benchmark.


---

# Full-client expansion run · 2026-12-30

This section supersedes the earlier package inventory for the active build. Historical 01–05 evidence is unchanged. The expansion used the installed HomeTrans roles with gpt-6-sol for generation, validation, planning, modular coding and review. The source tag is 27.6. SDK 6.1.1(24) targets compatible 6.1.0(23), runtimeOS HarmonyOS. All Hvigor commands included `--no-daemon`.

## Duration summary

Local Asia/Shanghai timestamps from snapshot creation, stage files, build logs and test reports. Windows include coordination and overlap where checks ran concurrently.

| Stage | Start | End | Elapsed seconds | Evidence |
|---|---|---|---:|---|
| Snapshot through spec indexing | 09:20:27 | 09:24:41 | 254 | pre-full-ets, specs/06–12, tcg-full/index.json |
| Case generation and independent validation | 09:24:41 | 09:43:06 | 1105 | testcase-output-full, tcg-full/validator-1 through validator-3 |
| Context and first plan | 09:43:06 | 09:47:21 | 255 | logic-full/plan.md and platform context |
| Coding to first build marker | 09:47:21 | 10:02:42 | 921 | logic-full, commit-info-full.md |
| Compile and repair | 10:02:42 | 10:04:26 | 104 | build1.log and build2.log |
| Initial independent review | 10:04:26 | 10:09:05 | 279 | review-full-round-1/code-review-report.md |
| Repairs through successful clean rebuild | 10:09:05 | 10:24:47 | 942 | logic-full/*repairs.md and repair1/repair2 logs |
| Targeted fixes, re-audit and package build | 10:24:47 | 10:35:47 | 660 | review closure and release logs |
| Device loop 4/4a/4b | — | — | SKIPPED | skip_test=true |
| Final host rerun | — | 10:36:44 | 3.469 | tests-full/results.tap |

## Defect summary

- Test-case validation produced 21 repair requests in two rounds. All were closed. Cases and documents were revalidated. Process files are isolated under tcg-full.
- The initial independent review recorded 18 failed and 92 partially implemented new scenarios. After repairs the reviewer retained 19 partials, with IDs and limitations in [FULL_MIGRATION_SUMMARY.md](FULL_MIGRATION_SUMMARY.md). Integration and layout candidates are separate. Initial compiler diagnostics and the missing dialog fields found after review were resolved.
- Host regressions exposed duplicate mutation IDs across port instances, incorrect media retry success and stale detail writes. The fixes use distinct operation IDs with stable retries, explicit failed outcomes and current committed rows. Source review also corrected reminder compensation, draft isolation and site creation atomicity. The final Reader binding uses the indexed observed row. The earlier role handoffs describe interim states.

## Verified results

| Measure | Result |
|---|---|
| Specs | 12 files, 183 scenarios. Preserved 01–05 contain 60, new 06–12 contain 123. |
| Generated test cases | 95 preserved + 226 new = 321 records. Four preserved and three new setup sequences. Three new cross-app SKIP records require manual execution. |
| HomeTrans validation | Node 24.19.0, validate.ts cases 10/10 and md 5/5. Independent validator reviewed 226 unique cases. 18 + 3 repair requests closed, final failed_items empty. |
| Independent source review | 123 new scenarios, **104 PASS, 19 PARTIAL, 0 FAIL, 0 UNABLE TO VERIFY**. |
| Integration review | 11 areas, **4 PASS, 6 PARTIAL, 0 FAIL, 1 UNABLE TO VERIFY**. Combined 134 rows, 108 PASS, 25 PARTIAL, 0 FAIL, 1 UNABLE TO VERIFY. |
| Host execution | **73/73** new, **31/31** preserved, **66/66** domain contract cases (13 + 13 + 13 + 13 + 14). |
| Original benchmark harness | 152/153. The sole failure is a missing external reference file, detailed below. |
| Source delta from pre-expansion | 105 → 131 ETS/TS files. 26 added, 5 modified, 0 removed, **+4,768 net lines**. |
| Source delta from benchmark | 98 → 131 ETS/TS files. 33 added, 2 modified, 0 removed, **+7,317 net lines**. |
| Static checker | 48 ETS files. **[GATE] 0**, **[CANDIDATES] 11**. All candidate locations are in preserved capture, workspace or modern view files. |
| Clean build | `hvigorw.bat clean --no-daemon` then `hvigorw.bat assembleHap --no-daemon` both BUILD SUCCESSFUL. Clean 1.692 s, assembly 62.532 s. |
| Warnings | 192 ArkTS file diagnostics, 121 resource warnings (117 media, 1 color, 3 conflicts), 1 unsigned-product warning. 314 diagnostics. The log also contains one ArkTS FAQ line. No duplicate cloud-account-entry or ObjectLink diagnostic. |
| Device stages | 4, 4a, 4b SKIPPED under `skip_test=true`. No device or model API key. |

## Package inventory

- Authoritative unsigned entry at `entry/build/default/outputs/default/entry-default-unsigned.hap`
- **45,320,741 bytes**, SHA-256 `8fcbf9fcb7c309160539a6a6f3fda9e97c146fb28733473290e5eaf8ce8669fa`
- All 1,818 ZIP entries passed header, length and CRC-32 verification. The archive contains module.json, ets/modules.abc and resources.index. The fresh HAP replaced the entry in `.hometrans/package-set/` after verification. Its copied digest matched. The previous package is retained at `.hometrans/logic-full/pre-expansion-unsigned.hap`.
- Build evidence in `logic-full/release.start`, `release-clean.log`, `release.log` and `static.log`. Package and source inventories in `tests-full/benchmark-verification.json` and `tests-full/pre-full-verification.json`. The target has no Git metadata. Deltas compare normalized text in `entry/src/main/ets` against `pre-full-ets/` and the read-only benchmark Harmony checkout. The reminder permission in `entry/src/main/module.json5`, generated evidence and tests are outside the code-line counts.

## Verification boundaries

- The controlled workspace persists local records. The connected-site shortcuts use the original authenticated Runtime, Cloud, Editor and Reader stores. The two collections remain separate. They do not automatically synchronize. The configurable HTTPS gateways require a compatible deployment. Tests used in-process transports and a host filesystem adapter. Live WordPress.com OAuth, REST and FluxC service behavior were not verified.
- The editor supports structured content and HTML. Native Gutenberg WebView parity, on-device ImageKit output, real video transcoding and uploads to a live WordPress site remain unverified. Local schedules advance on refresh, reopen and active editor timers. Background server scheduling is not established.
- Controlled backups cover settings, plugin configuration and social connection records. Controlled scans check local plugin settings. Real Jetpack restore and security scans, social OAuth, Blaze promotion and payments, remote QR authorization, Zendesk/Helpshift delivery and domain billing require external services.
- API 23 reminder delivery and permissions, camera interaction, layout and navigation, site switching during device I/O, and process-death durability still require a device. The HAP is unsigned. No device installation or UI pass is claimed.
- `reader_media.test.cjs` stopped with ENOENT for `Long-Term-Benchmark/audits/wordpress_parallel_20261216/cookie-reader-extended-native-v6/native-reference.json`, also absent before expansion. The reference was not synthesized. The separate agent precheck could not complete. A target-local copy resolved the missing jsonc-parser dependency, but Git diff mode requires unavailable history and full mode could not parse the existing entry JSON5 profile or locate codelinter. The requested static checker and Hvigor gates ran separately.
