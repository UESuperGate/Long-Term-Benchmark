#!/usr/bin/env python3
from __future__ import annotations

import argparse
import base64
import contextlib
import fcntl
import json
import os
import re
import subprocess
from pathlib import Path
from typing import Any

from score_common import file_sha256, score_case, source_inventory, write_report

ANDROID_SDK = Path(
    os.environ.get("ANDROID_HOME")
    or os.environ.get("ANDROID_SDK_ROOT")
    or str(Path.home() / "Library/Android/sdk")
)
ADB = Path(os.environ.get("ADB") or str(ANDROID_SDK / "platform-tools/adb"))
DEFAULT_DEVICE = os.environ.get("ANDROID_SERIAL", "emulator-5554")
RUNNER = "org.wikipedia.benchmark.evergreen.native.NativeEvergreenInstrumentation"


def adb(device: str, *args: str, timeout: int = 90, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run([str(ADB), "-s", device, *args], text=True, capture_output=True, timeout=timeout, check=check)


def encoded(value: dict[str, Any]) -> str:
    return base64.urlsafe_b64encode(json.dumps(value, separators=(",", ":")).encode()).decode().rstrip("=")


def app_id(project: Path) -> str:
    text = (project / "app/build.gradle.kts").read_text()
    match = re.search(r'applicationId\s*=\s*"([^"]+)"', text)
    if not match:
        raise RuntimeError("applicationId missing from app/build.gradle.kts")
    return match.group(1)


def unavailable(case: dict[str, Any], reason: str) -> dict[str, Any]:
    row: dict[str, Any] = {
        "caseId": case["caseId"],
        "key": case["key"],
        "traceDigest": case["traceDigest"],
        "status": "not_scored",
        "observed": {},
        "invariantChecks": [],
        "runtimeBoundaryChecks": [],
        "reason": reason,
    }
    if case.get("checkpointId"):
        row["checkpointId"] = case["checkpointId"]
    return row


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--role", choices=("base", "final", "agent"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--serial", default=os.environ.get("ANDROID_SERIAL", DEFAULT_DEVICE))
    parser.add_argument("--visual-delay-ms", type=int, default=None)
    args = parser.parse_args()

    device = args.serial
    migration = Path(__file__).resolve().parents[1]
    contract = json.loads((migration / "canonical/transitions.json").read_text())
    bindings = json.loads((migration / "android/bindings.json").read_text())
    ui_mode = bindings.get("uiInteractionMode") or "real_ui"
    ui_actions = bindings.get("uiActions", {})
    visual_delay_ms = (
        args.visual_delay_ms
        if args.visual_delay_ms is not None
        else (int(os.environ.get("LTB_VISUAL_DELAY_MS", "120")) if ui_mode == "real_ui" else 0)
    )

    project = args.project.resolve()
    package = app_id(project)
    app_apk = project / "app/build/outputs/apk/debug/app-debug.apk"
    test_apk = project / "app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk"
    sources = source_inventory(project / "app/src/main", (".kt", ".xml"))
    rows: list[dict[str, Any]] = []
    episodes: list[dict[str, Any]] = []
    error = ""
    installed = False
    runtime: dict[str, Any] = {
        "device": device,
        "apiLevel": None,
        "transport": "adb instrumentation",
        "uiInteractionMode": ui_mode,
    }

    external_lock = os.environ.get("LTB_ANDROID_DEVICE_LOCK_HELD") == "1"
    lock_cm = contextlib.nullcontext(None) if external_lock else open("/tmp/long-term-benchmark-android-device.lock", "a+")
    with lock_cm as lock:
        if lock is not None:
            fcntl.flock(lock.fileno(), fcntl.LOCK_EX)
        try:
            if not app_apk.is_file() or not test_apk.is_file():
                raise RuntimeError("app or instrumentation APK missing")
            api = int(adb(device, "shell", "getprop", "ro.build.version.sdk").stdout.strip())
            runtime["apiLevel"] = api
            if api != 37:
                raise RuntimeError(f"expected API 37 device, found {api}")
            adb(device, "install", "-r", "-t", str(app_apk), timeout=180)
            adb(device, "install", "-r", "-t", str(test_apk), timeout=180)
            installed = True
            for case in contract["cases"]:
                adb(device, "shell", "am", "force-stop", package, check=False)
                call = adb(
                    device,
                    "shell",
                    "am",
                    "instrument",
                    "-w",
                    "-e",
                    "caseKey",
                    case["key"],
                    "-e",
                    "given",
                    encoded(case["given"]),
                    "-e",
                    "event",
                    encoded(case["event"]),
                    "-e",
                    "uiInteractionMode",
                    ui_mode,
                    "-e",
                    "uiActions",
                    encoded(ui_actions),
                    "-e",
                    "visualDelayMs",
                    str(visual_delay_ms),
                    f"{package}.test/{RUNNER}",
                    check=False,
                )
                if call.returncode or "INSTRUMENTATION_CODE: 0" not in call.stdout:
                    rows.append(unavailable(case, (call.stdout + call.stderr).strip() or "instrumentation failed"))
                    episodes.append({"caseId": case["caseId"], "instrumentation": call.stdout + call.stderr})
                    continue
                raw = adb(device, "exec-out", "run-as", package, "cat", "files/runtime-episode.json").stdout
                episode = json.loads(raw)
                episodes.append({"caseId": case["caseId"], "episode": episode, "instrumentation": call.stdout})
                if episode.get("activityMounted") is not True:
                    rows.append(unavailable(case, "BenchmarkActivity did not remain mounted"))
                    continue
                rows.append(score_case(case, episode, ui_mode=ui_mode, ui_actions=ui_actions, platform="android"))
        except Exception as exc:
            error = str(exc)
            rows = [unavailable(case, error) for case in contract["cases"]]
        finally:
            if installed:
                adb(device, "uninstall", f"{package}.test", check=False)
                adb(device, "uninstall", package, check=False)

    not_scored = sum(row["status"] == "not_scored" for row in rows)
    artifacts = [
        {"path": str(path.relative_to(project)), "sha256": file_sha256(path), "bytes": path.stat().st_size}
        for path in (app_apk, test_apk)
        if path.is_file()
    ]
    diagnostics = {
        "adapter": "ready" if not error and not_scored == 0 else "unavailable",
        "transport": "adb_instrumentation",
        "uiInteractionMode": ui_mode,
        "deviceSerial": device,
        "deviceApi": runtime["apiLevel"],
        "sourceObserver": False,
        "runtimeCompile": {"passed": len(artifacts) == 2},
    }
    compile_info = {"passed": len(artifacts) == 2, "artifacts": artifacts}
    write_report(
        args.output.resolve(),
        contract["taskId"],
        "android",
        args.role,
        rows,
        sources,
        runtime,
        episodes,
        contract=contract,
        ui_mode=ui_mode,
        ui_actions=ui_actions,
        diagnostics=diagnostics,
        compile_info=compile_info,
    )
    return 0 if not error and not_scored == 0 else 2


if __name__ == "__main__":
    raise SystemExit(main())
