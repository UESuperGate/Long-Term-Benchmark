"""Stage 5: Assemble auditable BENCH-01 4-way calibration dossiers for WIKI-04, EX-05, EX-15, EX-16, EX-17, and Signal-07."""
from __future__ import annotations

import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "audits/full_client_tasks_20261217"


def inspect_report(rel: str) -> dict:
    p = ROOT / rel
    assert p.exists(), f"Missing report: {rel}"
    r = json.loads(p.read_text(encoding="utf-8"))
    assert isinstance(r, dict) and r.get("passed") is True, f"Report did not pass: {rel}"
    sha = (
        r.get("artifactSha256")
        or r.get("apkSha256")
        or (r.get("artifact") or {}).get("sha256")
        or ((r.get("artifacts") or [{}])[0].get("sha256") if isinstance(r.get("artifacts"), list) and r.get("artifacts") else None)
    )
    return {
        "reportPath": rel,
        "passed": True,
        "platform": r.get("platform"),
        "androidCommit": r.get("androidCommit") or r.get("sourceCommit"),
        "artifactSha256": sha,
        "kind": r.get("kind"),
    }


def inspect_observed_report(rel: str) -> dict:
    p = ROOT / rel
    assert p.exists(), f"Missing report: {rel}"
    r = json.loads(p.read_text(encoding="utf-8"))
    assert isinstance(r, dict), f"Invalid JSON object in report: {rel}"
    sha = (
        r.get("artifactSha256")
        or r.get("apkSha256")
        or (r.get("artifact") or {}).get("sha256")
        or ((r.get("artifacts") or [{}])[0].get("sha256") if isinstance(r.get("artifacts"), list) and r.get("artifacts") else None)
    )
    check_keys = [
        "signedIn",
        "coldRestartSession",
        "nativePinnedCollection",
        "nativePinnedJump",
        "nativeUnpinReadFromHomeserver",
        "pinnedBannerRemoved",
        "nativePinnedEmpty",
        "nativePinReadFromHomeserver",
        "bannerRestoredWithoutReopening",
        "repinnedMessageVisibleThroughRoomDetails",
        "bannerRestoredAfterReopening",
        "repinnedMessageVisibleAfterColdRestart",
        "fixtureRoomLeft",
    ]
    observed_checks = {k: r[k] for k in check_keys if k in r}
    return {
        "reportPath": rel,
        "passed": bool(r.get("passed") is True),
        "platform": r.get("platform") or ("android" if r.get("launcherComponent") else None),
        "androidCommit": r.get("androidCommit") or r.get("sourceCommit"),
        "artifactSha256": sha,
        "error": r.get("error"),
        "observedChecks": observed_checks,
    }


DOSSIERS = [
    {
        "filename": "bench01_wiki_04_reading_lists.json",
        "projectId": "wikipedia-android",
        "taskId": "04_reading_lists",
        "androidRefs": {"base": "r/50600-r-2026-07-28", "final": "r/50603-r-2026-08-25"},
        "androidCommits": {"base": "8b7427f1", "final": "12d1dd2b"},
        "fourWayDeviceLegsPresent": True,
        "legsPresentCount": 4,
        "missingLegs": [],
        "legs": {
            "android_base": [
                "audits/wikipedia_full_migration_20261210/android-task04-base-saved-20261217-v2/report.json",
                "audits/wikipedia_full_migration_20261210/android-task04-base-saved-smoke-20261216-v10/report.json",
            ],
            "android_final": [
                "audits/wikipedia_full_migration_20261210/android-task04-article-subscription-20261217-v5/report.json",
                "audits/wikipedia_full_migration_20261210/android-task04-article-flow-20261216-v15/report.json",
                "audits/wikipedia_full_migration_20261210/android-task04-final-saved-smoke-20261216-v2/report.json",
            ],
            "harmony_base": [
                "audits/wikipedia_full_migration_20261210/harmony-task04-base-saved-smoke-20261216-v1/report.json",
            ],
            "harmony_final": [
                "audits/wikipedia_full_migration_20261210/harmony-task04-article-flow-20261216-v10/report.json",
                "audits/wikipedia_full_migration_20261210/harmony-task04-saved-smoke-20261216-v12/report.json",
            ],
        },
        "hostTests": [
            "clients/wikipedia-android/tests/core.test.cjs (readinglist & task04 core checks)",
            "clients/wikipedia-android/tests/readinglist_saved_selection.test.cjs",
            "clients/wikipedia-android/tests/readinglist_sync_demand.test.cjs",
        ],
        "notes": "All 4 full-app real-emulator UI legs verified across r/50600 base and r/50603 final on local MediaWiki.",
    },
    {
        "filename": "bench01_ex_05_link_new_device.json",
        "projectId": "element-x-android",
        "taskId": "05_link_new_device",
        "androidRefs": {"base": "v26.05.0", "final": "v26.08.2"},
        "androidCommits": {"base": "cc65a0f1", "final": "3ea75416"},
        "fourWayDeviceLegsPresent": True,
        "legsPresentCount": 4,
        "missingLegs": [],
        "legs": {
            "android_base": [
                "audits/elementx_modern_20261216/android-task05-base-controlled-intent-device-v4/report.json",
                "audits/elementx_modern_20261216/android-base-original-reader-device-v4/report.json",
            ],
            "android_final": [
                "audits/elementx_modern_20261216/android-final-original-reader-device-v1/report.json",
            ],
            "harmony_base": [
                "audits/elementx_modern_20261216/base-product-security-link-peer-device-v1/report.json",
            ],
            "harmony_final": [
                "audits/elementx_modern_20261216/final-product-security-link-device-v3/report.json",
                "audits/elementx_modern_20261216/final-sdk-qr-pair-device-v4/report.json",
                "audits/elementx_modern_20261216/final-sdk-qr-image-pin-device-v4/report.json",
            ],
        },
        "hostTests": [
            "clients/element-x-android/tests/core.test.cjs",
            "clients/element-x-android/tests/test_owned_account_registration_recovery_host.py",
        ],
        "notes": "All 4 modern full-app QR/link-new-device real-emulator legs verified across v26.05.0 base and v26.08.2 final.",
    },
    {
        "filename": "bench01_ex_15_account_deactivation.json",
        "projectId": "element-x-android",
        "taskId": "15_account_deactivation",
        "androidRefs": {"base": "v0.6.1", "final": "v0.6.3"},
        "androidCommits": {"base": "da57b041", "final": "cec945cd"},
        "fourWayDeviceLegsPresent": True,
        "legsPresentCount": 4,
        "missingLegs": [],
        "legs": {
            "android_base": [
                "audits/native_dependency_migration_20261210/elementx-v061-android-legacy-sync-device-20261216-v2/report.json",
            ],
            "android_final": [
                "audits/native_dependency_migration_20261210/elementx-v063-android-legacy-sync-deactivation-device-20261216-v3/report.json",
            ],
            "harmony_base": [
                "audits/native_dependency_migration_20261210/elementx-v061-native-sync-legacy-device-20261216-v1/report.json",
                "audits/native_dependency_migration_20261210/elementx-v061-harmony-deactivation-base-device-20261216-v2/report.json",
            ],
            "harmony_final": [
                "audits/native_dependency_migration_20261210/elementx-v063-native-sync-legacy-deactivation-device-20261216-v1/report.json",
                "audits/native_dependency_migration_20261210/elementx-v063-deactivation-form-device-20261216-v1/report.json",
            ],
        },
        "hostTests": ["clients/element-x-android/tests/core.test.cjs"],
        "notes": "Mirrors verified 4-way real-emulator parity dossier elementx-v061-v063-account-deactivation-parity-20261216-v1 on local Dendrite + Sync v3.",
    },
    {
        "filename": "bench01_ex_16_identity_reset.json",
        "projectId": "element-x-android",
        "taskId": "16_identity_reset",
        "androidRefs": {"base": "v0.5.0", "final": "v0.5.1"},
        "androidCommits": {"base": "5a2d19f7", "final": "4ecc9f46"},
        "fourWayDeviceLegsPresent": True,
        "legsPresentCount": 4,
        "missingLegs": [],
        "legs": {
            "android_base": [
                "audits/native_dependency_migration_20261210/elementx-android-account-v5/report.json",
            ],
            "android_final": [
                "audits/native_dependency_migration_20261210/elementx-v051-android-identity-reset-20261215-v3/report.json",
            ],
            "harmony_base": [
                "audits/native_dependency_migration_20261210/elementx-account-rooms-v2/report.json",
            ],
            "harmony_final": [
                "audits/native_dependency_migration_20261210/elementx-v051-harmony-identity-reset-20261215-v5/report.json",
            ],
        },
        "hostTests": ["clients/element-x-android/tests/core.test.cjs"],
        "notes": "All 4 real-emulator UI legs verified across v0.5.0 (no cross-signing reset) and v0.5.1 (master key reset + cold retention).",
    },
    {
        "filename": "bench01_ex_17_pinned_messages.json",
        "projectId": "element-x-android",
        "taskId": "17_pinned_messages",
        "androidRefs": {"base": "v0.5.1", "final": "v0.5.3"},
        "androidCommits": {"base": "4ecc9f46", "final": "eff868dd"},
        "fourWayDeviceLegsPresent": False,
        "legsPresentCount": 3,
        "missingLegs": [
            "android_final (Stage 6 ran android_account_device.py --pinned on prebuilt v0.5.3 APK [eff868dd]: core behaviors passed [signedIn, coldRestartSession, nativePinnedCollection, nativePinnedJump, nativeUnpinReadFromHomeserver, pinnedBannerRemoved, nativePinnedEmpty, nativePinReadFromHomeserver, bannerRestoredAfterReopening, repinnedMessageVisibleAfterColdRestart, fixtureRoomLeft], but upstream v0.5.3 did not live-refresh Room Details before room reopen [bannerRestoredWithoutReopening=false, repinnedMessageVisibleThroughRoomDetails=false] plus Dendrite /logout WinError 10054; left honestly unpassed)"
        ],
        "legs": {
            "android_base": [
                "audits/native_dependency_migration_20261210/elementx-v051-android-pinned-base-20261215-v4/report.json",
            ],
            "android_final": [],
            "harmony_base": [
                "audits/native_dependency_migration_20261210/elementx-v051-harmony-pinned-base-20261215-v3/report.json",
            ],
            "harmony_final": [
                "audits/native_dependency_migration_20261210/elementx-v053-harmony-pinned-device-20261215-v6/report.json",
                "audits/native_dependency_migration_20261210/elementx-v053-harmony-pinned-actions-device-20261215-v3/report.json",
            ],
        },
        "observedFailedReports": [
            "audits/native_dependency_migration_20261210/elementx-v053-android-pinned-final-20261217-v1/report.json",
        ],
        "hostTests": ["clients/element-x-android/tests/core.test.cjs"],
        "notes": "3/4 real-device legs verified; Stage 6 observed v0.5.3 Android final run passes 11 pinned/cold-restart checks (9 core behaviors plus reopen/cold retention) while failing upstream live Room Details refresh before room reopen (bannerRestoredWithoutReopening=false, repinnedMessageVisibleThroughRoomDetails=false), recorded honestly under observedFailedReports.",
    },
    {
        "filename": "bench01_sig_07_voice_note_waveforms.json",
        "projectId": "signal-android",
        "taskId": "07_voice_note_waveforms",
        "androidRefs": {"base": "v8.28.4", "final": "v8.30.0"},
        "androidCommits": {"base": "d0b314d2", "final": "d8d36376"},
        "fourWayDeviceLegsPresent": False,
        "legsPresentCount": 0,
        "missingLegs": [
            "Full-application 4-way runs for v8.28.4 base vs v8.30.0 final waveforms (current waveform device audits explicitly set fullApplication=false / productIntegration=false component probes)."
        ],
        "legs": {
            "android_base": [],
            "android_final": [],
            "harmony_base": [],
            "harmony_final": [],
        },
        "componentAndModernEvidence": [
            "audits/native_dependency_migration_20261210/signal-waveform-legacy8284-android-20261216-v1/report.json",
            "audits/native_dependency_migration_20261210/signal-waveform-android-reference-device-20261216-v2/report.json",
            "audits/native_dependency_migration_20261210/signal-waveform-versioned-harmony-20261216-v2/report.json",
            "audits/native_dependency_migration_20261210/signal-waveform-native-device-20261216-v3/report.json",
            "audits/native_dependency_migration_20261210/signal-modern-01030-matching-message-dual-20261217-v9/report.json",
        ],
        "hostTests": [
            "clients/signal-android/tests/core.test.cjs (16/16)",
            "clients/signal-android/tests/voice_recorder.test.cjs",
            "clients/signal-android/tests/audio_player_lifecycle.test.cjs",
        ],
        "notes": "Component waveform parity and v8.30.0 modern dual roundtrip verified; full-application 4-way waveform delta still pending.",
    },
]


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    summary = []
    for d in DOSSIERS:
        inspected_legs = {}
        for leg_name, paths in d["legs"].items():
            inspected_legs[leg_name] = [inspect_report(p) for p in paths]
        payload = {
            "schemaVersion": 1,
            "generatedDate": "2026-12-17",
            "agentResult": False,
            "taskBindingsChanged": False,
            "fullClientParity": False,
            "projectId": d["projectId"],
            "taskId": d["taskId"],
            "androidRefs": d["androidRefs"],
            "androidCommits": d["androidCommits"],
            "fourWayDeviceLegsPresent": d["fourWayDeviceLegsPresent"],
            "legsPresentCount": d["legsPresentCount"],
            "missingLegs": d["missingLegs"],
            "legs": inspected_legs,
            "hostTests": d["hostTests"],
            "notes": d["notes"],
        }
        if "componentAndModernEvidence" in d:
            payload["componentAndModernEvidence"] = [inspect_report(p) for p in d["componentAndModernEvidence"]]
        if "observedFailedReports" in d:
            payload["observedFailedReports"] = [inspect_observed_report(p) for p in d["observedFailedReports"]]
        (OUT_DIR / d["filename"]).write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        summary.append({
            "task": f"{d['projectId']}/{d['taskId']}",
            "fourWayDeviceLegsPresent": d["fourWayDeviceLegsPresent"],
            "legsPresentCount": d["legsPresentCount"],
        })
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
