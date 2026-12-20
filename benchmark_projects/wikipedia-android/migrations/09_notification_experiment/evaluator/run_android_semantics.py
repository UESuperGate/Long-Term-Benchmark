#!/usr/bin/env python3
from __future__ import annotations

import argparse
import base64
import contextlib
import json
import os
import re
import subprocess
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[5] / 'scripts'))
import ltb_filelock as fcntl
from ltb_filelock import lock_path
from ltb_paths import hvigorw, openharmony_sdk, java_home
from typing import Any

from score_common import score_case, source_inventory, verified_compile_receipt, write_report

ANDROID_SDK = Path(
    os.environ.get("ANDROID_HOME")
    or os.environ.get("ANDROID_SDK_ROOT")
    or str(Path.home() / "Library/Android/sdk")
)
ADB = Path(os.environ.get("ADB") or str(ANDROID_SDK / "platform-tools/adb"))
DEVICE = os.environ.get("ANDROID_SERIAL") or "emulator-5554"
RUNNER = "org.wikipedia.benchmark.notificationexp.native.NativeNotificationExpInstrumentation"


def resolve_android_serial(preferred: str | None = None) -> str:
    candidates: list[str] = []
    if preferred:
        candidates.append(preferred)
    env_serial = os.environ.get("ANDROID_SERIAL")
    if env_serial and env_serial not in candidates:
        candidates.append(env_serial)
    if DEVICE and DEVICE not in candidates:
        candidates.append(DEVICE)
    online: list[str] = []
    try:
        proc = subprocess.run([str(ADB), "devices"], text=True, capture_output=True, timeout=15, check=False)
        for line in proc.stdout.splitlines()[1:]:
            parts = line.split()
            if len(parts) >= 2 and parts[1] == "device":
                online.append(parts[0])
    except (OSError, subprocess.TimeoutExpired):
        online = []
    for serial in candidates:
        if serial in online:
            return serial
    if online:
        return online[0]
    return preferred or env_serial or DEVICE


def adb(*args: str, timeout: int = 90, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run([str(ADB), "-s", DEVICE, *args], text=True, capture_output=True, timeout=timeout, check=check)


def encoded(value: dict[str, Any]) -> str:
    return base64.urlsafe_b64encode(json.dumps(value, separators=(",", ":")).encode()).decode().rstrip("=")


def app_id(project: Path) -> str:
    text = (project / "app/build.gradle.kts").read_text()
    return re.search(r'applicationId\s*=\s*"([^"]+)"', text).group(1)  # type: ignore[union-attr]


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
    global DEVICE
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--role", choices=("base", "final", "agent", "no-change", "known-final"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    DEVICE = resolve_android_serial()
    migration = Path(__file__).resolve().parents[1]
    contract = json.loads((migration / "canonical/transitions.json").read_text())
    bindings = json.loads((migration / "android/bindings.json").read_text())
    ui_mode = bindings.get("uiInteractionMode")
    ui_actions = bindings.get("uiActions", {})
    visual_delay_ms = int(os.environ.get("LTB_VISUAL_DELAY_MS", "120")) if ui_mode == "real_ui" else 0

    project = args.project.resolve()
    compile_info = verified_compile_receipt(project)
    package = app_id(project)
    app_apk = project / "app/build/outputs/apk/debug/app-debug.apk"
    test_apk = project / "app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk"
    rows, episodes = [], []
    runtime: dict[str, Any] = {"device": DEVICE, "apiLevel": None, "transport": "adb instrumentation"}
    installed = False
    external_lock = os.environ.get("LTB_ANDROID_DEVICE_LOCK_HELD") == "1"
    lock_ctx = contextlib.nullcontext(None) if external_lock else lock_path("long-term-benchmark-android-device.lock").open("a+")
    with lock_ctx as lock:
        if lock is not None:
            fcntl.flock(lock.fileno(), fcntl.LOCK_EX)
        try:
            if not app_apk.is_file() or not test_apk.is_file():
                raise RuntimeError("app or instrumentation APK missing")
            api = int(adb("shell", "getprop", "ro.build.version.sdk").stdout.strip())
            runtime["apiLevel"] = api
            if api != 37:
                raise RuntimeError(f"expected API 37 device, found {api}")
            adb("install", "-r", "-t", str(app_apk), timeout=180)
            adb("install", "-r", "-t", str(test_apk), timeout=180)
            installed = True
            for case in contract["cases"]:
                cmd = [
                    "shell", "am", "instrument", "-w",
                    "-e", "caseKey", case["key"],
                    "-e", "given", encoded(case["given"]),
                    "-e", "event", encoded(case["event"]),
                ]
                if ui_mode == "real_ui":
                    cmd.extend([
                        "-e", "uiInteractionMode", "real_ui",
                        "-e", "uiActions", encoded(ui_actions),
                        "-e", "visualDelayMs", str(visual_delay_ms),
                    ])
                cmd.append(f"{package}.test/{RUNNER}")
                call = adb(*cmd, check=False)
                if call.returncode or "INSTRUMENTATION_CODE: 0" not in call.stdout:
                    rows.append(unavailable(case, (call.stdout + call.stderr).strip() or "instrumentation failed"))
                    episodes.append({"caseId": case["caseId"], "instrumentation": call.stdout + call.stderr})
                    continue
                raw = adb("exec-out", "run-as", package, "cat", "files/runtime-episode.json").stdout
                episode = json.loads(raw)
                episodes.append({"caseId": case["caseId"], "episode": episode, "instrumentation": call.stdout})
                rows.append(score_case(case, episode, ui_mode=ui_mode, ui_actions=ui_actions))
        except Exception as exc:
            rows = [unavailable(case, str(exc)) for case in contract["cases"]]
        finally:
            if installed:
                adb("uninstall", f"{package}.test", check=False)
                adb("uninstall", package, check=False)
    write_report(
        args.output.resolve(),
        contract["taskId"],
        "android",
        args.role,
        rows,
        source_inventory(project / "app/src/main", (".kt", ".xml")),
        runtime,
        episodes,
        compile_info,
        ui_mode=ui_mode,
        ui_actions=ui_actions,
        checkpoints=contract.get("checkpoints"),
        raw_extra={"deviceSerial": DEVICE},
        diagnostics_extra={"transport": "adb_instrumentation", "deviceSerial": DEVICE, "apiLevel": runtime["apiLevel"]},
    )
    return 0 if all(row["status"] != "not_scored" for row in rows) else 2


if __name__ == "__main__":
    raise SystemExit(main())
