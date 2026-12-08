#!/usr/bin/env python3
"""Build a kit-v2 Android project offline.

visible: assemble the application only (the command the agent may run).
runtime: also assemble the evaluator-owned instrumentation APK from kit/android/evaluator.
Serialized through /tmp/long-term-benchmark-android-full-build.lock with fcntl.flock and
refused below 8 GiB free space.
"""
from __future__ import annotations

import argparse
import fcntl
import os
import shutil
import subprocess
from pathlib import Path

KIT = Path(__file__).resolve().parent
LOCK = Path("/tmp/long-term-benchmark-android-full-build.lock")
GRADLE = Path(os.environ.get(
    "GRADLE_BIN",
    str(Path.home() / ".gradle/wrapper/dists/gradle-8.14.3-bin/cv11ve7ro1n3o1j4so8xd9n66/gradle-8.14.3/bin/gradle"),
))
JAVA_HOME = "/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--mode", choices=("visible", "runtime"), required=True)
    args = parser.parse_args()
    project = args.project.resolve()
    if shutil.disk_usage(project).free < 8 * 1024**3:
        print("refusing disk-heavy Android build below 8 GiB free")
        return 75
    env = os.environ.copy()
    env.setdefault("JAVA_HOME", JAVA_HOME)
    env.setdefault("ANDROID_HOME", str(Path.home() / "Library/Android/sdk"))
    tasks = [":app:assembleDebug"]
    props = []
    if args.mode == "runtime":
        tasks.append(":app:assembleDebugAndroidTest")
        props.append(f"-Pltb.evaluatorDir={KIT / 'android/evaluator'}")
    command = [
        str(GRADLE),
        "--init-script",
        str(KIT / "android/offline_mirrors.init.gradle"),
        "-p",
        str(project),
        "--no-daemon",
        "--offline",
        "-q",
        *props,
        *tasks,
    ]
    with LOCK.open("a+") as lock:
        if os.environ.get("LTB_ANDROID_BUILD_LOCK_HELD") != "1":
            fcntl.flock(lock.fileno(), fcntl.LOCK_EX)
        return subprocess.run(command, env=env).returncode


if __name__ == "__main__":
    raise SystemExit(main())
