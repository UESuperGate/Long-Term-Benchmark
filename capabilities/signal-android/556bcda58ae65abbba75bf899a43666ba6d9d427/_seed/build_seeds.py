#!/usr/bin/env python3
"""Build Signal v7.40.2 SPEC-01 evidence + remaining seed JSON files.

Honest rules:
  - Native controlled-service results are mock_pass; probes are not product parity.
  - Link real libsignal / RingRTC audit reports as harmony_only where they apply.
  - Preserve historical harness-only outcomes and mark e2e calling as blocked.
  - Remaining first-version domains: unverified / not_mapped.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
INV = json.loads(
    (
        ROOT
        / "audits/full_client_inventory_20261210/signal-android/v7.40.2/inventory.json"
    ).read_text(encoding="utf-8")
)
GAPS = json.loads(
    (
        ROOT / "audits/full_client_inventory_20261210/signal-android/migration-gaps.json"
    ).read_text(encoding="utf-8")
)
COV = json.loads(
    (ROOT / "clients/signal-android/provenance/coverage.json").read_text(encoding="utf-8")
)

COMMIT = "556bcda58ae65abbba75bf899a43666ba6d9d427"
TREE = INV["tree"]
REF = "v7.40.2"
VARIANT = "requires_explicit_variant_lock_before_build"

R = {
    "libsignal_x86": "audits/native_dependency_migration_20261210/libsignal-sdk-x86-v9/report.json",
    "libsignal_arm": "audits/native_dependency_migration_20261210/libsignal-sdk-arm-v2/report.json",
    "libsignal_native": "audits/native_dependency_migration_20261210/libsignal-native-x86-v1/report.json",
    "capture": "audits/native_dependency_migration_20261210/ringrtc-app-capture-v3d/report.json",
    "bidir": "audits/native_dependency_migration_20261210/ringrtc-app-bidir-v4/report.json",
    "offer": "audits/native_dependency_migration_20261210/ringrtc-app-offer-v1/report.json",
    "ice": "audits/native_dependency_migration_20261210/ringrtc-app-ice-v1/report.json",
    "video": "audits/native_dependency_migration_20261210/ringrtc-app-video-v3/report.json",
    "camera": "audits/native_dependency_migration_20261210/ringrtc-app-camera-v1/report.json",
}

PROBE_NOTE = (
    "Probe-only HAP under _sources/ringrtc-ohos-app-* or libsignal FFI build; "
    "NOT clients/signal-android product Harmony (scaffold only)."
)

inv_by = {u["id"]: u for u in INV["capabilityUnits"]}
gap_by = {u["unitId"]: u for u in GAPS["units"]}
first_ids = [u["id"] for u in COV["units"] if u.get("presentInFirstVersion")]


def symbols(unit_id: str, n: int = 6) -> list[str]:
    types = inv_by[unit_id].get("declaredTypes") or []
    return types[:n] if types else [unit_id.split("/")[-1]]


def beh(
    bid: str,
    entry: str,
    preconditions: list[str],
    actions: list[str],
    android_expected: str,
    observable: list[str],
    harmony_code: list[str] | None = None,
    failure: list[str] | None = None,
    delta: list[str] | None = None,
    mapping: str = "not_mapped",
) -> dict:
    return {
        "id": bid,
        "entry": entry,
        "preconditions": preconditions,
        "actions": actions,
        "androidExpected": android_expected,
        "observable": observable,
        "allowedSystemDelta": delta or [],
        "failureBranches": failure or [],
        "harmonyCode": harmony_code or [],
        "harmonyMapping": mapping,
    }


def ev(
    behavior_id: str,
    scenario_id: str,
    status: str,
    summary: str,
    *,
    android: list[str] | None = None,
    harmony: list[str] | None = None,
    limitation: str | None = None,
    blocker: str | None = None,
) -> dict:
    row = {
        "behaviorId": behavior_id,
        "scenarioId": scenario_id,
        "status": status,
        "androidReports": android or [],
        "harmonyReports": harmony or [],
        "summary": summary,
        "limitation": limitation,
    }
    if blocker:
        row["blocker"] = blocker
    return row


COMMON = {
    "schemaVersion": 1,
    "projectId": "signal-android",
    "androidRef": REF,
    "androidCommit": COMMIT,
    "androidTree": TREE,
    "androidVariant": VARIANT,
    "agentResult": False,
    "taskBindingsChanged": False,
    "reviewDate": "2026-12-14",
    "commonSrc01": {
        "androidVariant": VARIANT,
        "productFlavorsKnown": ["play", "website", "nightly", "canary", "spinner"],
        "buildTypesKnown": ["debug", "release", "benchmark"],
        "appModuleSourceSetsKnown": [
            "main",
            "jni",
            "canary",
            "release",
            "spinner",
            "website",
            "testShared",
        ],
        "sourceSetsNote": (
            "Inventory lists Signal modules under app/* and sibling libraries "
            "(libsignal-service, core-*, video/*, etc.). "
            "coverage.json variant remains requires_explicit_variant_lock_before_build — "
            "no locked shared-client Android variant yet. "
            "Full Gradle resolution, merged manifest, generated code, RingRTC/WebRTC/libsignal "
            "ABI closures are NOT claimed. Shared product Harmony client is not scaffolded."
        ),
        "baselinePath": "_sources/signal-baseline-v7402-complete",
        "inventoryPath": "audits/full_client_inventory_20261210/signal-android/v7.40.2/inventory.json",
        "knownFlagsDiscoverable": [
            "Android variant lock still requires_explicit_variant_lock_before_build in coverage ledger.",
            "libsignal 0.69.1 / RingRTC 2.50.3 / WebRTC OHOS probe builds exist under audits/native_dependency_migration_20261210/.",
            "No controlled Signal registration/messaging/calling-signaling backend on loopback (integration-env-20261214).",
            "Do not invent dual_pass or product parity from probe PASS.",
        ],
        "dependencyClosureClaimed": False,
    },
}


def add_historical_mock_evidence(domains: dict) -> None:
    report_path = "audits/native_dependency_migration_20261210/signal-backend-mock-v1/report.json"
    report = json.loads((ROOT / report_path).read_text(encoding="utf-8"))
    contract = json.loads((ROOT / report_path).with_name(report["contractTests"]).read_text(encoding="utf-8"))
    passed = {row["name"] for row in contract["tests"] if row["passed"]}
    # Retain the previously published scenario IDs and the original host-only scope.
    scenarios = {
        "app.conversation.open": ("conversation-open", "conversation_create_list"),
        "app.conversation.send": ("conversation-send", "ciphertext_blob_send"),
        "app.messages.send": ("messages-send", "ciphertext_blob_send"),
        "app.messages.receive": ("messages-receive", "ciphertext_blob_receive", "ciphertext_blob_ack_clears_inbox"),
        "app.net.request": ("net-request", "health"),
        "app.net.auth": ("net-auth", "whoami_auth"),
        "app.registration.primary": ("registration", "registration_session_create", "registration_code_request"),
        "app.registration.verify-code": ("registration-verify", "registration_verify_stub"),
        "app.registrationv3.primary": ("registrationv3", "registration_session_create", "registration_code_request"),
        "app.registrationv3.complete": ("registrationv3-complete", "account_create_after_verify"),
        "app.service.connect": ("service-connect", "whoami_auth"),
        "app.service.sync": ("service-sync", "independent_session_inbox_readback"),
        "app.transport.send": ("transport-send", "ciphertext_blob_send"),
        "app.transport.receive": ("transport-receive", "ciphertext_blob_receive", "ciphertext_blob_ack_clears_inbox"),
    }
    if not report["passed"] or not contract["passed"]:
        raise ValueError("Historical Signal mock contract did not pass")
    for unit in domains.values():
        evidence_by_id = {row["behaviorId"]: row for row in unit["evidence"]}
        for behavior in unit["behaviors"]:
            mapping = scenarios.get(behavior["id"])
            if not mapping:
                continue
            name, *checks = mapping
            if not set(checks) <= passed:
                raise ValueError(f"Missing historical mock contract checks for {behavior['id']}")
            names = ", ".join(checks)
            behavior["failureBranches"].append("Device recovery under mock service failure requires separate evidence.")
            scenario = evidence_by_id[behavior["id"]]
            scenario.update({
                "scenarioId": f"{name}-mock-v1", "status": "mock_pass",
                "summary": f"Historical host contract checks passed: {names}.",
                "limitation": "Host-side controlled service evidence only; no native client behavior implied.",
                "mockReports": [report_path], "mockService": report["mockService"],
            })
            scenario.pop("blocker", None)


def add_native_controlled_evidence(domains: dict) -> None:
    audit = "audits/native_dependency_migration_20261210"
    run = f"{audit}/signal-harmony-to-android-message-20261215-v4"
    protocol = f"{audit}/signal-rest-and-websocket-contract-20261215-v1/report.json"
    service = {
        "name": "signal-controlled-loopback",
        "kind": "http-and-websocket-mock",
        "endpoint": "https://127.0.0.1:18784",
        "implements": ["source-shaped verification", "atomic public registration bundles", "pre-key claim", "encrypted inbox and acknowledgement"],
    }
    registration = domains["app/registrationv3"]
    existing = registration["evidence"][1]
    existing.update({
        "status": "mock_pass", "summary": "Native clients complete controlled verification and atomic ACI and PNI registration.",
        "androidReports": [f"{audit}/signal-android-controlled-websocket-20261215-v1/report.json"],
        "harmonyReports": [f"{audit}/signal-registration-device-20261215-v2/report.json"],
        "mockReports": [protocol], "mockService": service, "androidVariant": "playProdDebug",
        "notes": "Native Android and Harmony device reports use the controlled registration service.",
        "limitation": "The local service supplies the verification code. Production challenges, transfers and recovery are outside this scenario.",
    })
    existing.pop("blocker", None)
    messages = domains["app/messages"]
    behavior_id = "app.messages.direct-text.harmony-to-android"
    if any(row["id"] == behavior_id for row in messages["behaviors"]):
        return
    messages["behaviors"].append(beh(
        behavior_id, "messages.receive", ["Two independently registered test accounts on the controlled service"],
        ["Claim Android public prekeys from Harmony", "Send encrypted text", "Open the Android message request"],
        "Pinned Android consumes the native encrypted Signal envelope and displays matching plaintext.",
        ["The service receives prekey ciphertext addressed to the Android account",
         "Android acknowledges the envelope and displays the exact sender text"],
        harmony_code=["clients/signal-android/harmony/entry/src/main/ets/platform/OutgoingSessions.ets"],
        mapping="partial",
    ))
    evidence = ev(
        behavior_id, "native-direct-harmony-to-android-controlled-v4", "mock_pass",
        "Harmony generated actual libsignal ciphertext. Android acknowledged it and displayed the exact text.",
        android=[f"{run}/report.json"], harmony=[f"{run}/harmony-sender/report.json"],
        limitation="Controlled service and one direction. Android replies and production service integration are separate scenarios.",
    )
    evidence.update({"mockReports": [protocol], "mockService": service, "androidVariant": "playProdDebug"})
    messages["evidence"].append(evidence)

    roundtrip = f"{audit}/signal-android-harmony-roundtrip-20261215-v6"
    android_path = f"{roundtrip}/report.json"
    harmony_path = f"{roundtrip}/harmony-sender/report.json"
    android = json.loads((ROOT / android_path).read_text(encoding="utf-8"))
    harmony = json.loads((ROOT / harmony_path).read_text(encoding="utf-8"))
    binding = json.loads((ROOT / f"{audit}/signal-profile-key-source-binding-20261215-v2.json").read_text(encoding="utf-8"))
    if not (
        android["passed"] and harmony["passed"] and binding["passed"]
        and android["uninstalled"] and harmony["uninstalled"]
        and android["controlledService"] and harmony["controlledService"]
        and android["androidCommit"] == COMMIT and android["variant"] == "playProdDebug"
        and harmony["artifact"]["sha256"] == binding["fixtureArtifact"]["sha256"]
        and android["checks"]["androidDisplayedDecryptedHarmonyMessage"]
        and android["checks"]["androidAcceptedHarmonyMessageRequest"]
        and android["checks"]["androidSubmittedEncryptedEnvelopeToHarmony"]
        and harmony["checks"]["harmonyDecryptedAndAcknowledgedAndroidReplyAfterRestart"]
        and harmony["checks"]["androidUsedExistingHarmonySessionWithoutNewPrekeys"]
        and harmony["checks"]["harmonyRestoredAndroidReplyFromEncryptedStorage"]
    ):
        raise ValueError("Signal direct-text roundtrip evidence is incomplete or does not match the staged build")
    behavior_id = "app.messages.direct-text.android-reply"
    messages["behaviors"].append(beh(
        behavior_id, "messages.receive", ["Two native clients registered on the controlled service",
                                          "Harmony sent encrypted direct text to Android"],
        ["Accept the original Android message request and send a native reply", "Restart Harmony and receive the reply",
         "Restart Harmony again and reopen the local inbox"],
        "The pinned Android client replies on the existing session after accepting the request.",
        ["Harmony displays and acknowledges the exact Android reply",
         "The reply remains visible after a second cold start without fetching the inbox again",
         "The existing session uses no additional Harmony one-time prekeys"],
        harmony_code=["clients/signal-android/harmony/entry/src/main/ets/platform/IncomingMessages.ets",
                      "clients/signal-android/harmony/entry/src/main/ets/platform/SignalSessionStore.ets"],
        mapping="partial",
    ))
    evidence = ev(
        behavior_id, "native-direct-android-reply-controlled-v6", "mock_pass",
        "Pinned Android and Harmony exchanged real libsignal messages in both directions. Harmony decrypted, acknowledged, "
        "and restored the exact Android reply after cold start; no additional Harmony prekeys were used.",
        android=[android_path], harmony=[harmony_path],
        limitation="One direct-text session through the controlled service. Production service, attachments, and other message processors remain open.",
    )
    evidence.update({"mockReports": [protocol], "mockService": service, "androidVariant": "playProdDebug"})
    messages["evidence"].append(evidence)


def evidence_domains() -> dict:
    domains: dict[str, dict] = {}

    # --- libsignal native ---
    domains["libsignal-service"] = {
        "group": "transport",
        "inclusionRationale": (
            "First-version protocol/service library; libsignal FFI OHOS builds exist as "
            "harmony_only probes. Product messaging / account integration blocked "
            "(no shared client + no controlled backend)."
        ),
        "entryIds": [
            "libsignal.ffi-build",
            "libsignal.native-check",
            "libsignal.product-messaging",
        ],
        "androidSymbols": symbols("libsignal-service"),
        "harmonyProductionCode": [],
        "behaviors": [
            beh(
                "libsignal-service.ffi.x86-build",
                "libsignal.ffi-build",
                ["OHOS x86_64 Rust/OH toolchain"],
                ["build libsignal_ffi.so for x86_64-unknown-linux-ohos"],
                "Upstream libsignal used by Signal Android protocol stack.",
                ["libsignal_ffi.so artifact produced"],
                mapping="probe_only",
            ),
            beh(
                "libsignal-service.ffi.arm-build",
                "libsignal.ffi-build",
                ["OHOS aarch64 Rust/OH toolchain"],
                ["build libsignal_ffi.so for aarch64-unknown-linux-ohos"],
                "Upstream libsignal ARM64 ABI for device targets.",
                ["ARM64 libsignal_ffi.so artifact produced"],
                mapping="probe_only",
            ),
            beh(
                "libsignal-service.native.symbol-check",
                "libsignal.native-check",
                ["built libsignal_ffi.so"],
                ["load and verify exported FFI symbols / smoke vector"],
                "Native symbols required by Java/Kotlin bridge present.",
                ["symbol check PASS"],
                mapping="probe_only",
            ),
            beh(
                "libsignal-service.product.messaging",
                "libsignal.product-messaging",
                ["registered Signal accounts", "controlled message service"],
                ["encrypt/send/receive via product client using libsignal"],
                "End-to-end encrypted message path through Signal product.",
                ["ciphertext round-trip verified on both ends"],
                failure=["no backend", "no product Harmony client"],
            ),
        ],
        "evidence": [
            ev(
                "libsignal-service.ffi.x86-build",
                "libsignal-sdk-x86-v9",
                "harmony_only",
                "libsignal SDK OHOS x86_64 build PASS (probe; not product client).",
                harmony=[R["libsignal_x86"]],
                limitation=PROBE_NOTE,
            ),
            ev(
                "libsignal-service.ffi.arm-build",
                "libsignal-sdk-arm-v2",
                "harmony_only",
                "libsignal SDK OHOS ARM64 build PASS (compile/link; not on-device product).",
                harmony=[R["libsignal_arm"]],
                limitation=PROBE_NOTE,
            ),
            ev(
                "libsignal-service.native.symbol-check",
                "libsignal-native-x86-v1",
                "harmony_only",
                "Native x86 symbol/vector check PASS against built FFI.",
                harmony=[R["libsignal_native"]],
                limitation=PROBE_NOTE,
            ),
            ev(
                "libsignal-service.product.messaging",
                "libsignal-product-messaging-blocked",
                "blocked",
                "Product messaging with libsignal blocked: no shared Signal Harmony client and no controlled backend.",
                blocker="no-controlled-signal-backend; product-client-missing",
                limitation="FFI build ≠ product session/messaging.",
            ),
        ],
    }

    domains["app/crypto"] = {
        "group": "security",
        "inclusionRationale": (
            "Crypto unit depends on libsignal; FFI probes are harmony_only. "
            "Product session encrypt/decrypt unverified (no client)."
        ),
        "entryIds": ["crypto.libsignal-bridge", "crypto.session-encrypt"],
        "androidSymbols": symbols("app/crypto"),
        "harmonyProductionCode": [],
        "behaviors": [
            beh(
                "app.crypto.libsignal-bridge",
                "crypto.libsignal-bridge",
                ["libsignal FFI available"],
                ["bridge crypto primitives used by Signal Android crypto package"],
                "Crypto package can call libsignal for protocol ops.",
                ["bridge callable in probe or product"],
                mapping="probe_only",
            ),
            beh(
                "app.crypto.session-encrypt",
                "crypto.session-encrypt",
                ["registered accounts", "established session"],
                ["encrypt and decrypt a product message"],
                "Session encrypt/decrypt matches Android Signal semantics.",
                ["plaintext recovered after dual-end exchange"],
            ),
        ],
        "evidence": [
            ev(
                "app.crypto.libsignal-bridge",
                "crypto-libsignal-ffi-harmony",
                "harmony_only",
                "libsignal FFI availability evidenced by OHOS SDK builds; no product crypto bridge in shared client.",
                harmony=[R["libsignal_x86"], R["libsignal_native"]],
                limitation=PROBE_NOTE,
            ),
            ev(
                "app.crypto.session-encrypt",
                "crypto-session-unverified",
                "unverified",
                "No product Harmony crypto session path; dual encrypt/decrypt not run.",
            ),
        ],
    }

    # --- RingRTC / calling probes ---
    domains["app/ringrtc"] = {
        "group": "communication",
        "inclusionRationale": (
            "RingRTC OHOS probe suite (capture/bidir/offer) is harmony_only. "
            "E2E Signal account calling remains blocked."
        ),
        "entryIds": [
            "ringrtc.capture",
            "ringrtc.bidir",
            "ringrtc.offer",
            "ringrtc.e2e-call",
        ],
        "androidSymbols": symbols("app/ringrtc"),
        "harmonyProductionCode": [],
        "behaviors": [
            beh(
                "app.ringrtc.audio.capture",
                "ringrtc.capture",
                ["OHAudio permissions on device/emulator"],
                ["start RingRTC capture probe"],
                "Microphone capture available for calling stack.",
                ["capture frames/buffers observed"],
                mapping="probe_only",
            ),
            beh(
                "app.ringrtc.audio.bidir",
                "ringrtc.bidir",
                ["capture + playback devices"],
                ["run concurrent input/output call-pattern probe"],
                "Bidirectional audio path for call pattern.",
                ["concurrent in/out without process death"],
                mapping="probe_only",
            ),
            beh(
                "app.ringrtc.sdp.offer-answer",
                "ringrtc.offer",
                ["RingRTC PeerConnection factory"],
                ["createOffer / setLocal / setRemote / createAnswer"],
                "SDP offer/answer exchange works for audio call setup.",
                ["local/remote descriptions applied"],
                mapping="probe_only",
            ),
            beh(
                "app.ringrtc.e2e.account-call",
                "ringrtc.e2e-call",
                ["two Signal accounts", "calling signaling service", "product clients"],
                ["place and answer real Signal call"],
                "Full Signal call with account signaling and RTP media.",
                ["connected call with media"],
                failure=["no signaling", "no product client"],
            ),
        ],
        "evidence": [
            ev(
                "app.ringrtc.audio.capture",
                "ringrtc-app-capture-v3d",
                "harmony_only",
                "OHAudio capture probe PASS (capture-v3d).",
                harmony=[R["capture"]],
                limitation=PROBE_NOTE + " Not product calling UI.",
            ),
            ev(
                "app.ringrtc.audio.bidir",
                "ringrtc-app-bidir-v4",
                "harmony_only",
                "Concurrent capture+playback bidir probe PASS (bidir-v4).",
                harmony=[R["bidir"]],
                limitation=PROBE_NOTE,
            ),
            ev(
                "app.ringrtc.sdp.offer-answer",
                "ringrtc-app-offer-v1",
                "harmony_only",
                "Audio createOffer/setLocal/setRemote/createAnswer PASS (offer-v1).",
                harmony=[R["offer"]],
                limitation="Does not prove ICE, RTP, or Signal signaling.",
            ),
            ev(
                "app.ringrtc.e2e.account-call",
                "ringrtc-e2e-calling-blocked",
                "blocked",
                "E2E Signal account calling blocked: no product client, no controlled calling signaling, probe ≠ product.",
                blocker="e2e-calling-blocked; product-client-missing; no-controlled-signal-backend",
                limitation="See SIGNAL_RINGRTC_STATUS.md remaining blockers.",
            ),
        ],
    }

    domains["app/calls"] = {
        "group": "communication",
        "inclusionRationale": (
            "Product Calls UI/domain; ICE host probe is harmony_only under webrtc stack. "
            "Account call UX and signaling blocked."
        ),
        "entryIds": ["calls.ui-place", "calls.e2e-signaling"],
        "androidSymbols": symbols("app/calls"),
        "harmonyProductionCode": [],
        "behaviors": [
            beh(
                "app.calls.ui.place-answer",
                "calls.ui-place",
                ["product Call UI", "registered accounts"],
                ["place call", "answer", "hang up"],
                "Call UI lifecycle matches Signal Android.",
                ["ringing → connected → ended"],
            ),
            beh(
                "app.calls.e2e.signaling",
                "calls.e2e-signaling",
                ["calling signaling service"],
                ["exchange call offer/answer via Signal account signaling"],
                "Call signaling completes across devices.",
                ["remote peer notified and answers"],
                failure=["backend absent"],
            ),
        ],
        "evidence": [
            ev(
                "app.calls.ui.place-answer",
                "calls-ui-unverified",
                "unverified",
                "No shared Signal Calls UI on Harmony; not_mapped.",
            ),
            ev(
                "app.calls.e2e.signaling",
                "calls-e2e-signaling-blocked",
                "blocked",
                "Controlled calling-signaling backend absent; product client missing.",
                blocker="e2e-calling-blocked; no-controlled-signal-backend; product-client-missing",
            ),
        ],
    }

    domains["app/webrtc"] = {
        "group": "communication",
        "inclusionRationale": (
            "WebRTC/RingRTC ICE + synthetic video probes are harmony_only. "
            "TURN / remote peer / RTP media / e2e call blocked."
        ),
        "entryIds": ["webrtc.ice-host", "webrtc.video-synthetic", "webrtc.e2e-rtp"],
        "androidSymbols": symbols("app/webrtc"),
        "harmonyProductionCode": [],
        "behaviors": [
            beh(
                "app.webrtc.ice.host-local",
                "webrtc.ice-host",
                ["same-process PeerConnections"],
                ["gather host candidates", "connect ICE"],
                "ICE reaches Connected for applicable network path.",
                ["ICE Connected"],
                mapping="probe_only",
            ),
            beh(
                "app.webrtc.video.synthetic-track",
                "webrtc.video-synthetic",
                ["VideoSource available"],
                ["push synthetic I420 frames into video track with audio SDP"],
                "Video track accepted in SDP/offer path.",
                ["synthetic frames accepted"],
                mapping="probe_only",
            ),
            beh(
                "app.webrtc.e2e.rtp-media",
                "webrtc.e2e-rtp",
                ["remote peer", "TURN if needed", "product clients"],
                ["send/receive real RTP audio/video across devices"],
                "RTP media path with encode/decode on live ICE transport.",
                ["remote media rendered"],
                failure=["TURN absent", "camera pixels absent"],
            ),
        ],
        "evidence": [
            ev(
                "app.webrtc.ice.host-local",
                "ringrtc-app-ice-v1",
                "harmony_only",
                "Same-process host ICE → Connected PASS (ice-v1). turn=false; not remote peer.",
                harmony=[R["ice"]],
                limitation="Host/local only; ≠ TURN/NAT/remote RTP.",
            ),
            ev(
                "app.webrtc.video.synthetic-track",
                "ringrtc-app-video-v3",
                "harmony_only",
                "Audio+video SDP + synthetic I420 into VideoSource PASS (video-v3).",
                harmony=[R["video"]],
                limitation="Synthetic frames only; not camera pixels or remote renderer.",
            ),
            ev(
                "app.webrtc.e2e.rtp-media",
                "webrtc-e2e-rtp-blocked",
                "blocked",
                "E2E RTP / TURN / remote peer / product call blocked per SIGNAL_RINGRTC_STATUS.",
                blocker="e2e-calling-blocked; rtp-media-unproven; product-client-missing",
                limitation="ICE Connected ≠ media; camera→VideoSource still open.",
            ),
        ],
    }

    domains["app/audio"] = {
        "group": "media",
        "inclusionRationale": (
            "Audio capture/bidir RingRTC probes apply as harmony_only. "
            "Product voice-note / call audio UX unverified."
        ),
        "entryIds": ["audio.capture-probe", "audio.product-voice"],
        "androidSymbols": symbols("app/audio"),
        "harmonyProductionCode": [],
        "behaviors": [
            beh(
                "app.audio.ringrtc.capture-bidir",
                "audio.capture-probe",
                ["OHAudio devices"],
                ["run capture and bidir probes"],
                "Audio capture and concurrent IO available for Signal audio features.",
                ["capture+bidir PASS"],
                mapping="probe_only",
            ),
            beh(
                "app.audio.product.voice-note",
                "audio.product-voice",
                ["product client", "conversation"],
                ["record and send voice note", "playback"],
                "Voice note record/send/play matches Android.",
                ["waveform/playback correct"],
            ),
        ],
        "evidence": [
            ev(
                "app.audio.ringrtc.capture-bidir",
                "audio-ringrtc-capture-bidir",
                "harmony_only",
                "RingRTC capture-v3d + bidir-v4 PASS as audio stack probes.",
                harmony=[R["capture"], R["bidir"]],
                limitation=PROBE_NOTE,
            ),
            ev(
                "app.audio.product.voice-note",
                "audio-product-unverified",
                "unverified",
                "Product voice-note path not_mapped; no shared Harmony client.",
            ),
        ],
    }

    domains["app/video"] = {
        "group": "media",
        "inclusionRationale": (
            "Camera enumerate + synthetic video probes are harmony_only. "
            "Camera pixels → VideoSource and e2e video call blocked/unverified."
        ),
        "entryIds": ["video.camera-enum", "video.synthetic", "video.camera-frames"],
        "androidSymbols": symbols("app/video"),
        "harmonyProductionCode": [],
        "behaviors": [
            beh(
                "app.video.camera.enumerate",
                "video.camera-enum",
                ["OH Camera permission"],
                ["enumerate cameras", "open/close devices"],
                "Camera devices discoverable for video calls.",
                ["devices listed", "open/close succeeds"],
                mapping="probe_only",
            ),
            beh(
                "app.video.synthetic.track",
                "video.synthetic",
                ["VideoSource"],
                ["feed synthetic I420 into calling video track"],
                "Video track can accept frames for SDP/media path.",
                ["synthetic track active"],
                mapping="probe_only",
            ),
            beh(
                "app.video.camera.frames-to-videosource",
                "video.camera-frames",
                ["camera preview callbacks", "XComponent/ImageReceiver"],
                ["pipe real camera pixels into RingRTC VideoSource"],
                "Live camera frames drive the video call track.",
                ["camera pixels encoded"],
                failure=["preview callbacks missing"],
            ),
        ],
        "evidence": [
            ev(
                "app.video.camera.enumerate",
                "ringrtc-app-camera-v1",
                "harmony_only",
                "OH Camera enumerate + open/close PASS (camera-v1).",
                harmony=[R["camera"]],
                limitation="No preview frames / XComponent / camera→VideoSource.",
            ),
            ev(
                "app.video.synthetic.track",
                "ringrtc-app-video-v3-for-video",
                "harmony_only",
                "Synthetic video track PASS (video-v3).",
                harmony=[R["video"]],
                limitation="Synthetic only.",
            ),
            ev(
                "app.video.camera.frames-to-videosource",
                "video-camera-frames-blocked",
                "blocked",
                "Real camera frame callbacks into VideoSource still open; e2e video call blocked.",
                blocker="camera-pixels-to-videosource-blocked; e2e-calling-blocked",
                limitation="Documented in SIGNAL_RINGRTC_STATUS.md.",
            ),
        ],
    }

    # --- Controlled backend absent ---
    backend_units = [
        (
            "app/registration",
            "security",
            "Phone / numberless registration requires controlled Signal registration service.",
            ["registration.start", "registration.verify"],
            "registration.primary",
            "registration.verify-code",
        ),
        (
            "app/registrationv3",
            "security",
            "Registration v3 flow requires controlled registration backend.",
            ["registrationv3.start", "registrationv3.complete"],
            "registrationv3.primary",
            "registrationv3.complete",
        ),
        (
            "app/messages",
            "communication",
            "Encrypted messaging requires controlled message service + product client.",
            ["messages.send", "messages.receive"],
            "messages.send",
            "messages.receive",
        ),
        (
            "app/conversation",
            "communication",
            "Conversation UX depends on messaging backend and local encrypted store.",
            ["conversation.open", "conversation.send"],
            "conversation.open",
            "conversation.send",
        ),
        (
            "app/service",
            "transport",
            "SignalService / websocket / push service layer needs controlled backend.",
            ["service.connect", "service.sync"],
            "service.connect",
            "service.sync",
        ),
        (
            "app/net",
            "transport",
            "Network/API layer to Signal services blocked without controlled endpoints.",
            ["net.request", "net.auth"],
            "net.request",
            "net.auth",
        ),
        (
            "app/transport",
            "transport",
            "Transport / envelope delivery blocked without controlled messaging backend.",
            ["transport.send", "transport.receive"],
            "transport.send",
            "transport.receive",
        ),
    ]

    for uid, group, rationale, entries, b1, b2 in backend_units:
        short = uid.split("/")[-1]
        domains[uid] = {
            "group": group,
            "inclusionRationale": rationale
            + " Marked blocked (no-controlled-signal-backend; product-client-missing).",
            "entryIds": entries,
            "androidSymbols": symbols(uid),
            "harmonyProductionCode": [],
            "behaviors": [
                beh(
                    f"{uid.replace('/', '.')}.{b1.split('.')[-1]}",
                    entries[0],
                    ["controlled Signal backend", "test accounts"],
                    ["exercise primary production path"],
                    f"Upstream Signal Android {short} behavior.",
                    ["path completes against controlled service"],
                    failure=["backend absent"],
                ),
                beh(
                    f"{uid.replace('/', '.')}.{b2.split('.')[-1]}",
                    entries[1] if len(entries) > 1 else entries[0],
                    ["prior step succeeded"],
                    ["complete secondary / verify path"],
                    f"Upstream Signal Android {short} secondary path.",
                    ["verified or synced state"],
                    failure=["backend absent"],
                ),
            ],
            "evidence": [
                ev(
                    f"{uid.replace('/', '.')}.{b1.split('.')[-1]}",
                    f"{short}-backend-blocked",
                    "blocked",
                    (
                        f"`{uid}` blocked: no controlled Signal registration/messaging backend "
                        "(integration-env-20261214 signal-controlled-backend) and no shared product client."
                    ),
                    blocker="no-controlled-signal-backend; product-client-missing",
                    limitation="Do not invent dual_pass from libsignal/RingRTC probes.",
                ),
                ev(
                    f"{uid.replace('/', '.')}.{b2.split('.')[-1]}",
                    f"{short}-backend-blocked-secondary",
                    "blocked",
                    f"`{uid}` secondary path blocked for same backend/client absence.",
                    blocker="no-controlled-signal-backend; product-client-missing",
                ),
            ],
        }

    add_historical_mock_evidence(domains)
    add_native_controlled_evidence(domains)
    return domains


CATEGORY_TO_GROUP = {
    "shell": "shell",
    "storage": "storage",
    "foundation": "foundation",
    "media": "media",
    "support_analytics": "support_analytics",
    "platform": "platform",
    "security": "security",
    "communication": "communication",
    "reading": "reading",
    "location": "location",
    "transport": "transport",
}


def group_for(unit_id: str) -> str:
    gap = gap_by.get(unit_id) or {}
    cat = gap.get("category") or "foundation"
    return CATEGORY_TO_GROUP.get(cat, "foundation")


def remaining_stub(unit_id: str) -> dict:
    slug = unit_id.replace("/", ".")
    short = unit_id.split("/")[-1]
    types = symbols(unit_id, 4)
    return {
        "group": group_for(unit_id),
        "inclusionRationale": (
            f"First-version inventory unit `{unit_id}`; included for SPEC-01 completeness. "
            "No shared Signal product Harmony client — harmonyMapping=not_mapped. "
            "No dual_pass claimed without linked native_dependency_migration reports."
        ),
        "entryIds": [f"{short}.entry", f"{short}.regression"],
        "androidSymbols": types,
        "harmonyProductionCode": [],
        "behaviors": [
            beh(
                f"{slug}.primary.entry",
                f"{short}.entry",
                [
                    "v7.40.2 Android install with locked variant (when available)",
                    "applicable account/state",
                ],
                [
                    "reach Android production entry for this unit",
                    "exercise primary user-visible or system path",
                ],
                "Upstream Signal Android behavior for this module's primary entry.",
                ["entry reachable or documented system trigger"],
            ),
            beh(
                f"{slug}.failure.recovery",
                f"{short}.regression",
                ["primary path available"],
                ["force failure/deny/offline as applicable", "recover"],
                "Failure and recovery match upstream semantics.",
                ["error surfaced", "recovery or documented hard-stop"],
            ),
            beh(
                f"{slug}.harmony.mapping",
                f"{short}.entry",
                ["shared-client Harmony build"],
                ["locate Harmony production mapping"],
                "Mapped Harmony production code exists or explicit not_mapped note.",
                ["mapping documented as not_mapped until product client exists"],
            ),
        ],
        "evidence": [
            ev(
                f"{slug}.primary.entry",
                f"{short}-primary-unverified",
                "unverified",
                f"No dual-native evidence pack linked yet for `{unit_id}`; product client absent.",
            ),
            ev(
                f"{slug}.failure.recovery",
                f"{short}-recovery-unverified",
                "unverified",
                f"Failure/recovery unverified for `{unit_id}`.",
            ),
            ev(
                f"{slug}.harmony.mapping",
                f"{short}-mapping-not-mapped",
                "unverified",
                f"Harmony mapping not_mapped for `{unit_id}` (clients/signal-android provenance scaffold only).",
            ),
        ],
    }


def attachment_domain() -> dict:
    audit = "audits/native_dependency_migration_20261210"
    run = f"{audit}/signal-android-harmony-attachment-20261215-v3"
    android_path = f"{run}/report.json"
    harmony_path = f"{run}/harmony-sender/report.json"
    android = json.loads((ROOT / android_path).read_text(encoding="utf8"))
    harmony = json.loads((ROOT / harmony_path).read_text(encoding="utf8"))
    binding = json.loads((ROOT / f"{audit}/signal-attachment-cache-source-binding-20261215-v1.json").read_text(encoding="utf8"))
    if not (android["passed"] and harmony["passed"] and binding["passed"]
            and android["controlledService"] and harmony["controlledService"]
            and android["androidCommit"] == COMMIT and android["variant"] == "playProdDebug"
            and android["uninstalled"] and harmony["uninstalled"] and android["fixtureDocumentCleaned"]
            and android["checks"]["androidSelectedDocumentUsingNativePicker"]
            and android["checks"]["androidUploadedOpaqueAttachmentBytes"]
            and harmony["checks"]["harmonyFetchedAndAuthenticatedAndroidAttachment"]
            and harmony["checks"]["harmonyReopenedAttachmentFromEncryptedCacheWithoutRedownload"]
            and harmony["artifact"]["sha256"] == binding["fixtureArtifact"]["sha256"]
            and harmony["attachmentTransfer"]["ciphertextSha256"] == android["attachmentTransfer"]["ciphertextSha256"]
            and harmony["attachmentTransfer"]["observedPlaintextSha256"] == android["attachmentTransfer"]["fixturePlaintextSha256"]):
        raise ValueError("Signal native attachment evidence is incomplete or does not match the tested file")
    domain = remaining_stub("app/attachments")
    paths = ["clients/signal-android/harmony/entry/src/main/ets/platform/SignalAttachment.ets",
             "clients/signal-android/harmony/entry/src/main/ets/platform/IncomingMessages.ets"]
    domain["inclusionRationale"] = "The fixed Android client supports attachment transport, storage and viewer interaction."
    domain["harmonyProductionCode"] = paths
    behavior_id = "app.attachments.direct-file.android-to-harmony"
    domain["behaviors"].append(beh(
        behavior_id, "attachments.entry", ["Native clients use the controlled Signal service and CDN"],
        ["Select a test document in Android's native picker and send it", "Open the received attachment in Harmony",
         "Cold-start Harmony and reopen the cached attachment"],
        "The pinned Android client uploads encrypted attachment data and sends its pointer inside an encrypted message.",
        ["Upload and download ciphertext digests match", "Original and rendered plaintext digests match",
         "The second preview performs no additional download"],
        harmony_code=paths, mapping="partial",
    ))
    record = ev(behavior_id, "native-android-file-to-harmony-controlled-cdn-v3", "mock_pass",
                "Android uploaded the encrypted file. Harmony authenticated, previewed and reopened the file from encrypted storage.",
                android=[android_path], harmony=[harmony_path],
                limitation="Direct text document and controlled CDN only. Streaming and production CDN remain open.")
    record.update({"mockReports": [android_path], "androidVariant": "playProdDebug",
                   "mockService": {"name": "signal-controlled-loopback-cdn", "kind": "stateful-cdn2-fixture",
                                   "endpoint": "https://127.0.0.1:18784",
                                   "implements": ["authenticated attachment form", "resumable byte ranges", "opaque attachment download"]}})
    domain["evidence"].append(record)

    roundtrip = f"{audit}/signal-native-file-roundtrip-20261215-v7"
    returned_android_path = f"{roundtrip}/report.json"
    returned_harmony_path = f"{roundtrip}/harmony-sender/report.json"
    roundtrip_binding_path = f"{audit}/signal-attachment-only-content-source-binding-20261215-v1.json"
    returned_android = json.loads((ROOT / returned_android_path).read_text(encoding="utf8"))
    returned_harmony = json.loads((ROOT / returned_harmony_path).read_text(encoding="utf8"))
    roundtrip_binding = json.loads((ROOT / roundtrip_binding_path).read_text(encoding="utf8"))
    sent_content = (ROOT / roundtrip / "ltb-signal-native-attachment.txt").read_bytes()
    saved_content = (ROOT / roundtrip / "android-received-return.txt").read_bytes()
    fixture_digest = hashlib.sha256(sent_content).hexdigest()
    if not (returned_android["passed"] and returned_harmony["passed"]
            and returned_android["controlledService"] and returned_harmony["controlledService"]
            and returned_android["androidCommit"] == COMMIT and returned_android["variant"] == "playProdDebug"
            and returned_android["apkSha256"] == android["apkSha256"]
            and returned_android["fixtureDocumentCleaned"] and returned_harmony["savedFixtureCleaned"]
            and returned_android["uninstalled"] and returned_harmony["uninstalled"]
            and returned_harmony["checks"]["harmonyReturnedFileThroughNativePicker"]
            and returned_harmony["checks"]["harmonySystemSavePreservedOriginalBytes"]
            and returned_android["checks"]["androidDisplayedReturnedNativeFile"]
            and returned_android["checks"]["androidExportedReturnedAttachmentWithExactBytes"]
            and roundtrip_binding["comparedInputs"] == roundtrip_binding["matchedInputs"] + 1
            and roundtrip_binding["allowedDifference"] == "entry/src/main/ets/platform/RegistrationProfile.ets"
            and returned_harmony["artifact"] == roundtrip_binding["isolatedArtifact"]
            and sent_content and sent_content == saved_content
            and returned_android["attachmentTransfer"]["fixturePlaintextSha256"] == fixture_digest
            and returned_harmony["attachmentTransfer"]["savedFileSha256"] == fixture_digest
            and returned_android["returnedAttachment"]["nativeExportSha256"] == fixture_digest
            and returned_android["returnedAttachment"]["ciphertextSha256"]
            != returned_android["attachmentTransfer"]["ciphertextSha256"]):
        raise ValueError("Signal native attachment return evidence does not match the tested file and builds")

    large_run = f"{audit}/signal-large-file-roundtrip-20261215-v3"
    large_android_path = f"{large_run}/report.json"
    large_harmony_path = f"{large_run}/harmony-sender/report.json"
    large_android = json.loads((ROOT / large_android_path).read_text(encoding="utf8"))
    large_harmony = json.loads((ROOT / large_harmony_path).read_text(encoding="utf8"))
    large_binding = json.loads((ROOT / f"{audit}/signal-attachment-inbound-stream-source-binding-20261215-v2.json").read_text(encoding="utf8"))
    original_large = (ROOT / large_run / "ltb-signal-native-attachment.txt").read_bytes()
    returned_large = (ROOT / large_run / "android-received-return.txt").read_bytes()
    large_digest = hashlib.sha256(original_large).hexdigest()
    chunk_sizes = large_android["returnedAttachment"]["committedChunkSizes"]
    if not (large_android["passed"] and large_harmony["passed"] and large_binding["passed"]
            and large_android["controlledService"] and large_harmony["controlledService"]
            and large_android["androidCommit"] == COMMIT and large_android["variant"] == "playProdDebug"
            and large_android["apkSha256"] == returned_android["apkSha256"]
            and large_harmony["artifact"] == large_binding["isolatedArtifact"]
            and large_harmony["checks"]["harmonyReopenedAttachmentFromEncryptedCacheWithoutRedownload"]
            and large_harmony["checks"]["harmonyReturnedFileThroughNativePicker"]
            and large_android["checks"]["harmonyNativeUploadCommittedBoundedRanges"]
            and large_android["checks"]["androidExportedReturnedAttachmentWithExactBytes"]
            and large_android["uninstalled"] and large_harmony["uninstalled"]
            and large_android["fixtureDocumentCleaned"] and large_harmony["savedFixtureCleaned"]
            and len(original_large) == 9_360_093 and original_large == returned_large
            and large_android["attachmentTransfer"]["fixturePlaintextSha256"] == large_digest
            and large_android["returnedAttachment"]["nativeExportSha256"] == large_digest
            and large_harmony["attachmentTransfer"]["savedFileSha256"] == large_digest
            and chunk_sizes == [1024 * 1024] * 9 + [390960]
            and sum(chunk_sizes) == large_android["returnedAttachment"]["ciphertextBytes"]):
        raise ValueError("Signal large native attachment return evidence does not match the tested file and build")

    send_paths = [*paths,
                  "clients/signal-android/harmony/entry/src/main/ets/platform/OutgoingSessions.ets",
                  "clients/signal-android/harmony/entry/src/main/ets/platform/RegistrationTransport.ets",
                  "clients/signal-android/harmony/entry/src/main/ets/pages/ControlledRegistration.ets"]
    domain["harmonyProductionCode"] = send_paths
    return_id = "app.attachments.direct-file.harmony-to-android"
    domain["behaviors"].append(beh(
        return_id, "attachments.entry", ["Native clients use the controlled Signal service and CDN"],
        ["Save the received document with the Harmony system picker", "Select the saved document and send it from Harmony",
         "Open the original Android message menu and save the returned document"],
        "The pinned Android client decrypts the returned attachment and exports the original document bytes.",
        ["The two uploads have different ciphertext digests", "Both native exports match the original document bytes"],
        harmony_code=send_paths, mapping="partial",
    ))
    return_evidence = ev(return_id, "native-harmony-file-to-android-controlled-cdn-v7", "mock_pass",
                         "Harmony streamed and exported a 9,360,093-byte document, reopened it without downloading after restart, and returned it in 10 upload ranges. Android saved the original bytes.",
                         android=[returned_android_path, large_android_path], harmony=[returned_harmony_path, large_harmony_path],
                         limitation="Direct text documents over the controlled CDN. Production CDN and other attachment types remain open.")
    return_evidence.update({"mockReports": [returned_android_path, large_android_path], "androidVariant": "playProdDebug",
                            "mockService": record["mockService"]})
    domain["evidence"].append(return_evidence)
    return domain


def main() -> None:
    evidence = evidence_domains()
    evidence["app/attachments"] = attachment_domain()
    missing_ev = [u for u in evidence if u not in set(first_ids)]
    if missing_ev:
        raise SystemExit(f"evidence units not in first-version: {missing_ev}")

    remaining_ids = [u for u in first_ids if u not in evidence]
    remaining = {uid: remaining_stub(uid) for uid in remaining_ids}

    evidence_seed = {
        **COMMON,
        "batchId": "signal-v7402-evidence-20261214",
        "domains": evidence,
    }
    remaining_seed = {
        **COMMON,
        "batchId": "signal-v7402-remaining-20261214",
        "domains": remaining,
    }

    (HERE / "evidence-batch-20261214.json").write_text(
        json.dumps(evidence_seed, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    (HERE / "remaining-batch-20261214.json").write_text(
        json.dumps(remaining_seed, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    # quick status tallies for author feedback
    def tally(domains: dict) -> dict:
        from collections import Counter

        c = Counter()
        for d in domains.values():
            for e in d["evidence"]:
                c[e["status"]] += 1
            c["behaviors"] += len(d["behaviors"])
            c["domains"] += 1
        return dict(c)

    print(
        json.dumps(
            {
                "evidenceDomains": len(evidence),
                "remainingDomains": len(remaining),
                "total": len(evidence) + len(remaining),
                "expectedFirst": len(first_ids),
                "evidenceStatusTally": tally(evidence),
                "remainingStatusTally": tally(remaining),
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
