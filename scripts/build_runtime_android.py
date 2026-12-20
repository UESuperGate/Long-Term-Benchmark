"""Build an Android calibration project on Windows/macOS and bind its APK receipt."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import subprocess
from pathlib import Path

import ltb_filelock as fcntl
from ltb_filelock import lock_path
from ltb_paths import android_sdk, java_home


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", type=Path, required=True)
    args = parser.parse_args()
    project = args.project.resolve()
    if shutil.disk_usage(project).free < 8 * 1024 ** 3:
        raise RuntimeError("at least 8 GiB free required before building")
    gradle = os.environ.get("GRADLE_BIN") or shutil.which("gradle")
    if not gradle:
        raise RuntimeError("set GRADLE_BIN to Gradle 8.14.3")
    env = os.environ.copy()
    env.setdefault("JAVA_HOME", str(java_home()))
    env.setdefault("ANDROID_HOME", str(android_sdk()))
    env.setdefault("ANDROID_SDK_ROOT", env["ANDROID_HOME"])
    module = ":app:" if (project / "app").is_dir() else ":"
    command = [gradle, "-p", str(project), "--no-daemon", module + "assembleDebug", module + "assembleDebugAndroidTest"]
    if env.get("LTB_GRADLE_OFFLINE") == "1":
        command.append("--offline")
    with lock_path("long-term-benchmark-android-full-build.lock").open("a+") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        run = subprocess.run(command, env=env)
        if run.returncode:
            return run.returncode
        artifacts = []
        apk_root = project / ("app/build/outputs/apk" if module == ":app:" else "build/outputs/apk")
        apks = sorted(apk_root.rglob("*.apk"))
        if not any("androidTest" in p.parts for p in apks) or not any("androidTest" not in p.parts for p in apks):
            raise RuntimeError("application or instrumentation APK missing after build")
        for path in apks:
            raw = path.read_bytes()
            artifacts.append({"path": path.relative_to(project).as_posix(), "sha256": hashlib.sha256(raw).hexdigest(), "bytes": len(raw)})
        (project / ".benchmark-build-receipt.json").write_text(json.dumps({
            "schemaVersion": 1, "passed": True, "command": command, "artifacts": artifacts,
        }, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
