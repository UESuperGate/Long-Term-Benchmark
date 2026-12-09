#!/usr/bin/env python3
"""Portable path/tool resolution for Long-Term-Benchmark runners.

Prefer explicit environment variables, then common macOS install locations.
Never require a single machine-specific absolute path to be present.
"""

from __future__ import annotations

import os
import shutil
import subprocess
from pathlib import Path


def _existing(*candidates: str | Path | None) -> Path | None:
    for raw in candidates:
        if not raw:
            continue
        path = Path(str(raw)).expanduser()
        if path.exists():
            return path
    return None


def android_sdk() -> Path:
    found = _existing(
        os.environ.get("ANDROID_HOME"),
        os.environ.get("ANDROID_SDK_ROOT"),
        Path.home() / "Library/Android/sdk",
        Path.home() / "Android/Sdk",
    )
    if found is None:
        raise RuntimeError(
            "Android SDK not found. Set ANDROID_HOME (or ANDROID_SDK_ROOT) to your SDK root."
        )
    return found


def openharmony_sdk() -> Path:
    found = _existing(
        os.environ.get("DEVECO_SDK_HOME"),
        os.environ.get("OHOS_BASE_SDK_HOME"),
        Path.home() / "Library/OpenHarmony/Sdk",
        Path.home() / "OpenHarmony/Sdk",
    )
    if found is None:
        raise RuntimeError(
            "OpenHarmony/DevEco SDK not found. Set DEVECO_SDK_HOME or OHOS_BASE_SDK_HOME."
        )
    return found


def java_home() -> Path:
    found = _existing(
        os.environ.get("JAVA_HOME"),
        "/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home",
        "/usr/local/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home",
        "/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home",
        "/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home",
    )
    if found is None:
        raise RuntimeError("JAVA_HOME not found. Install JDK 17 and export JAVA_HOME.")
    return found


def hvigorw() -> Path:
    found = _existing(
        os.environ.get("HVIGORW"),
        shutil.which("hvigorw"),
        "/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw",
    )
    if found is None:
        raise RuntimeError(
            "hvigorw not found. Install DevEco Studio or set HVIGORW to the hvigorw binary."
        )
    return found


def ohpm_bin_dir() -> Path | None:
    binary = _existing(
        os.environ.get("OHPM_BIN"),
        shutil.which("ohpm"),
        "/Applications/DevEco-Studio.app/Contents/tools/ohpm/bin/ohpm",
    )
    return binary.parent if binary is not None else None


def hdc_bin() -> Path:
    found = _existing(
        os.environ.get("HDC_BIN"),
        os.environ.get("HDC"),
        shutil.which("hdc"),
        Path.home() / "Library/OpenHarmony/Sdk/23/toolchains/hdc",
        openharmony_sdk() / "23/toolchains/hdc",
    )
    if found is None:
        raise RuntimeError("hdc not found. Set HDC_BIN or install OpenHarmony SDK 23 toolchains.")
    return found


def adb_bin() -> Path:
    found = _existing(
        os.environ.get("ADB"),
        shutil.which("adb"),
        android_sdk() / "platform-tools/adb",
    )
    if found is None:
        raise RuntimeError("adb not found. Set ADB or install Android platform-tools.")
    return found


def resolve_android_serial(preferred: str | None = None) -> str:
    candidates: list[str] = []
    if preferred:
        candidates.append(preferred)
    env_serial = os.environ.get("ANDROID_SERIAL")
    if env_serial and env_serial not in candidates:
        candidates.append(env_serial)
    online: list[str] = []
    try:
        proc = subprocess.run(
            [str(adb_bin()), "devices"],
            text=True,
            capture_output=True,
            timeout=15,
            check=False,
        )
        for line in proc.stdout.splitlines()[1:]:
            parts = line.split()
            if len(parts) >= 2 and parts[1] == "device":
                online.append(parts[0])
    except (OSError, subprocess.TimeoutExpired, RuntimeError):
        online = []
    for serial in candidates:
        if serial in online:
            return serial
    if online:
        return online[0]
    return preferred or env_serial or "emulator-5554"


def resolve_hdc_target(preferred: str | None = None) -> str:
    candidates: list[str] = []
    if preferred:
        candidates.append(preferred)
    for key in ("LTB_HDC_TARGET", "HDC_TARGET"):
        value = os.environ.get(key)
        if value and value not in candidates:
            candidates.append(value)
    online: list[str] = []
    try:
        proc = subprocess.run(
            [str(hdc_bin()), "list", "targets"],
            text=True,
            capture_output=True,
            timeout=15,
            check=False,
        )
        for line in proc.stdout.splitlines():
            target = line.strip()
            if target and target.lower() != "[empty]" and "error" not in target.lower():
                online.append(target)
    except (OSError, subprocess.TimeoutExpired, RuntimeError):
        online = []
    for target in candidates:
        if target in online:
            return target
    if online:
        return online[0]
    return preferred or os.environ.get("LTB_HDC_TARGET") or os.environ.get("HDC_TARGET") or "127.0.0.1:5555"
