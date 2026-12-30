# Signal Android → HarmonyOS · Round 2

**70/74 PASS, up from 47/74.** The independent review closed 23 of 27 gaps in the controlled-provider scope and retained all 47 prior passes. Device testing was skipped.

| Review | PASS | PARTIAL | FAIL | UNABLE TO VERIFY |
|---|---:|---:|---:|---:|
| Round 1 | 47 | 27 | 0 | 0 |
| Round 2 | 70 | 4 | 0 | 0 |

**IDs 52 and 58–60 remain PARTIAL.** Enrollment, rotation, rollback and revocation use controlled P-256 credentials with system user confirmation. Platform Passkey creation, WebAuthn attestation and live relying-party verification remain outstanding.

## Verification

| Check | Result |
|---|---|
| New Node 24 tests | 31/31 passed · identity 11, media catalog 7, editor/viewer 8, voice 5 |
| Round 1 workflows | 8/8 passed |
| Baseline host suite | 95/97 passed on both the baseline and current source. Missing `canonical-backup.binproto` and profile `native-result.json` caused both failures. |
| Separate benchmark contracts | 0/7 ran to completion. All seven lack their canonical `transitions.json` inputs. |
| ArkTS static check | 52 files · `[GATE] 0` · `[CANDIDATES] 6` |
| SDK 23 build | `ohpm install` succeeded · `hvigorw.bat assembleHap --no-daemon` reported `BUILD SUCCESSFUL` with warnings |
| Unsigned HAP | **34,576,897 bytes** · all 1,611 ZIP entries passed CRC and size checks · `ets/modules.abc` present |
| Native preservation | All 15 C++ tree files match their Round 1 SHA-256 hashes. The HAP contains no `.so` files. |

`C:\Users\xiexi\research\long-horizon\signal-harmony-hometrans\entry\build\default\outputs\default\entry-default-unsigned.hap`

## Changes and limits

Compared with the pre-edit snapshot, application code and configuration added 9 files and modified 16 (+1,709/−87 lines). Five host-test files added 850 lines. Including the plan, review, manifest and summary, the total is **17 files added, 17 modified, +2,760/−87 lines, net +2,673**. Generated logs, measurements and build outputs are excluded.

The app now rejects stale GIF results, resumes verified sticker files, supports crop presets and silent MP4 edits, persists account recovery and privacy settings, retries voice sends by stable ID, restores waveform playback, and follows catalog deletions by stable path.

No live endpoints or device were available. Voice delivery defaults to a local receiver. Cross-device deletion requires a sync client. Classic AVC/HEVC MP4 export is limited to 32 MB and uses playback edit lists that retain excluded frames. Full Signal interoperability still requires native dependencies including libsignal, RingRTC and SQLCipher.

[Independent review](review-round-2/code-review-report.md) · [Pipeline manifest](pipeline-manifest.md) · [File delta](r2-delta.json)
