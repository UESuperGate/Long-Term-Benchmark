#!/usr/bin/env python3
"""Aggregate 20-task Android + HarmonyOS real-emulator UI evaluation summary."""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
AUDITS = ROOT / "audits" / "full_client_tasks_20261217"

# Mapping from the 12 legacy long-horizon tasks to their constituent Medium_Phone_API_37.0 Android evidence dirs
ANDROID_LEGACY_TASK_MAP: list[tuple[str, str, list[str]]] = [
    ("wordpress-android", "v236_to_v276_domains_and_stats", ["wp03-site-session", "wp04-stats"]),
    ("wordpress-android", "v246_to_v269_site_pages_support", ["wp01-pages-status", "wp02-support"]),
    ("signal-android", "v740_to_v830_rich_media_and_stickers", ["sig01-media-keyboard", "sig02-sticker-management", "sig03-media-editor", "sig07-voice-waveform"]),
    ("signal-android", "v826_to_v834_identity_auth_and_media_viewer", ["sig06-numberless-registration", "sig08-passkey-2fa", "sig09-paged-media-viewer"]),
    ("element-x-android", "v050_to_v063_long_horizon", ["ex01-user-status", "ex02-gallery-messages"]),
    ("element-x-android", "v2502_to_v2506_room_trust_and_moderation", ["ex11-room-upgrade", "ex12-report-room", "ex13-user-verif"]),
    ("element-x-android", "v2508_to_v2510_threads_spaces_media", ["ex08-threads", "ex09-spaces-lifecycle", "ex10-media-upload-quality"]),
    ("element-x-android", "v2604_to_v2608_location_linking_gallery", ["ex02-gallery-messages", "ex04-live-location", "ex14-join-alias"]),
    ("element-x-android", "v2607_to_v2609_status_protection_polls_search", ["ex01-user-status", "ex03-timeline-protection", "ex06-multi-select-polls", "ex07-recent-search"]),
    ("wikipedia-android", "r50566_to_r50590_discovery_search_challenge", ["wiki01-reading-challenge", "wiki02-hybrid", "wiki03-explore-feed"]),
    ("wikipedia-android", "r50600_to_r50605_reading_lists_account_donations", ["wiki05-evergreen-contributions", "wiki06-donation"]),
    ("wikipedia-android", "r50608_to_r50615_audio_year_review_notifications", ["wiki07-read-aloud", "wiki08-yir", "wiki09-notification-experiment"]),
]


def _check_android_leg(prefix: str, role: str) -> bool:
    p = AUDITS / f"{prefix}-android-{role}-20261217-v1" / "report.json"
    if not p.is_file():
        return False
    return bool(json.loads(p.read_text(encoding="utf-8")).get("passed"))


def main() -> int:
    harmony_sum = json.loads((AUDITS / "harmony_20tasks_emulator_ui_summary_v1.json").read_text(encoding="utf-8"))
    tg_android = json.loads((AUDITS / "tg_8tasks_android_emulator_ui_eval_v1" / "report.json").read_text(encoding="utf-8"))

    android_tasks: list[dict[str, Any]] = []
    for proj, tid, legs in ANDROID_LEGACY_TASK_MAP:
        base_all_passed = all(_check_android_leg(leg, "base") for leg in legs)
        final_all_passed = all(_check_android_leg(leg, "final") for leg in legs)
        android_tasks.append({
            "projectId": proj,
            "taskId": tid,
            "avd": "Medium_Phone_API_37.0",
            "constituentLegs": legs,
            "baseLegChecksPassed": base_all_passed,
            "finalLegChecksPassed": final_all_passed,
            "polarityValid": base_all_passed and final_all_passed,
        })

    for t in tg_android["android_final"]["tasks"]:
        tid = t["taskId"]
        base_t = next(x for x in tg_android["android_base"]["tasks"] if x["taskId"] == tid)
        android_tasks.append({
            "projectId": "telegram-android",
            "taskId": tid,
            "avd": "Medium_Phone_API_37.0",
            "baseUiPassed": base_t["uiGatesPassed"],
            "finalUiPassed": t["uiGatesPassed"],
            "polarityValid": (not base_t["uiGatesPassed"]) and bool(t["uiGatesPassed"]),
        })

    android_valid = sum(1 for x in android_tasks if x["polarityValid"])
    summary = {
        "schemaVersion": 1,
        "kind": "dual-platform-20tasks-emulator-ui-summary",
        "totalTasks": len(android_tasks),
        "android": {
            "avd": "Medium_Phone_API_37.0",
            "polarityValidTasks": android_valid,
            "allPolarityValid": android_valid == len(android_tasks),
            "tasks": android_tasks,
        },
        "harmony": harmony_sum,
        "bothPlatformsAllValid": (android_valid == len(android_tasks)) and bool(harmony_sum.get("allPolarityValid")),
    }
    out = AUDITS / "dual_platform_20tasks_emulator_ui_summary_v1.json"
    out.write_text(json.dumps(summary, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps({
        "bothPlatformsAllValid": summary["bothPlatformsAllValid"],
        "androidPolarityValidTasks": android_valid,
        "harmonyFinalPassedTasks": harmony_sum.get("finalPassedTasks"),
        "totalTasks": len(android_tasks),
    }, indent=2))
    return 0 if summary["bothPlatformsAllValid"] else 2


if __name__ == "__main__":
    raise SystemExit(main())
