# WordPress 27.6 → HarmonyOS migration

**BUILD SUCCESSFUL.** The [unsigned HAP](C:/Users/xiexi/research/long-horizon/wordpress-harmony-hometrans/entry/build/default/outputs/default/entry-default-unsigned.hap) implements Pages, Unified Support, Site Picker, Stats and Domains. Long-press **Enter your existing site address** on the welcome screen or choose **Workspace** on the dashboard.

The workspace defaults to a persistent local provider. A [configurable HTTPS gateway](C:/Users/xiexi/research/long-horizon/wordpress-harmony-hometrans/.hometrans/GATEWAY.md) uses `@ohos.net.http` and separate account and endpoint storage. Local ticket and domain confirmations affect only the workspace.

## Verification

|Check|Result|
|---|---|
|Source and APK|Exact tag `27.6`, commit `e6dbc793f2256380cd7ab3c9210aae0cdd07710b`. APK `org.wordpress.android` 27.6, code 276029254, 301,721,643 bytes|
|HomeGraph|Current, lock free. 4,271 files, 139,744 nodes, 296,751 edges. 31 files yielded no symbols|
|Captured UI|3/3 converted from XML, screenshots and measurements. Login landing, site address and Help are recorded in `ui_info/batch_progress.json` and `batch_report.md`|
|Specs and cases|Five `-SPEC.md` files, 60 scenarios, 95 cases and four setup sequences. `validate.ts` passed 10/10 case checks and 5/5 document checks. All 11 semantic findings resolved|
|[Independent review](C:/Users/xiexi/research/long-horizon/wordpress-harmony-hometrans/.hometrans/review-round-1/code-review-report.md)|60 scenarios plus three captures. Initial 45 PASS, 16 PARTIAL, 2 FAIL. Final controlled scope **63 PASS, 0 PARTIAL, 0 FAIL, 0 UNABLE TO VERIFY**|
|Host tests|31/31 new tests and 66/66 existing domain contract cases passed. Broader baseline suite recorded 152 passes and one blocked test|
|Static and build|36 ArkTS files scanned, **[GATE] 0**, **[CANDIDATES] 11**. Clean `hvigorw.bat assembleHap --no-daemon` succeeded in 57.407 s on SDK 6.1.1(24), compatible with 6.1.0(23)|
|Package|43,939,457 bytes. All 1,818 ZIP entries passed size and CRC checks|

**SHA-256** `7581b2380a0b5634b33884b2fe4bbe60065b9b2b13e7b859edb13b90131d0cb7`

The baseline `reader_media.test.cjs` could not load its missing Android `native-reference.json`. A separate check covered all 44 declared image inputs against the unchanged Reader module. Android parity remains unverified for that test.

## Resources and code changes

The conversion report records 183,909 values, 676 media files including 166 renamed nine-patches, 12 raw files, two fonts, 35 profiles, 812 XML-to-SVG conversions, five layered images and zero conversion failures. The strict recheck passed **616/616 SVG pairs** with no findings. All **77/77 Compose icons** are present.

I archived the resources, flattened the seven integers in `exo_speed_multiplied_by_100` and added the original brush PNG as a base fallback. I removed the redundant `@ohos/hvigor-ohos-plugin@6.0.0` dependency after OHPM returned 404. The clean build still logged 118 missing-base warnings and 124 ArkTS warnings.

|Directory under `entry/src/main/ets`|Added|Modified|Net lines|
|---|---:|---:|---:|
|core|3|0|+1,669|
|pages|3|1|+768|
|platform|1|0|+112|
|**Total**|**7**|**1**|**+2,549**|

The read-only baseline contained 98 `.ets` and `.ts` files in this source tree. The target now contains 105.

## Remaining verification

Device testing was skipped with `skip_test=true`. Signing, visual and keyboard behavior, live WordPress.com OAuth/REST/FluxC, Zendesk or Helpshift, production gateway access and domain billing remain unverified. Host tests used a controlled provider and a loopback HTTP adapter.

[Pipeline timings and artifacts](C:/Users/xiexi/research/long-horizon/wordpress-harmony-hometrans/.hometrans/pipeline-manifest.md) · [Test cases](C:/Users/xiexi/research/long-horizon/wordpress-harmony-hometrans/.hometrans/testcase-output/test_case.md) · [Package and source metrics](C:/Users/xiexi/research/long-horizon/wordpress-harmony-hometrans/.hometrans/verification.json)
