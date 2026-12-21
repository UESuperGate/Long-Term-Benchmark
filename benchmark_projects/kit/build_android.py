#!/usr/bin/env python3
"""Build a kit-v2 Android project offline.

visible: assemble the application only (the command the agent may run).
runtime: also assemble the evaluator-owned instrumentation APK from kit/android/evaluator.
Serialized through /tmp/long-term-benchmark-android-full-build.lock with fcntl.flock and
refused below 8 GiB free space.
"""
from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

KIT = Path(__file__).resolve().parent
ROOT_SCRIPTS = KIT.parents[1] / "scripts"
if str(ROOT_SCRIPTS) not in sys.path:
    sys.path.insert(0, str(ROOT_SCRIPTS))
import ltb_filelock as fcntl  # noqa: E402
from ltb_filelock import lock_path  # noqa: E402
from ltb_paths import android_sdk, java_home  # noqa: E402

LOCK = lock_path("long-term-benchmark-android-full-build.lock")
DEFAULT_GRADLE = Path.home() / ".gradle/wrapper/dists/gradle-8.14.3-bin/cv11ve7ro1n3o1j4so8xd9n66/gradle-8.14.3/bin/gradle"


def resolve_gradle() -> Path:
    raw = os.environ.get("GRADLE_BIN")
    if raw:
        return Path(raw)
    if DEFAULT_GRADLE.exists():
        return DEFAULT_GRADLE
    tools_gradle = KIT.parents[2] / ".tools/gradle-8.14.3/bin" / ("gradle.bat" if os.name == "nt" else "gradle")
    if tools_gradle.exists():
        return tools_gradle
    which = shutil.which("gradle.bat" if os.name == "nt" else "gradle") or shutil.which("gradle")
    if which:
        return Path(which)
    raise RuntimeError("gradle not found. Set GRADLE_BIN or install Gradle 8.14.3.")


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
    env.setdefault("JAVA_HOME", str(java_home()))
    env.setdefault("ANDROID_HOME", str(android_sdk()))
    env.setdefault("ANDROID_SDK_ROOT", env["ANDROID_HOME"])
    tasks = [":app:assembleDebug"]
    props = []
    if args.mode == "runtime":
        tasks.append(":app:assembleDebugAndroidTest")
        props.append(f"-Pltb.evaluatorDir={KIT / 'android/evaluator'}")
    command = [
        str(resolve_gradle()),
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
