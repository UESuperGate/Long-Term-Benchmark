#!/usr/bin/env python3
"""Install the API 37 harness and score device-produced hybrid-search episodes."""

from __future__ import annotations

import argparse
import base64
import fcntl
import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Any

ROOT_SCRIPTS = Path(__file__).resolve().parents[5] / "scripts"
if str(ROOT_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(ROOT_SCRIPTS))
from ltb_checkpoints import score_checkpoints  # noqa: E402


DEVICE = os.environ.get("ANDROID_SERIAL", "emulator-5554")
ADB = Path(os.environ.get("ANDROID_HOME", str(Path.home() / "Library/Android/sdk"))) / "platform-tools/adb"
RUNNER = "org.wikipedia.benchmark.hybrid.native.NativeHybridInstrumentation"


def contains(actual: Any, expected: Any) -> bool:
    if isinstance(expected, dict):
        return isinstance(actual, dict) and all(key in actual and contains(actual[key], value) for key, value in expected.items())
    return actual == expected


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def encode_b64(value: dict[str, Any]) -> str:
    return base64.urlsafe_b64encode(json.dumps(value, separators=(",", ":")).encode()).decode().rstrip("=")


def application_id(project: Path) -> str:
    text = (project / "app/build.gradle.kts").read_text()
    match = re.search(r'applicationId\s*=\s*"([^"]+)"', text)
    if not match:
        raise RuntimeError("applicationId missing from app/build.gradle.kts")
    return match.group(1)


def adb(*parts: str, timeout: int = 30, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run([str(ADB), "-s", DEVICE, *parts], text=True, capture_output=True, timeout=timeout, check=check)


def evaluate_ui_interactions(
    case: dict[str, Any],
    episode: dict[str, Any],
    ui_mode: str | None,
    ui_actions: dict[str, Any],
) -> tuple[bool, list[dict[str, Any]], list[str]]:
    if ui_mode != "real_ui":
        return True, [], []
    event = case["event"]
    raw_steps = list(event["steps"]) if "steps" in event else [event]
    expected_ui_steps = [item["name"] for item in raw_steps if item["name"] in ui_actions]
    raw_rows = episode.get("uiInteractions")
    ui_rows = [row for row in raw_rows if isinstance(row, dict)] if isinstance(raw_rows, list) else []
    if episode.get("uiInteractionMode") != "real_ui":
        return False, ui_rows, expected_ui_steps
    all_performed = bool(ui_rows) and all(row.get("found") is True and row.get("performed") is True for row in ui_rows)
    if not expected_ui_steps:
        return all(row.get("found") is True and row.get("performed") is True for row in ui_rows), ui_rows, expected_ui_steps
    recorded_steps = [row.get("step") for row in ui_rows]
    dedup_steps = [s for idx, s in enumerate(recorded_steps) if idx == 0 or s != recorded_steps[idx - 1]]
    return dedup_steps == expected_ui_steps and all_performed, ui_rows, expected_ui_steps


def ui_verification_summary(
    rows: list[dict[str, Any]],
    ui_mode: str | None,
    ui_actions: dict[str, Any],
) -> dict[str, Any]:
    all_interactions = [
        item
        for row in rows
        for item in (row.get("uiInteractions") or [])
        if isinstance(item, dict)
    ]
    passed = sum(1 for item in all_interactions if item.get("found") is True and item.get("performed") is True)
    return {
        "uiInteractionMode": ui_mode,
        "uiActionSteps": list(ui_actions.keys()),
        "casesWithUiActions": sum(1 for row in rows if row.get("uiInteractions")),
        "totalUiInteractions": len(all_interactions),
        "passedUiInteractions": passed,
        "failedUiInteractions": len(all_interactions) - passed,
    }


def checks(case: dict[str, Any], episode: dict[str, Any]) -> list[dict[str, Any]]:
    before, after, observed = episode["before"], episode["after"], episode["observed"]
    state, prior = after.get("state", {}), before.get("state", {})
    effects = observed.get("effects", [])
    key = case["key"]
    if key == "enable_supported":
        values = [state.get("query") == prior.get("query"), effects == []]
    elif key == "concurrent_dispatch":
        values = [
            {(item.get("leaf"), item.get("status")) for item in effects}
            == {("lexical_http", "started"), ("semantic_http", "started")},
            state.get("phase") == "loading",
        ]
    elif key == "both_sources_lexical_first":
        values = [state.get("lexicalTitles") == ["Paris", "Paris,_Texas"], all("#" in title for title in state.get("semanticTitles", [])), state.get("sections") == ["lexical", "semantic"]]
    elif key == "both_sources_semantic_first":
        values = [bool(state.get("lexicalTitles")) and bool(state.get("semanticTitles")), state.get("sections") == ["semantic", "lexical"]]
    elif key == "lexical_failure_fallback":
        values = [
            state.get("semanticTitles") == ["History_of_Paris#Origins"],
            state.get("phase") == "success" and state.get("retryAvailable") is True,
        ]
    elif key == "semantic_failure_fallback":
        values = [state.get("lexicalTitles") == ["Paris"] and state.get("semanticTitles") == [], state.get("sections") == ["lexical"]]
    elif key == "both_fail":
        values = [state.get("phase") == "error" and not state.get("lexicalTitles") and not state.get("semanticTitles"), state.get("query") == "Paris"]
    elif key == "retry_recovers":
        values = [prior.get("phase") == "error" and state.get("phase") == "success", [item.get("attempt") for item in effects] == [2, 2]]
    elif key == "feedback_mapping":
        values = [state.get("semanticTitles") == prior.get("semanticTitles"), bool(effects) and effects[0].get("payload", {}).get("position") == 1]
    elif key == "positive_feedback_second_item":
        values = [state.get("semanticTitles") == prior.get("semanticTitles"), bool(effects) and effects[0].get("payload", {}).get("position") == 2 and effects[0].get("payload", {}).get("elementId") == "thumb_up"]
    elif key == "prefix_sufficient_skips_fulltext":
        values = [state.get("lexicalTitles") == ["Paris", "Paris_commune", "Paris_Metro"], [item.get("leaf") for item in effects] == ["prefix_http", "semantic_http"]]
    elif key == "semantic_empty_response_notice":
        values = [state.get("notice") == "semantic_empty" and state.get("sections") == ["lexical"], state.get("lexicalTitles") == ["Paris", "Paris,_Texas", "Paris_Commune"]]
    elif key == "retry_partial_recovery":
        values = [prior.get("phase") == "error" and state.get("phase") == "success" and state.get("notice") == "lexical_empty", [item.get("attempt") for item in effects] == [2, 2]]
    else:
        values = [state.get("query") == prior.get("query"), after.get("persistence", {}).get("hybridEnabled") is False]
    return [{
        "invariant": text,
        "passed": values[index],
        "evidence": {"before": before, "after": after, "effects": effects},
    } for index, text in enumerate(case["invariants"])]


def unavailable_rows(contract: dict[str, Any], reason: str) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for case in contract["cases"]:
        row: dict[str, Any] = {
            "caseId": case["caseId"], "key": case["key"], "traceDigest": case["traceDigest"],
            "status": "not_scored", "observed": {}, "checkpoints": [], "invariantChecks": [], "reason": reason,
        }
        if case.get("checkpointId"):
            row["checkpointId"] = case["checkpointId"]
        rows.append(row)
    return rows


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--role", choices=("base", "final", "agent"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.project = args.project.resolve()
    migration = Path(__file__).resolve().parents[1]
    contract = json.loads((migration / "canonical/transitions.json").read_text())
    bindings = json.loads((migration / "android/bindings.json").read_text())
    ui_mode = bindings.get("uiInteractionMode")
    ui_actions = bindings.get("uiActions", {})
    visual_delay_ms = int(os.environ.get("LTB_VISUAL_DELAY_MS", "120")) if ui_mode == "real_ui" else 0

    app_apk = args.project / "app/build/outputs/apk/debug/app-debug.apk"
    test_apk = args.project / "app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk"
    package = application_id(args.project)
    test_package = f"{package}.test"
    source_root = (args.project / "candidate-production" if args.role == "agent" else
                   args.project / "app/src/main/upstream/kotlin" if args.role == "base" else
                   migration / "android/final/src/upstream")
    production = sorted(source_root.rglob("*.kt"))
    source_label_root = args.project if args.role == "agent" else migration
    sources = [{"path": str(path.relative_to(source_label_root)), "sha256": sha256(path)} for path in production]
    rows: list[dict[str, Any]] = []
    raw_episodes: list[dict[str, Any]] = []
    error = ""
    device_api = None
    installed = False
    lock_handle = open("/tmp/long-term-benchmark-android-device.lock", "a+")
    fcntl.flock(lock_handle.fileno(), fcntl.LOCK_EX)
    if not app_apk.is_file() or not test_apk.is_file():
        error = "native app or instrumentation APK is missing"
    else:
        try:
            device_api = int(adb("shell", "getprop", "ro.build.version.sdk").stdout.strip())
            if device_api != 37:
                raise RuntimeError(f"expected API 37 device, found API {device_api}")
            adb("install", "-r", "-t", str(app_apk), timeout=90)
            adb("install", "-r", "-t", str(test_apk), timeout=90)
            installed = True
            for case in contract["cases"]:
                invocation = [
                    "shell", "am", "instrument", "-w",
                    "-e", "caseKey", case["key"],
                    "-e", "uiInteractionMode", ui_mode or "real_ui",
                    "-e", "uiActions", encode_b64(ui_actions),
                    "-e", "visualDelayMs", str(visual_delay_ms),
                    f"{test_package}/{RUNNER}",
                ]
                run = adb(*invocation, timeout=60, check=False)
                if run.returncode != 0 or "INSTRUMENTATION_CODE: -1" not in run.stdout:
                    raw_episodes.append({"caseId": case["caseId"], "instrumentation": run.stdout + run.stderr})
                    row: dict[str, Any] = {
                        "caseId": case["caseId"], "key": case["key"], "traceDigest": case["traceDigest"],
                        "status": "not_scored", "observed": {}, "checkpoints": [], "invariantChecks": [],
                        "reason": (run.stdout + run.stderr).strip() or "instrumentation failed",
                    }
                    if case.get("checkpointId"):
                        row["checkpointId"] = case["checkpointId"]
                    rows.append(row)
                    continue
                raw = adb("exec-out", "run-as", package, "cat", "files/runtime-episode.json").stdout
                episode = json.loads(raw)
                raw_episodes.append({"caseId": case["caseId"], "episode": episode, "instrumentation": run.stdout})
                invariant_checks = checks(case, episode)
                ui_ok, ui_rows, expected_ui_steps = evaluate_ui_interactions(case, episode, ui_mode, ui_actions)
                activity_ok = episode.get("activityMounted") is True and int(episode.get("renderedFrames", 0)) >= 1
                runtime_bound = (
                    episode.get("entryOwner") == "HybridSearchPageActionPrefix"
                    and episode.get("transitionExecuted") is True
                    and episode.get("storageReopened") is True
                    and bool(episode.get("invokedProductionMethods"))
                )
                absent = set(case["expected"].get("absentEffects", []))
                expected_projection = {k: v for k, v in case["expected"].items() if k != "absentEffects"}
                effect_tokens = {
                    token
                    for item in episode["observed"].get("effects", [])
                    if isinstance(item, dict)
                    for token in (item.get("leaf"), item.get("name"))
                    if token
                }
                passed = (
                    runtime_bound
                    and ui_ok
                    and activity_ok
                    and contains(episode["observed"], expected_projection)
                    and absent.isdisjoint(effect_tokens)
                    and all(row["passed"] for row in invariant_checks)
                )
                row = {
                    "caseId": case["caseId"], "key": case["key"], "traceDigest": case["traceDigest"],
                    "status": "pass" if passed else "fail", "productionSources": sources,
                    "entryOwner": episode["entryOwner"],
                    "invokedProductionMethods": episode["invokedProductionMethods"],
                    "checkpoints": [{"label": "before", "state": episode["before"]}, {"label": "after", "state": episode["after"]}],
                    "observed": episode["observed"], "invariantChecks": invariant_checks,
                    "transitionExecuted": episode["transitionExecuted"],
                    "runtimeBoundaryChecks": {
                        "uiInteractionMode": ui_mode,
                        "uiInteractionsPassed": ui_ok,
                        "expectedUiSteps": expected_ui_steps,
                        "activityMounted": episode.get("activityMounted"),
                        "renderedFrames": episode.get("renderedFrames"),
                    },
                    "deviceEvidence": {"serial": DEVICE, "apiLevel": device_api, "runner": RUNNER},
                }
                if case.get("checkpointId"):
                    row["checkpointId"] = case["checkpointId"]
                if ui_mode == "real_ui":
                    row["uiInteractionMode"] = "real_ui"
                    row["uiInteractions"] = ui_rows
                rows.append(row)
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError, json.JSONDecodeError) as failure:
            error = str(failure)
        finally:
            if installed:
                adb("uninstall", test_package, check=False)
                adb("uninstall", package, check=False)
    if error:
        rows = unavailable_rows(contract, error)
    fcntl.flock(lock_handle.fileno(), fcntl.LOCK_UN)
    lock_handle.close()
    count = lambda status: sum(row["status"] == status for row in rows)
    raw_output = args.output.with_suffix(".raw.json")
    raw_output.parent.mkdir(parents=True, exist_ok=True)
    raw_output.write_text(json.dumps({
        "schemaVersion": 1, "taskId": contract["taskId"], "role": args.role,
        "uiInteractionMode": ui_mode, "deviceSerial": DEVICE, "episodes": raw_episodes,
    }, indent=2) + "\n")
    semantic_payload: dict[str, Any] = {
        "passed": count("pass"), "failed": count("fail"), "notScored": count("not_scored"),
        "total": len(rows), "cases": rows,
    }
    if isinstance(contract.get("checkpoints"), list) and contract["checkpoints"]:
        cp_summary, task_cps = score_checkpoints(contract["checkpoints"], rows)
        semantic_payload["checkpointSummary"] = cp_summary
        semantic_payload["taskCheckpoints"] = task_cps
    ui_telemetry = ui_verification_summary(rows, ui_mode, ui_actions)
    report = {
        "schemaVersion": 1, "taskId": contract["taskId"], "platform": "android", "role": args.role,
        "uiInteractionMode": ui_mode,
        "observationMode": "runtime_state_transition", "runtime": "api37_android_instrumentation_official_kotlin_slice",
        "codeGeneration": {"passed": None, "changedProductionFiles": []},
        "compile": {"passed": app_apk.is_file() and test_apk.is_file(), "command": ["bash", "{project}/build.sh"],
                    "artifacts": [{"path": str(path.relative_to(args.project)), "sha256": sha256(path), "bytes": path.stat().st_size} for path in (app_apk, test_apk) if path.is_file()]},
        "semantic": semantic_payload,
        "uiVerification": ui_telemetry,
        "diagnostics": {"adapter": "ready" if not error and count("not_scored") == 0 else "unavailable", "transport": "adb_instrumentation",
                        "uiInteractionMode": ui_mode, "deviceSerial": DEVICE, "deviceApi": device_api,
                        "runtimeCompile": {"passed": app_apk.is_file() and test_apk.is_file()}, "sourceObserver": False,
                        "jvmProbeRole": "debug_only", "rawEvidence": {"path": raw_output.name, "sha256": sha256(raw_output), "bytes": raw_output.stat().st_size}},
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    return 0 if not error and count("not_scored") == 0 else 2


if __name__ == "__main__":
    raise SystemExit(main())
