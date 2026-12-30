# Signal full-client expansion

30 December 2026 · Android v8.34.0 · OpenHarmony SDK 23 · unsigned · skip_test=true

**The clean build passed. Independent static review found 99 PASS and 9 PARTIAL across 108 new scenarios, with no FAIL or UNABLE TO VERIFY.** All 61 new host tests and the 39 preserved workflow tests passed. The controlled workspace runs locally by default. Live Signal interoperability and device behavior remain unverified.

## Scope and evidence

The source was the read-only Signal-Android checkout at v8.34.0. The six new specifications follow .hometrans/REQ_FULL.txt. The combined scenario ledger in tcg-full/all-SPEC.md renumbers them in order. The individual files retain local numbering. Test generation, semantic validation, context building, domain coding and independent review used the installed HomeTrans agent instructions with gpt-6-sol. Device self-test stages 4, 4a and 4b were skipped by request.

| Specs | Scenarios | Cases | PASS | PARTIAL | FAIL | UNABLE TO VERIFY |
|---|---:|---:|---:|---:|---:|---:|
| 01, 02, 03, 06, 07, 08, 09 | 74 | 74 | 70 | 4 | 0 | 0 |
| 10 chats and search, IDs 1–13 | 13 | 13 | 13 | 0 | 0 | 0 |
| 11 messaging, IDs 14–36 | 23 | 23 | 22 | 1 | 0 | 0 |
| 12 groups and contacts, IDs 37–55 | 19 | 19 | 19 | 0 | 0 | 0 |
| 13 stories and profiles, IDs 56–72 | 17 | 17 | 17 | 0 | 0 | 0 |
| 14 calls and links, IDs 73–86 | 14 | 14 | 11 | 3 | 0 | 0 |
| 15 settings and backups, IDs 87–108 | 22 | 22 | 17 | 5 | 0 | 0 |
| All 13 specs | 182 | 182 | 169 | 13 | 0 | 0 |

The first row preserves the historical Round 2 verdicts, with a static integration review of the seven routes. Their individual scenario counts are 9, 10, 11, 11, 10, 11 and 12. This is a composite review total, not a device test result. See [independent audit](review-full-round-1/code-review-report.md) and [historical review](review-round-2/code-review-report.md).

- The new [case document](testcase-output-full/test_case.md) contains 100 ordinary cases and 8 SKIP records. The preserved document contains 66 ordinary cases and 8 SKIP records. No device cases were run. The new delivery directory also contains [preconditions](testcase-output-full/pre_test_case.md) and [review notes](testcase-output-full/review_notes.md).
- Node 24.24.0 validate.ts passed cases 10/10 and md 5/5 for each set. The independent semantic review returned 79 items, then four, then zero after two repairs. The final verify report has zero citations to check. Evidence is in tcg-full and full-checks/old-cases.json and old-docs.json.
- The [migration plan](logic-full/plan.md), [interfaces](logic-full/interfaces.md) and [provider guide](logic-full/provider.md) describe the shared client store, account and origin isolation, HTTP operations and legacy integration. The original controlled encrypted session history remains separate and opens through Conversations. The local provider seeds sample contacts and a controlled donor badge. These are test data.

## Remaining review findings

| New IDs | Boundary |
|---|---|
| 22, 104 | Scheduled messages and backups catch up while the shell is open and unlocked. No independent background delivery guarantee. |
| 76, 83, 84 | Controlled links, lobby and signaling states exist. Live conference links, RingRTC media and hardware routing remain external. |
| 88, 90 | Pairing QR images and local device records work through the controlled path. Cross-device authorization and revocation need a provisioning service. |
| 97, 98 | Local sealed-sender and number visibility policies are represented. Enforcement by live services has not been verified. |

Old IDs 52, 58–60 remain PARTIAL. The controlled credential flow uses P-256 and user confirmation. Native platform Passkey creation, WebAuthn attestation and live relying-party verification are outstanding. The HAP contains no native .so files for libsignal, RingRTC or SQLCipher. No live Signal server, device, signing identity or production wallet service was used.

The optional HTTPS workspace protocol requires a trusted custom backend and service authentication before real deployment. It does not provide Signal wire compatibility. Remote acknowledgements precede local publication, so a local write failure cannot undo an accepted server action. The archive uses BackupGzip and device-bound AES-GCM with private key storage. The native MessageBackupCrypto path requires explicit native credentials and a compatible library. The local restore replaces conversations only, excludes view-once rows, and retains media references rather than embedding the original files. QR input uses a picked image or supplied payload. Camera capture and real system permissions were not tested.

## Regression and preservation

| Node 24 suite | Passed | Evidence |
|---|---:|---|
| New chats, people, services, transactions and adapters | 61/61 | full-checks/full.log, split 13 + 11 + 10 + 18 + 9 |
| Round 1 | 8/8 | full-checks/round1.log |
| Round 2 | 31/31 | full-checks/round2.log |
| Original baseline | 95/97 | full-checks/baseline-original.log |
| Expanded source under the same baseline tests | 95/97 | full-checks/baseline-current.log |

Both baseline runs lack canonical-backup.binproto and the Android profile native-result.json. No fixture or expected result was substituted. The host suite exercises the TypeScript domains, file-based cold reopen, failed writes, stale replies and platform adapters with host replacements for OS APIs. The tests-full directory contains six CJS files including the shared loader, 868 lines. Reproduce with node .hometrans/full-checks/regress.cjs from the project root.

All **15/15** files under entry/src/main/cpp match the initial per-file SHA-256 values. See pre-full-cpp.json and [parity report](full-checks/native-parity.json). The pre-expansion source inventory is pre-full-ets.json.

## Application source delta

Git numstat comparison for entry/src/main/ets, ignoring CR at end of line. Baseline is the isolated snapshot 2962d9b, not an assumed Git worktree. No source files were deleted.

| Comparison | Added files | Modified | Lines added | Lines removed | Net |
|---|---:|---:|---:|---:|---:|
| Pre-expansion, all files | 18 | 5 | 14,235 | 10 | +14,225 |
| Baseline, all files | 40 | 7 | 18,354 | 521 | +17,833 |
| Pre-expansion, excluding vendor | 15 | 5 | 3,925 | 10 | +3,915 |
| Baseline, excluding vendor | 37 | 7 | 8,044 | 521 | +7,523 |

The vendor folder contains jsQR 1.4.0, its license and a typed interface, 10,310 lines in three files. The npm tarball was verified against its SHA-512 integrity value. Outside this source comparison the expansion adds one permission string file (8 lines) and two camera permission lines to module.json5. Tests, reports, resource inventories and generated outputs are excluded. See full-checks/before-diff.txt and baseline-diff.txt.

## Final artifact

- OpenHarmony compile, compatible and target SDK levels are all 23. The static checker scanned 61 ETS files with **[GATE] 0** and **[CANDIDATES] 5**. Remaining candidates concern full-size containers in MediaStudio, Index and Welcome.
- hvigorw.bat clean --no-daemon and hvigorw.bat assembleHap --no-daemon both reported BUILD SUCCESSFUL. Final assembly took 27.518 s. The 418 warning lines comprise 343 ArkTS warnings, 73 missing base-media resource warnings, one app_name conflict and one unsigned-build warning.
- [Unsigned HAP](../entry/build/default/outputs/default/entry-default-unsigned.hap) at entry/build/default/outputs/default/entry-default-unsigned.hap is **36,002,607 bytes**. All **1,612** ZIP members passed decompression, size and CRC checks. ets/modules.abc is present.
- SHA-256 is `7c8908bf68cc64f7f2bc3f1afcbd04de1937a0fe9f4429f9a16bfc17476a7fd6`.
- Reproduce verification with node .hometrans/full-checks/verify.cjs. Evidence is in full-checks/metrics.json, static.log, clean.log and final.log.
