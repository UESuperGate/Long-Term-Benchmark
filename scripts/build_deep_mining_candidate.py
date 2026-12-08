#!/usr/bin/env python3
"""Build a clean-room deep-mining candidate without exposing evaluator semantics."""

from __future__ import annotations

import argparse
import fcntl
import os
import shutil
import subprocess
from pathlib import Path


GRADLE = Path.home() / ".gradle/wrapper/dists/gradle-8.14.3-bin/cv11ve7ro1n3o1j4so8xd9n66/gradle-8.14.3/bin/gradle"
HVIGOR = Path("/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw")
JDK17 = Path("/opt/homebrew/Cellar/openjdk@17/17.0.18/libexec/openjdk.jdk/Contents/Home")
OFFLINE_INIT_SCRIPT = Path(__file__).resolve().parents[1] / "benchmark_projects/kit/android/offline_mirrors.init.gradle"
ANDROID_BUILD_LOCK = Path("/tmp/long-term-benchmark-android-full-build.lock")
MIN_FREE = 8 * 1024**3


def android_tasks(project: Path, runtime: bool) -> list[str]:
    settings = next((path for path in (project / "settings.gradle", project / "settings.gradle.kts") if path.is_file()), None)
    if settings is None:
        raise RuntimeError("Android candidate has no settings.gradle[.kts]")
    modular = 'include(":app")' in settings.read_text(encoding="utf-8") or "include ':app'" in settings.read_text(encoding="utf-8")
    prefix = ":app:" if modular else ""
    tasks = [prefix + "assembleDebug"]
    if runtime:
        tasks.append(prefix + "assembleDebugAndroidTest")
    return tasks


def build_android(project: Path, runtime: bool) -> int:
    env = os.environ.copy()
    env.update({
        "JAVA_HOME": str(JDK17),
        "ANDROID_HOME": str(Path.home() / "Library/Android/sdk"),
        "ANDROID_SDK_ROOT": str(Path.home() / "Library/Android/sdk"),
    })
    init_args = ["--init-script", str(OFFLINE_INIT_SCRIPT)] if OFFLINE_INIT_SCRIPT.is_file() else []
    command = [str(GRADLE), f"-Dorg.gradle.java.home={JDK17}", *init_args, "-p", str(project), "--no-daemon", "--offline", *android_tasks(project, runtime)]
    # The generic evaluator runner serializes hidden runtime builds itself.  Its
    # child helper must not try to acquire the same process-scoped lock again,
    # otherwise the parent waits for a child that is waiting for the parent.
    # Runtime mode is only used by the evaluator's execute_role(), which owns
    # the outer serialization lease.  Keeping this mode lock-free also makes
    # the helper compatible with runners that were already alive before the
    # explicit inheritance marker was introduced.
    if runtime or os.environ.get("LTB_ANDROID_BUILD_LOCK_HELD") == "1":
        return subprocess.run(command, cwd=project, env=env).returncode
    with ANDROID_BUILD_LOCK.open("a+") as lease:
        fcntl.flock(lease.fileno(), fcntl.LOCK_EX)
        return subprocess.run(command, cwd=project, env=env).returncode


def build_arkts(project: Path) -> int:
    env = os.environ.copy()
    env.update({
        "JAVA_HOME": "/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home",
        "OHOS_BASE_SDK_HOME": str(Path.home() / "Library/OpenHarmony/Sdk"),
        "DEVECO_SDK_HOME": str(Path.home() / "Library/OpenHarmony/Sdk"),
    })
    command = [str(HVIGOR), "--mode", "module", "-p", "product=default", "-p", "module=entry@default", "assembleHap", "--no-daemon"]
    return subprocess.run(command, cwd=project, env=env).returncode


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--platform", choices=("android", "arkts"), required=True)
    parser.add_argument("--mode", choices=("visible", "runtime"), required=True)
    parser.add_argument("--project", type=Path, required=True)
    args = parser.parse_args()
    project = args.project.resolve()
    if shutil.disk_usage(project).free < MIN_FREE:
        raise RuntimeError("refusing candidate build below the 8 GiB safety line")
    if args.platform == "android":
        return build_android(project, args.mode == "runtime")
    return build_arkts(project)


if __name__ == "__main__":
    raise SystemExit(main())
