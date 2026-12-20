# Signal SPEC-01 / SRC-01 — v7.40.2

Android commit `556bcda58ae65abbba75bf899a43666ba6d9d427` (`v7.40.2`). Variant lock still **`requires_explicit_variant_lock_before_build`** (coverage ledger).

`agentResult=false`, `taskBindingsChanged=false`. No VER-01 / BENCH-01. Does not modify `clients/signal-android/provenance/`. **No shared product Harmony client** — only provenance scaffold under `clients/signal-android/`.

## Regenerators

| Batch | Seed | Command |
|---|---|---|
| Evidence-priority | `_seed/evidence-batch-20261214.json` | `python generate_evidence_spec01.py` → domain files + `batch-summary-evidence.json` |
| Remaining first-version | `_seed/remaining-batch-20261214.json` | `python generate_remaining_spec01.py` → remaining domain files + cumulative `batch-summary.json` |

Optional: `python _seed/build_seeds.py` rewrites both seed JSON files (then re-run both generators).

Do **not** invent `dual_pass` or product parity from RingRTC / libsignal probe PASS. Registration/messaging use **mock_pass** via `signal-backend-mock-v1` (`127.0.0.1:18773`); e2e calling remains **blocked**. After evidence regen, re-run `generate_remaining_spec01.py` to refresh the cumulative summary.

## Domains covered (128 / 128 first-version)

| Group | Evidence-priority units |
|---|---|
| libsignal / crypto | `libsignal-service`, `app/crypto` |
| RingRTC / WebRTC / media | `app/ringrtc`, `app/calls`, `app/webrtc`, `app/audio`, `app/video` |
| Backend mock_pass | `app/registration`, `app/registrationv3`, `app/messages`, `app/conversation`, `app/service`, `app/net`, `app/transport` → `signal-backend-mock-v1` |
| Remaining | All other first-version inventory units — `unverified` / `not_mapped` |

Each domain has regenerable `scope.json`, `behaviors.json`, `evidence.json`, `verdict.json`, and thin `src-01.json`.

## Honest evidence policy

| Topic | Status | Linked reports |
|---|---|---|
| libsignal FFI x86 / ARM / symbol check | **harmony_only** | `libsignal-sdk-x86-v9`, `libsignal-sdk-arm-v2`, `libsignal-native-x86-v1` |
| RingRTC capture / bidir / offer | **harmony_only** | `ringrtc-app-capture-v3d`, `ringrtc-app-bidir-v4`, `ringrtc-app-offer-v1` |
| ICE host / synthetic video / camera enum | **harmony_only** | `ringrtc-app-ice-v1`, `ringrtc-app-video-v3`, `ringrtc-app-camera-v1` |
| E2E Signal account calling / RTP / TURN | **blocked** | See `SIGNAL_RINGRTC_STATUS.md` |
| Controlled registration / messaging | **mock_pass** | `signal-backend-mock-v1` (`127.0.0.1:18773`); not dual_pass |
| Most product UI / storage / push / etc. | **unverified** / **not_mapped** | No product Harmony tree |

## Open gaps (high level)

- Scaffold `clients/signal-android` shared product Ability + real libsignal bridge
- Product client wiring to `signal-backend-mock-v1`; real Signal / calling-signaling still absent
- Camera pixels → RingRTC `VideoSource`; remote renderer; TURN; live RTP
- Variant lock before first formal Android/Harmony product builds

SRC-01 remains thin: source sets / flavors discoverable from inventory; **no** dependency-closure claim.

See per-domain `verdict.json` and cumulative `batch-summary.json` for ID lists and counts.
