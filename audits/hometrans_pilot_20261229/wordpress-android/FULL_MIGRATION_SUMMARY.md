# WordPress Android 27.6 to HarmonyOS full-client expansion

The target builds as an unsigned HAP with a native My Site, Reader, Notifications and Me shell. All seven expansion groups have source, specifications, cases and regression coverage. Independent review leaves 19 new scenarios partially verified. Live-client parity remains open.

## Scope

| Specs in specs/ | Scenarios | Case records |
|---|---:|---:|
| 01–05 preserved | 60 | 95 |
| 06 Posts and editor | 22 | 47 |
| 07 Media library and picker | 17 | 28 |
| 08 Comments and moderation | 22 | 38 |
| 09 Notifications and engagement | 15 | 24 |
| 10 Dashboard and site creation | 16 | 25 |
| 11 People, plugins and settings | 15 | 28 |
| 12 Reader, social and Jetpack | 16 | 36 |
| **Total** | **183** | **321** |

The read-only source checkout reported tag 27.6. HomeGraph reported 4,271 files, 139,744 nodes and 296,751 edges with 31 symbol-less files. The spec agents also read Kotlin and Java sources. The project retains compile SDK 6.1.1(24), compatible SDK 6.1.0(23) and HarmonyOS runtime. The original 01–05 review remains a separate historical 63/63 result. Existing converted graphics were preserved. No new SVG or Compose conversion was required.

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

## Review and reproduction

The independent report in [review-full-round-1/code-review-report.md](review-full-round-1/code-review-report.md) preserves the first audit (13 PASS, 92 PARTIAL, 18 FAIL), repair closure, targeted rechecks and two exact-spec corrections. Read its final correction together with the integration table. Open scenario IDs in [tcg-full/index.json](tcg-full/index.json) are 19, 20, 21, 33, 36, 38, 60, 73, 74, 75, 76, 79, 104, 115 and 117–121. Generated cases are specifications for execution. They are counted separately from automated host tests.

- [Plan and Android crosswalk](logic-full/plan.md) and [gateway configuration](logic-full/http-configuration.md)
- [Cases](testcase-output-full/test_case.md), [setup sequences](testcase-output-full/pre_test_case.md) and [review notes](testcase-output-full/review_notes.md)
- [Case checks](tcg-full/cases-report.json), [document checks](tcg-full/md-report.json) and [final semantic verdicts](tcg-full/validator-3.json)
- [New tests](tests-full/results.tap), [preserved tests](tests-full/preserved.tap), [baseline](tests-full/baseline.tap) and five wp0* contract JSON files in tests-full/

Use Node 24 from the project root. The test harness loads product code through the original host adapter. The baseline runner redirects report writes into tests-full and leaves the benchmark checkout unchanged.

```powershell
& 'C:/Program Files/nodejs/node.exe' --test --test-timeout=15000 --test-reporter=tap '.hometrans/tests-full/*.test.cjs'
& 'C:/Program Files/nodejs/node.exe' --test --test-timeout=4500 --test-reporter=tap '.hometrans/tests/*.test.cjs'
& ./.hometrans/tests-full/baseline.ps1
& 'C:/Program Files/nodejs/node.exe' .hometrans/tests-full/verify.cjs
```

## Verification boundaries

- The controlled workspace persists local records. The connected-site shortcuts use the original authenticated Runtime, Cloud, Editor and Reader stores. The two collections remain separate. They do not automatically synchronize. The configurable HTTPS gateways require a compatible deployment. Tests used in-process transports and a host filesystem adapter. Live WordPress.com OAuth, REST and FluxC service behavior were not verified.
- The editor supports structured content and HTML. Native Gutenberg WebView parity, on-device ImageKit output, real video transcoding and uploads to a live WordPress site remain unverified. Local schedules advance on refresh, reopen and active editor timers. Background server scheduling is not established.
- Controlled backups cover settings, plugin configuration and social connection records. Controlled scans check local plugin settings. Real Jetpack restore and security scans, social OAuth, Blaze promotion and payments, remote QR authorization, Zendesk/Helpshift delivery and domain billing require external services.
- API 23 reminder delivery and permissions, camera interaction, layout and navigation, site switching during device I/O, and process-death durability still require a device. The HAP is unsigned. No device installation or UI pass is claimed.
- `reader_media.test.cjs` stopped with ENOENT for `Long-Term-Benchmark/audits/wordpress_parallel_20261216/cookie-reader-extended-native-v6/native-reference.json`, also absent before expansion. The reference was not synthesized. The separate agent precheck could not complete. A target-local copy resolved the missing jsonc-parser dependency, but Git diff mode requires unavailable history and full mode could not parse the existing entry JSON5 profile or locate codelinter. The requested static checker and Hvigor gates ran separately.
