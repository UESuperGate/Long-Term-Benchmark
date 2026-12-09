#!/usr/bin/env python3
from __future__ import annotations

import argparse
import base64
import contextlib
import fcntl
import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Any

SCRIPTS_DIR = Path(__file__).resolve().parents[5] / "scripts"
if str(SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPTS_DIR))
from ltb_checkpoints import score_checkpoints  # noqa: E402

ADB = os.environ.get(
    "ADB",
    str(Path(os.environ.get("ANDROID_HOME", str(Path.home() / "Library/Android/sdk"))) / "platform-tools/adb"),
)
SERIAL = os.environ.get("ANDROID_SERIAL", "emulator-5554")
RUNNER = "org.signal.benchmark.mediaviewer.evaluator.MediaViewerInstrumentation"


def adb(*parts: str, serial: str = SERIAL, timeout: int = 120, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run([ADB, "-s", serial, *parts], text=True, capture_output=True, timeout=timeout, check=check)


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def source_inventory(project: Path) -> list[dict[str, Any]]:
    return [
        {"path": str(path.relative_to(project)), "sha256": sha256(path), "bytes": path.stat().st_size}
        for path in sorted((project / "app/src/main/java").rglob("*.java"))
    ]


def code_generation_metric(sources: list[dict[str, Any]], role: str, output: Path) -> dict[str, Any]:
    encoded = json.dumps(sources, sort_keys=True, separators=(",", ":")).encode()
    kind = "source_snapshot_control" if role == "agent" and "control" in output.stem else "source_snapshot"
    if role == "agent" and "control" not in output.stem:
        kind = "candidate_patch_metric_required"
    return {
        "passed": None,
        "kind": kind,
        "changedProductionFiles": [],
        "sourceSnapshot": {"fileCount": len(sources), "sha256": hashlib.sha256(encoded).hexdigest(), "files": sources},
    }


def encode(value: Any) -> str:
    return base64.urlsafe_b64encode(json.dumps(value, separators=(",", ":")).encode()).decode().rstrip("=")


def app_id(project: Path) -> str:
    match = re.search(r"applicationId\s+['\"]([^'\"]+)", (project / "app/build.gradle").read_text())
    if not match:
        raise RuntimeError("applicationId missing")
    return match.group(1)


def count(ep: dict[str, Any], name: str) -> int:
    return sum(x.get("name") == name for x in ep["after"]["effects"])


def semantic_checks(key: str, ep: dict[str, Any]) -> list[bool]:
    a = ep["after"]
    s = a["state"]
    e = a["effects"]
    if key == "anchor_first_page":
        return [
            s.get("items") == [10, 20, 30] and s.get("position") == 1 and s.get("currentAttachmentId") == 20,
            s.get("scrollRequest") == {"position": 1, "animated": False},
            count(ep, "findDisplayIndex") == 1,
        ]
    if key == "defer_first_page_while_scrolling":
        c = ep.get("checkpoint", {}).get("state", {})
        return [
            c.get("items") == [20] and c.get("pendingPage") == [10, 20, 30],
            s.get("items") == [10, 20, 30] and s.get("position") == 1 and s.get("pendingPage") == [],
            count(ep, "applyPendingPagedData") == 1,
        ]
    if key == "ignore_preload_scrolls":
        return [
            s.get("position") == 0 and s.get("currentAttachmentId") == 20,
            s.get("pagingControllerPosition") is None,
            s.get("scrollRequest") is None,
        ]
    if key == "rail_tap_scroll_request":
        return [
            s.get("position") == 2 and s.get("currentAttachmentId") == 30,
            s.get("scrollRequest", {}).get("position") == 2 and s.get("scrollRequest", {}).get("animated") is True,
            s.get("items") == [10, 20, 30] and count(ep, "railSelectionChanged") == 1,
        ]
    if key == "settle_completes_scroll_request":
        return [
            s.get("scrollRequest") is None,
            s.get("position") == 2 and s.get("currentAttachmentId") == 30,
            s.get("pagingControllerPosition") == 2 and count(ep, "pagingControllerOnSettled") == 1,
        ]
    if key == "refresh_when_current_survives":
        return [
            s.get("finished") is False,
            s.get("dataSourceGeneration") == 2 and count(ep, "rebuildPagedData") == 1,
            s.get("currentAttachmentId") == 20 and count(ep, "attachmentExists") == 1,
        ]
    if key == "finish_when_current_deleted":
        return [
            count(ep, "attachmentExists") == 1 and bool(e) and e[0].get("attachmentId") == 20,
            s.get("finished") is True and s.get("action") == {"name": "finish"},
            s.get("dataSourceGeneration") == 1 and count(ep, "rebuildPagedData") == 0,
        ]
    if key == "stay_open_when_out_of_gallery":
        return [
            s.get("finished") is False and s.get("currentAttachmentId") == 20,
            s.get("dataSourceGeneration") == 2 and count(ep, "rebuildPagedData") == 1,
            count(ep, "attachmentExists") == 1,
        ]
    if key == "media_ready_is_monotonic":
        return [
            s.get("mediaReady") is True,
            s.get("items") == [10, 20] and s.get("currentAttachmentId") == 20,
            count(ep, "applyPagedData") == 1,
        ]
    if key in ("drag_dismiss", "drag_dismiss_away"):
        return [
            s.get("finished") is True and s.get("action") == {"name": "finish_after_drag_dismiss"},
            s.get("isReturningToSharedElement") is False,
            count(ep, "completeDragDismiss") == 1 and s.get("items") == [10, 20],
        ]
    if key == "missing_anchor_falls_back_to_first":
        return [
            s.get("items") == [10, 20, 30] and s.get("position") == 0 and s.get("currentAttachmentId") == 10,
            s.get("scrollRequest") is None,
            count(ep, "findDisplayIndex") == 1 and bool(e) and e[0].get("attachmentId") == 99,
        ]
    if key == "rail_tap_unknown_item_noop":
        return [
            s.get("position") == 0 and s.get("currentAttachmentId") == 10,
            s.get("scrollRequest") is None,
            e == [] and count(ep, "railSelectionChanged") == 0,
        ]
    if key == "drag_dismiss_to_shared_element":
        return [
            s.get("finished") is True and s.get("action") == {"name": "finish_after_transition"},
            s.get("isReturningToSharedElement") is True,
            count(ep, "completeDragDismiss") == 1 and bool(e) and e[0].get("toSharedElement") is True and s.get("items") == [10, 20],
        ]
    raise RuntimeError(f"unknown case key: {key}")


def verify_real_ui(
    ep: dict[str, Any],
    event_name: str,
    ui_mode: str | None,
    ui_actions: dict[str, Any],
) -> tuple[bool, list[dict[str, Any]]]:
    ui_rows = ep.get("uiInteractions") if isinstance(ep.get("uiInteractions"), list) else []
    if ui_mode != "real_ui":
        return True, ui_rows
    mode_ok = ep.get("uiInteractionMode") == "real_ui"
    rows_ok = all(
        isinstance(r, dict) and r.get("found") is True and r.get("performed") is True
        for r in ui_rows
    )
    is_ui_step = event_name in ui_actions
    if is_ui_step:
        step_ok = any(
            isinstance(r, dict)
            and r.get("step") == event_name
            and r.get("found") is True
            and r.get("performed") is True
            for r in ui_rows
        )
    else:
        step_ok = True
    rendered_ok = ep.get("uiRendered") is True and int(ep.get("renderedFrames", 0)) >= 1
    return bool(mode_ok and rows_ok and step_ok and rendered_ok), ui_rows


def build_semantic_payload(contract: dict[str, Any], rows: list[dict[str, Any]]) -> dict[str, Any]:
    tally = lambda x: sum(r["status"] == x for r in rows)
    payload: dict[str, Any] = {
        "passed": tally("pass"),
        "failed": tally("fail"),
        "notScored": tally("not_scored"),
        "total": len(rows),
        "cases": rows,
    }
    if isinstance(contract.get("checkpoints"), list) and contract["checkpoints"]:
        cp_summary, task_cps = score_checkpoints(contract["checkpoints"], rows)
        payload["checkpointSummary"] = cp_summary
        payload["taskCheckpoints"] = task_cps
    return payload


def run(project: Path, role: str, output: Path, serial: str = SERIAL, visual_delay_ms: int | None = None) -> int:
    mig = Path(__file__).resolve().parents[1]
    contract = json.loads((mig / "canonical/transitions.json").read_text())
    bindings = json.loads((mig / "android/bindings.json").read_text())
    ui_mode = bindings.get("uiInteractionMode") or "real_ui"
    ui_actions = bindings.get("uiActions", {})
    delay_ms = (
        visual_delay_ms
        if visual_delay_ms is not None
        else (int(os.environ.get("LTB_VISUAL_DELAY_MS", "120")) if ui_mode == "real_ui" else 0)
    )
    package = app_id(project)
    tp = package + ".test"
    app = project / "app/build/outputs/apk/debug/app-debug.apk"
    test = project / "app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk"
    sources = source_inventory(project)
    rows: list[dict[str, Any]] = []
    episodes: list[dict[str, Any]] = []
    installed = False
    error = ""
    api = None
    ext = os.environ.get("LTB_ANDROID_DEVICE_LOCK_HELD") == "1"
    ctx = contextlib.nullcontext(None) if ext else open("/tmp/long-term-benchmark-android-device.lock", "a+")
    with ctx as lock:
        if lock is not None:
            fcntl.flock(lock.fileno(), fcntl.LOCK_EX)
        try:
            if not app.is_file() or not test.is_file():
                raise RuntimeError("application or instrumentation APK missing")
            api = int(adb("shell", "getprop", "ro.build.version.sdk", serial=serial).stdout.strip())
            adb("install", "-r", "-t", str(app), serial=serial)
            adb("install", "-r", "-t", str(test), serial=serial)
            installed = True
            for c in contract["cases"]:
                adb("shell", "pm", "clear", package, serial=serial, check=False)
                call = adb(
                    "shell",
                    "am",
                    "instrument",
                    "-w",
                    "-e",
                    "caseKey",
                    c["key"],
                    "-e",
                    "given",
                    encode(c["given"]),
                    "-e",
                    "event",
                    encode(c["event"]),
                    "-e",
                    "uiInteractionMode",
                    str(ui_mode),
                    "-e",
                    "uiActions",
                    encode(ui_actions),
                    "-e",
                    "visualDelayMs",
                    str(delay_ms),
                    f"{tp}/{RUNNER}",
                    serial=serial,
                    timeout=90,
                    check=False,
                )
                if call.returncode or "INSTRUMENTATION_CODE: 0" not in call.stdout:
                    row: dict[str, Any] = {
                        "caseId": c["caseId"],
                        "key": c["key"],
                        "traceDigest": c["traceDigest"],
                        "status": "not_scored",
                        "reason": (call.stdout + call.stderr).strip(),
                    }
                    if c.get("checkpointId"):
                        row["checkpointId"] = c["checkpointId"]
                    rows.append(row)
                    continue
                ep = json.loads(adb("exec-out", "run-as", package, "cat", "files/runtime-episode.json", serial=serial).stdout)
                episodes.append({"caseId": c["caseId"], "episode": ep, "instrumentation": call.stdout})
                if not ep.get("mounted") or not ep.get("activityMounted"):
                    row = {
                        "caseId": c["caseId"],
                        "key": c["key"],
                        "traceDigest": c["traceDigest"],
                        "status": "not_scored",
                        "reason": "page/activity UI not mounted",
                    }
                    if c.get("checkpointId"):
                        row["checkpointId"] = c["checkpointId"]
                    rows.append(row)
                    continue
                values = semantic_checks(c["key"], ep)
                event_name = c["event"]["name"]
                ui_ok, ui_rows = verify_real_ui(ep, event_name, ui_mode, ui_actions)
                inv = [
                    {
                        "invariant": t,
                        "passed": values[i],
                        "evidence": {"before": ep["before"], "checkpoint": ep["checkpoint"], "after": ep["after"]},
                    }
                    for i, t in enumerate(c["invariants"])
                ]
                if ui_mode == "real_ui":
                    inv.append(
                        {
                            "invariant": "user UI action executed via real on-screen control interaction",
                            "passed": ui_ok,
                            "evidence": {
                                "uiInteractionMode": ui_mode,
                                "uiActionExpected": event_name in ui_actions,
                                "uiInteractions": ui_rows,
                            },
                        }
                    )
                bound = (
                    ep.get("given") == c["given"]
                    and ep.get("event") == c["event"]
                    and ep.get("givenEstablished") is True
                    and ep.get("commonEntryObserved") is True
                    and ep.get("transitionExecuted") is True
                    and bool(ep.get("productionCalls"))
                )
                passed = bound and ui_ok and all(values)
                row = {
                    "caseId": c["caseId"],
                    "key": c["key"],
                    "traceDigest": c["traceDigest"],
                    "status": "pass" if passed else "fail",
                    "uiInteractionMode": ui_mode,
                    "uiInteractions": ui_rows,
                    "uiVerification": {
                        "mode": ui_mode,
                        "uiActionExpected": event_name in ui_actions,
                        "passed": ui_ok,
                        "interactions": ui_rows,
                        "uiRendered": ep.get("uiRendered"),
                        "renderedFrames": ep.get("renderedFrames"),
                    },
                    "productionSources": sources,
                    "observed": ep["observed"],
                    "checkpoints": [
                        {"label": "before", "state": ep["before"]},
                        {"label": "held", "state": ep["checkpoint"]},
                        {"label": "after", "state": ep["after"]},
                    ],
                    "invariantChecks": inv,
                    "runtimeBoundaryChecks": {
                        "canonicalInputBound": bound,
                        "pageOwnerId": ep.get("pageOwnerId"),
                        "productionCalls": ep.get("productionCalls"),
                        "uiInteractionMode": ui_mode,
                        "uiActionExpected": event_name in ui_actions,
                        "uiInteractionPassed": ui_ok,
                        "uiInteractions": ui_rows,
                        "uiRendered": ep.get("uiRendered"),
                        "renderedFrames": ep.get("renderedFrames"),
                    },
                }
                if c.get("checkpointId"):
                    row["checkpointId"] = c["checkpointId"]
                rows.append(row)
        except Exception as failure:
            error = str(failure)
            rows = []
            for c in contract["cases"]:
                row = {
                    "caseId": c["caseId"],
                    "key": c["key"],
                    "traceDigest": c["traceDigest"],
                    "status": "not_scored",
                    "reason": error,
                }
                if c.get("checkpointId"):
                    row["checkpointId"] = c["checkpointId"]
                rows.append(row)
        finally:
            if installed:
                adb("uninstall", tp, serial=serial, check=False)
                adb("uninstall", package, serial=serial, check=False)

    output.parent.mkdir(parents=True, exist_ok=True)
    raw = output.with_suffix(".raw.json")
    raw.write_text(
        json.dumps(
            {
                "schemaVersion": 1,
                "taskId": contract["taskId"],
                "platform": "android",
                "role": role,
                "uiInteractionMode": ui_mode,
                "deviceSerial": serial,
                "episodes": episodes,
            },
            indent=2,
        )
        + "\n"
    )
    tally = lambda x: sum(r["status"] == x for r in rows)
    arts = [{"name": p.name, "sha256": sha256(p), "bytes": p.stat().st_size} for p in (app, test) if p.is_file()]
    semantic_payload = build_semantic_payload(contract, rows)
    ui_action_cases = sum(1 for c in contract["cases"] if c["event"]["name"] in ui_actions)
    ui_verified_cases = sum(
        1
        for r in rows
        if r.get("status") in {"pass", "fail"}
        and r.get("uiVerification", {}).get("uiActionExpected") is True
        and r.get("uiVerification", {}).get("passed") is True
    )
    report = {
        "schemaVersion": 1,
        "taskId": contract["taskId"],
        "platform": "android",
        "role": role,
        "uiInteractionMode": ui_mode,
        "codeGeneration": code_generation_metric(sources, role, output),
        "observationMode": "runtime_state_transition",
        "runtime": f"Android API{api} Activity page owner plus evaluator instrumentation",
        "compile": {"passed": len(arts) == 2, "artifacts": arts},
        "semantic": semantic_payload,
        "diagnostics": {
            "adapter": "ready" if not error and tally("not_scored") == 0 else "unavailable",
            "transport": "adb_instrumentation",
            "sourceObserver": False,
            "deviceSerial": serial,
            "uiInteractionMode": ui_mode,
            "uiActionCases": ui_action_cases,
            "uiVerifiedCases": ui_verified_cases,
            "rawEvidence": {"path": raw.name, "sha256": sha256(raw), "bytes": raw.stat().st_size},
        },
    }
    output.write_text(json.dumps(report, indent=2) + "\n")
    return 0 if not error and tally("not_scored") == 0 else 2


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--role", choices=("base", "final", "agent"), required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--serial", default=os.environ.get("ANDROID_SERIAL", "emulator-5554"))
    p.add_argument("--visual-delay-ms", type=int, default=None)
    a = p.parse_args()
    raise SystemExit(run(a.project.resolve(), a.role, a.output.resolve(), serial=a.serial, visual_delay_ms=a.visual_delay_ms))
