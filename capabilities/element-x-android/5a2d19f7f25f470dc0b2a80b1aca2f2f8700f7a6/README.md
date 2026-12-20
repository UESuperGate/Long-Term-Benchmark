# Element X SPEC-01 / SRC-01 — v0.5.0

Android commit `5a2d19f7f25f470dc0b2a80b1aca2f2f8700f7a6` (`v0.5.0`), variant **gplayDebug**.

`agentResult=false`, `taskBindingsChanged=false`. No VER-01 / BENCH-01. Does not modify `clients/element-x-android/provenance/`.

## Regenerators

| Batch | Seed | Command |
|---|---|---|
| Evidence-priority (32) | `_seed/evidence-batch-20261214.json` | `python generate_evidence_spec01.py` → domain files + `batch-summary-evidence.json` |
| Remaining first-version (44) | `_seed/remaining-batch-20261214.json` | `python generate_remaining_spec01.py` → remaining domain files + cumulative `batch-summary.json` |

Optional: `python _compose_seeds.py` rewrites both seed JSON files from the curated Python domain table (then re-run both generators).

Do not invent `dual_pass` without real `audits/native_dependency_migration_20261210/**/report.json` paths. Mark SAS / Dendrite pushrules / OS push / Element Call VoIP as **blocked** or unverified honestly. After evidence regen, re-run `generate_remaining_spec01.py` to refresh the cumulative summary.

## Domains covered (76 / 76 first-version)

| Group | Domains |
|---|---|
| Login / account | `features/login`, `features/logout`, `features/signedout`, `features/ftue`, `features/onboarding`, `libraries/session-storage`, `libraries/encrypted-db`, `libraries/cryptography` |
| Room list | `features/roomlist`, `features/createroom`, `features/invite`, `features/joinroom`, `features/leaveroom` |
| Messages / timeline | `features/messages`, `libraries/textcomposer` |
| Media | `libraries/mediapickers`, `libraries/mediaupload`, `libraries/mediaviewer`, `libraries/mediaplayer` |
| Voice | `libraries/voicerecorder` |
| Secure backup | `features/securebackup` |
| Call | `features/call` |
| Push | `libraries/push`, `libraries/pushproviders`, `libraries/pushstore` |
| Settings | `features/preferences`, `features/userprofile`, `features/verifysession` |
| Matrix library / shell | `libraries/matrix`, `libraries/network`, `app`, `appnav` |
| Remaining (44) | foundation / analytics / location / enterprise / diagnostics / other inventory units — mostly `unverified` |

Each domain has regenerable `scope.json`, `behaviors.json`, `evidence.json`, `verdict.json`, and thin `src-01.json`.

## Evidence snapshot (`batch-summary.json` cumulative)

- **191** behaviors across **76** domains (**76/76** first-version unit IDs)
- **19** strict dual native PASS (`dual_pass`)
- **9** dual-indirect
- **13** Harmony-only PASS
- **0** Android-only
- **6** blocked (SAS ×2, pushrules write, OS push delivery, Element Call VoIP, matrix SAS API)
- **144** unverified
- **0** domains `domainComplete=true`

Evidence-only slice (32 domains / 59 behaviors): **19** dual_pass, **9** dual_indirect, **13** harmony_only, **0** android_only, **6** blocked, **12** unverified.

## Honest blockers (no fake dual_pass)

| Topic | Status | Evidence |
|---|---|---|
| Interactive SAS / emoji verify | **blocked** | `elementx-sas-native-v1` — FFI 0.2.34 requester-only |
| Push rules write | **blocked** | `elementx-settings-native-v6` — Dendrite non-spec JSON |
| OS push delivery / tap route | **blocked** | HTTP `set_pusher` (`push-native-v2`) ≠ OS delivery |
| Element Call VoIP media | **blocked** | `call-native-v2` is `m.call.notify` stub only |

## Open gaps (high level)

- OIDC browser login/logout
- Invite decline, join-by-alias/knock, Android create-room dual
- Threads / polls / location / lockscreen / share / room directory full matrix
- Full settings surface beyond display name + identity read
- Enterprise flavor closure; push providers (FCM/UnifiedPush) on Harmony
- Formal rebuild hdc smoke still SKIPPED — behavior duals use older HAPs where cited

SRC-01 remains thin: source sets / flavors discoverable; **no** dependency-closure claim.

See per-domain `verdict.json` for ID lists.
