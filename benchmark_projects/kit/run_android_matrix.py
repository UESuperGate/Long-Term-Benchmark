#!/usr/bin/env python3
"""Install a built kit-v2 Android project and score every canonical case at runtime."""
from __future__ import annotations

import argparse
import base64
import json
import os
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ltb_scoring as scoring  # noqa: E402

ROOT_SCRIPTS = Path(__file__).resolve().parents[2] / "scripts"
if str(ROOT_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(ROOT_SCRIPTS))
import ltb_filelock as fcntl  # noqa: E402
from ltb_filelock import lock_path  # noqa: E402
from ltb_paths import adb_bin, resolve_android_serial  # noqa: E402

DEVICE_LOCK = lock_path("long-term-benchmark-android-device.lock")


def sh(args: list[str], timeout: int = 180) -> subprocess.CompletedProcess[str]:
    return subprocess.run(args, text=True, capture_output=True, timeout=timeout)


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--migration", type=Path, required=True)
    p.add_argument("--role", required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--serial", default=None)
    p.add_argument("--visual-delay-ms", type=int, default=None)
    a = p.parse_args()
    migration = a.migration.resolve()
    project = a.project.resolve()
    adb = str(adb_bin())
    serial = resolve_android_serial(a.serial)
    contract = json.loads((migration / "canonical/transitions.json").read_text())
    bindings = json.loads((migration / "android/bindings.json").read_text())
    app_id, owner = bindings["applicationId"], bindings["ownerClass"]
    ui_mode = bindings.get("uiInteractionMode")
    ui_actions = bindings.get("uiActions", {})
    visual_delay_ms = (
        a.visual_delay_ms
        if a.visual_delay_ms is not None
        else (int(os.environ.get("LTB_VISUAL_DELAY_MS", "120")) if ui_mode == "real_ui" else 0)
    )
    test_pkg = app_id + ".test"
    apks = list((project / "app/build/outputs/apk/debug").glob("*-debug.apk"))
    tests = list((project / "app/build/outputs/apk/androidTest/debug").glob("*-androidTest.apk"))
    rows, setup = [], None
    with DEVICE_LOCK.open("a+") as lock:
        fcntl.flock(lock.fileno(), fcntl.LOCK_EX)
        installed = []
        try:
            if len(apks) != 1 or len(tests) != 1:
                raise RuntimeError("expected exactly one built app APK and one instrumentation APK")
            api = sh([adb, "-s", serial, "shell", "getprop", "ro.build.version.sdk"]).stdout.strip()
            if api != "37":
                raise RuntimeError(f"Android API37 device unavailable: {api!r}")
            for apk, pkg_name in ((apks[0], app_id), (tests[0], test_pkg)):
                installed.append(pkg_name)
                q = sh([adb, "-s", serial, "install", "--no-streaming", "-r", "-t", str(apk)])
                if q.returncode or "Success" not in q.stdout:
                    raise RuntimeError(q.stderr or q.stdout)
            for case in contract["cases"]:
                payload = {"given": case["given"], "event": case["event"]}
                if ui_mode == "real_ui":
                    payload["uiInteractionMode"] = "real_ui"
                    payload["uiActions"] = ui_actions
                    payload["visualDelayMs"] = visual_delay_ms
                enc = base64.urlsafe_b64encode(json.dumps(payload, separators=(",", ":")).encode()).decode().rstrip("=")
                sh([adb, "-s", serial, "shell", "pm", "clear", app_id])
                q = sh([adb, "-s", serial, "shell", "am", "instrument", "-w", "-r", "-e", "case_b64", enc,
                        "-e", "owner_class", owner, f"{test_pkg}/ltb.evaluator.LtbOwnerInstrumentation"])
                m = re.findall(r"ltb_episode_b64=([A-Za-z0-9_\-=]+)", q.stdout)
                if not m:
                    rows.append(scoring.not_scored(case, q.stderr or q.stdout))
                    continue
                raw = m[-1]
                episode = json.loads(base64.urlsafe_b64decode(raw + "=" * (-len(raw) % 4)))
                if not episode.get("mounted") or not episode.get("activityMounted"):
                    # Owner class, launcher Activity, or contract method could not be bound: evaluator binding gap.
                    rows.append(scoring.not_scored(case, "page/activity UI not mounted: " + str(episode.get("error"))))
                    continue
                scored = scoring.score_case(case, episode)
                row = {"caseId": case["caseId"], "key": case["key"], "traceDigest": case["traceDigest"],
                       **scored, "episodeError": episode.get("error")}
                if case.get("checkpointId"):
                    row["checkpointId"] = case["checkpointId"]
                rows.append(row)
        except Exception as error:  # environment or packaging problem: unscored, never a semantic failure
            setup = str(error)
            rows = [scoring.not_scored(c, setup) for c in contract["cases"]]
        finally:
            for pkg in reversed(installed):
                try:
                    sh([adb, "-s", serial, "shell", "am", "force-stop", pkg])
                    sh([adb, "-s", serial, "uninstall", pkg])
                except Exception:
                    pass
            fcntl.flock(lock.fileno(), fcntl.LOCK_UN)
    rep = scoring.report(contract, "android", a.role, "Android API37 owner instrumentation (kit-v2)",
                         "adb_instrumentation", project, rows, setup, bool(apks))
    scoring.write(a.output, rep)
    print(json.dumps(rep["semantic"]["summary"]))
    return 0 if rep["semantic"]["summary"]["notScored"] == 0 else 2


if __name__ == "__main__":
    raise SystemExit(main())
