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
        Path("D:/Envs/Android/Sdk"),
        Path.home() / "Library/Android/sdk",
        Path.home() / "Android/Sdk",
        Path.home() / "AppData/Local/Android/Sdk",
    )
    if found is None:
        raise RuntimeError(
            "Android SDK not found. Set ANDROID_HOME (or ANDROID_SDK_ROOT) to your SDK root."
        )
    return found


def harmony_sdk() -> Path:
    for raw in (
        os.environ.get("LTB_HARMONY_SDK_HOME"),
        os.environ.get("DEVECO_SDK_HOME"),
        Path("D:/Envs/Huawei/Sdk"),
        Path(os.environ.get("ProgramFiles", "C:/Program Files")) / "Huawei/DevEco Studio/sdk",
    ):
        if not raw:
            continue
        path = Path(str(raw)).expanduser()
        if (path / "default/sdk-pkg.json").is_file():
            return path
    raise RuntimeError(
        "HarmonyOS SDK not found. Set LTB_HARMONY_SDK_HOME (or DEVECO_SDK_HOME) to a SDK root containing default/sdk-pkg.json."
    )


def ohos_native_sdk() -> Path:
    found = _existing(
        os.environ.get("OHOS_NATIVE_SDK"),
        harmony_sdk() / "default/openharmony/native",
        Path("D:/Envs/Huawei/Sdk/default/openharmony/native"),
        Path(os.environ.get("ProgramFiles", "C:/Program Files")) / "Huawei/DevEco Studio/sdk/default/openharmony/native",
    )
    if found is None:
        raise RuntimeError(
            "OHOS native SDK not found. Set OHOS_NATIVE_SDK or LTB_HARMONY_SDK_HOME."
        )
    return found


def openharmony_sdk() -> Path:
    found = _existing(
        os.environ.get("OHOS_BASE_SDK_HOME"),
        Path("D:/Envs/OpenHarmony/Sdk"),
        os.environ.get("DEVECO_SDK_HOME"),
        Path.home() / "Library/OpenHarmony/Sdk",
        Path.home() / "OpenHarmony/Sdk",
        Path.home() / "AppData/Local/OpenHarmony/Sdk",
    )
    if found is None:
        raise RuntimeError(
            "OpenHarmony/DevEco SDK not found. Set OHOS_BASE_SDK_HOME or DEVECO_SDK_HOME."
        )
    return found


def java_home() -> Path:
    found = _existing(
        os.environ.get("JAVA_HOME"),
        Path("D:/longterm_benchmark/.tools/temurin17/jdk-17.0.21.1+2"),
        "/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home",
        "/usr/local/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home",
        "/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home",
        "/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home",
        Path(os.environ.get("ProgramFiles", "C:/Program Files")) / "Huawei/DevEco Studio/jbr",
    )
    if found is None:
        raise RuntimeError("JAVA_HOME not found. Install JDK 17 and export JAVA_HOME.")
    return found


def hvigorw() -> Path:
    found = _existing(
        os.environ.get("HVIGORW"),
        shutil.which("hvigorw"),
        "/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw",
        Path(os.environ.get("ProgramFiles", "C:/Program Files")) / "Huawei/DevEco Studio/tools/hvigor/bin/hvigorw.bat",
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
        Path(os.environ.get("ProgramFiles", "C:/Program Files")) / "Huawei/DevEco Studio/tools/ohpm/bin/ohpm.bat",
    )
    return binary.parent if binary is not None else None


def hdc_bin() -> Path:
    found = _existing(
        os.environ.get("HDC_BIN"),
        os.environ.get("HDC"),
        shutil.which("hdc"),
    )
    if found is None:
        exe = "hdc.exe" if os.name == "nt" else "hdc"
        candidates: list[Path] = []
        try:
            candidates.append(harmony_sdk() / "default/openharmony/toolchains" / exe)
        except RuntimeError:
            pass
        try:
            candidates.append(openharmony_sdk() / "23/toolchains" / exe)
        except RuntimeError:
            pass
        found = _existing(*candidates)
    if found is None:
        raise RuntimeError("hdc not found. Set HDC_BIN or install OpenHarmony/HarmonyOS SDK toolchains.")
    return found


def adb_bin() -> Path:
    found = _existing(
        os.environ.get("ADB"),
        shutil.which("adb"),
    )
    if found is None:
        found = _existing(android_sdk() / "platform-tools" / ("adb.exe" if os.name == "nt" else "adb"))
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
