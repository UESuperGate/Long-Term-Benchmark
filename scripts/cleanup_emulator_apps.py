#!/usr/bin/env python3
"""Discover and uninstall benchmark/test apps on Android and OpenHarmony emulators."""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Any, Iterable

ROOT = Path(__file__).resolve().parents[1]
PROJECTS_DIR = ROOT / "benchmark_projects"

ANDROID_LEGACY_EXACT = {
    "io.element.android.x.debug",
    "io.element.android.x.debug.test",
    "org.wikipedia.alpha",
    "org.wikipedia.alpha.test",
    "org.wikipedia.dev",
    "org.wikipedia.dev.test",
    "com.example.elementx",
    "com.example.elementx.test",
}

ANDROID_BENCHMARK_PREFIXES = (
    "io.element.android.benchmark.",
    "io.element.android.x.",
    "org.thoughtcrime.securesms.benchmark.",
    "org.signal.benchmark.",
    "org.wordpress.android.benchmark.",
    "org.wikipedia.benchmark.",
    "com.qingyu.elementx.",
    "com.ltb.",
    "com.benchmark.",
)

ARKTS_LEGACY_EXACT = {
    "com.example.elementx",
}

ARKTS_BENCHMARK_PREFIXES = (
    "io.element.",
    "com.element.",
    "com.qingyu.elementx.",
    "org.thoughtcrime.",
    "org.signal.",
    "org.wordpress.",
    "org.wikipedia.",
    "com.ltb.",
    "com.benchmark.",
)

ARKTS_SYSTEM_PREFIXES = (
    "ohos.",
    "com.ohos.",
    "com.huawei.",
    "com.hmos.",
)

ARKTS_SYSTEM_EXACT = {
    "com.usb.right",
}


def default_adb() -> str:
    sdk = Path(os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT") or Path.home() / "Library/Android/sdk")
    return str(sdk / "platform-tools/adb")


def default_hdc() -> str:
    for env_key in ("HDC_BIN", "HDC"):
        val = os.environ.get(env_key)
        if val:
            return val
    deveco_hdc = Path("/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc")
    if deveco_hdc.is_file():
        return str(deveco_hdc)
    return str(Path.home() / "Library/OpenHarmony/Sdk/23/toolchains/hdc")


def run_cmd(cmd: list[str], timeout: int = 30) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, text=True, capture_output=True, timeout=timeout)


def _extract_gradle_app_id(text: str) -> str | None:
    match = re.search(r"""applicationId\s*=?\s*["']([^"']+)["']""", text)
    return match.group(1) if match else None


def _extract_arkts_bundle(text: str) -> str | None:
    match = re.search(r"""bundleName["']?\s*:\s*["']([^"']+)["']""", text)
    return match.group(1) if match else None


def discover_benchmark_packages(root: Path = ROOT) -> dict[str, set[str]]:
    """Collect Android packages (including .test) and ArkTS bundleNames across benchmark_projects."""
    android_pkgs: set[str] = set(ANDROID_LEGACY_EXACT)
    arkts_bundles: set[str] = set(ARKTS_LEGACY_EXACT)
    registry = root / "benchmark_projects"

    if registry.is_dir():
        for bindings_path in registry.rglob("bindings.json"):
            try:
                data = json.loads(bindings_path.read_text(encoding="utf-8"))
            except (OSError, json.JSONDecodeError):
                continue
            app_id = data.get("applicationId")
            if isinstance(app_id, str) and app_id:
                android_pkgs.add(app_id)
                android_pkgs.add(f"{app_id}.test")
            bundle = data.get("bundleName")
            if isinstance(bundle, str) and bundle:
                arkts_bundles.add(bundle)

        for app_json5 in registry.rglob("app.json5"):
            if app_json5.parent.name != "AppScope":
                continue
            try:
                bundle = _extract_arkts_bundle(app_json5.read_text(encoding="utf-8", errors="ignore"))
            except OSError:
                continue
            if bundle:
                arkts_bundles.add(bundle)

        for gradle_path in list(registry.rglob("build.gradle.kts")) + list(registry.rglob("build.gradle")):
            try:
                app_id = _extract_gradle_app_id(gradle_path.read_text(encoding="utf-8", errors="ignore"))
            except OSError:
                continue
            if app_id:
                android_pkgs.add(app_id)
                android_pkgs.add(f"{app_id}.test")

    legacy_migrations = root / "migrations"
    if legacy_migrations.is_dir():
        for app_json5 in legacy_migrations.rglob("app.json5"):
            if app_json5.parent.name != "AppScope":
                continue
            try:
                bundle = _extract_arkts_bundle(app_json5.read_text(encoding="utf-8", errors="ignore"))
            except OSError:
                continue
            if bundle:
                arkts_bundles.add(bundle)

    return {"android": android_pkgs, "arkts": arkts_bundles}


def is_benchmark_android_package(pkg: str, known: Iterable[str] = ()) -> bool:
    return pkg in known or pkg in ANDROID_LEGACY_EXACT or pkg.startswith(ANDROID_BENCHMARK_PREFIXES)


def is_benchmark_arkts_bundle(bundle: str, known: Iterable[str] = ()) -> bool:
    if bundle in ARKTS_SYSTEM_EXACT or bundle.startswith(ARKTS_SYSTEM_PREFIXES):
        return False
    return bundle in known or bundle in ARKTS_LEGACY_EXACT or bundle.startswith(ARKTS_BENCHMARK_PREFIXES)


def resolve_task_device_packages(migration: Path, platform: str, project: Path) -> list[str]:
    """Resolve the device package/bundle identifiers installed for a single migration/project run."""
    if platform == "android":
        app_id: str | None = None
        bindings = migration / "android" / "bindings.json"
        if bindings.is_file():
            try:
                val = json.loads(bindings.read_text(encoding="utf-8")).get("applicationId")
                if isinstance(val, str) and val:
                    app_id = val
            except (OSError, json.JSONDecodeError):
                pass
        if not app_id:
            for rel in ("app/build.gradle.kts", "app/build.gradle", "build.gradle.kts", "build.gradle"):
                candidate = project / rel
                if candidate.is_file():
                    app_id = _extract_gradle_app_id(candidate.read_text(encoding="utf-8", errors="ignore"))
                    if app_id:
                        break
        if not app_id:
            return []
        return [f"{app_id}.test", app_id]

    if platform == "arkts":
        bundle: str | None = None
        app_json5 = project / "AppScope" / "app.json5"
        if app_json5.is_file():
            bundle = _extract_arkts_bundle(app_json5.read_text(encoding="utf-8", errors="ignore"))
        if not bundle:
            bindings = migration / "arkts" / "bindings.json"
            if bindings.is_file():
                try:
                    val = json.loads(bindings.read_text(encoding="utf-8")).get("bundleName")
                    if isinstance(val, str) and val:
                        bundle = val
                except (OSError, json.JSONDecodeError):
                    pass
        return [bundle] if bundle else []

    raise ValueError(f"unsupported platform: {platform}")


def _list_android_third_party_packages(adb_bin: str, serial: str) -> list[str]:
    proc = run_cmd([adb_bin, "-s", serial, "shell", "pm", "list", "packages", "-3"], timeout=30)
    if proc.returncode != 0:
        raise RuntimeError((proc.stderr or proc.stdout).strip() or "pm list packages failed")
    pkgs: list[str] = []
    for line in proc.stdout.splitlines():
        line = line.strip()
        if line.startswith("package:"):
            pkgs.append(line.split("package:", 1)[1].strip())
    return sorted(set(pkgs))


def _resolve_android_serial(adb_bin: str, serial: str | None) -> str | None:
    if serial:
        return serial
    env_serial = os.environ.get("ANDROID_SERIAL")
    if env_serial:
        return env_serial
    try:
        proc = run_cmd([adb_bin, "devices"], timeout=15)
    except (OSError, subprocess.TimeoutExpired):
        return None
    if proc.returncode != 0:
        return None
    for line in proc.stdout.splitlines()[1:]:
        parts = line.split()
        if len(parts) >= 2 and parts[1] == "device":
            return parts[0]
    return None


def cleanup_android_packages(
    packages: Iterable[str] | None = None,
    serial: str | None = None,
    adb: str | None = None,
    dry_run: bool = False,
    match_known_prefixes: bool = False,
) -> dict[str, Any]:
    """Force-stop and uninstall matching benchmark packages on an Android device/emulator."""
    adb_bin = adb or default_adb()
    target_serial = _resolve_android_serial(adb_bin, serial)
    if not target_serial:
        return {
            "platform": "android",
            "available": False,
            "serial": None,
            "installedBefore": [],
            "uninstalled": [],
            "failed": [],
            "remaining": [],
        }

    try:
        installed = _list_android_third_party_packages(adb_bin, target_serial)
    except (OSError, subprocess.TimeoutExpired, RuntimeError) as error:
        return {
            "platform": "android",
            "available": False,
            "serial": target_serial,
            "error": str(error),
            "installedBefore": [],
            "uninstalled": [],
            "failed": [],
            "remaining": [],
        }

    explicit = list(dict.fromkeys(pkg for pkg in (packages or []) if pkg))
    explicit_set = set(explicit)
    if match_known_prefixes:
        to_remove = [pkg for pkg in installed if is_benchmark_android_package(pkg, explicit_set)]
    else:
        installed_set = set(installed)
        to_remove = [pkg for pkg in explicit if pkg in installed_set]

    uninstalled: list[str] = []
    failed: list[dict[str, str]] = []
    if not dry_run:
        for pkg in to_remove:
            try:
                run_cmd([adb_bin, "-s", target_serial, "shell", "am", "force-stop", pkg], timeout=20)
                proc = run_cmd([adb_bin, "-s", target_serial, "uninstall", pkg], timeout=60)
                out = (proc.stdout + proc.stderr).strip()
                if proc.returncode == 0 and ("Success" in proc.stdout or not out):
                    uninstalled.append(pkg)
                else:
                    failed.append({"package": pkg, "error": out or f"exit {proc.returncode}"})
            except (OSError, subprocess.TimeoutExpired) as error:
                failed.append({"package": pkg, "error": str(error)})

    try:
        remaining_installed = set(_list_android_third_party_packages(adb_bin, target_serial))
        remaining = [pkg for pkg in to_remove if pkg in remaining_installed]
    except (OSError, subprocess.TimeoutExpired, RuntimeError):
        remaining = [pkg for pkg in to_remove if pkg not in set(uninstalled)]

    return {
        "platform": "android",
        "available": True,
        "serial": target_serial,
        "dryRun": dry_run,
        "thirdPartyPackagesBefore": installed,
        "installedBefore": to_remove,
        "uninstalled": uninstalled,
        "failed": failed,
        "remaining": remaining,
    }


def _resolve_hdc_target(hdc_bin: str, target: str | None) -> str | None:
    explicit = target or os.environ.get("HDC_TARGET") or os.environ.get("LTB_HDC_TARGET")
    try:
        proc = run_cmd([hdc_bin, "list", "targets"], timeout=20)
    except (OSError, subprocess.TimeoutExpired):
        return None
    if proc.returncode != 0:
        return None
    targets = [line.strip() for line in proc.stdout.splitlines() if line.strip() and line.strip() != "[Empty]"]
    if explicit:
        return explicit if explicit in targets else None
    return targets[0] if targets else None


def _parse_bm_dump_bundles(output: str) -> list[str]:
    bundles: set[str] = set()
    for raw_line in output.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        if line.startswith("{"):
            try:
                obj = json.loads(line)
                if isinstance(obj, dict) and isinstance(obj.get("bundleName"), str):
                    bundles.add(obj["bundleName"])
                    continue
            except json.JSONDecodeError:
                pass
        # `bm dump -a` outputs either bare bundle names per line (e.g. `com.foo.bar`)
        # or `ID    bundleName` / key: value entries.
        tokens = line.split()
        if len(tokens) == 1 and "." in tokens[0] and not tokens[0].startswith(("ID", "error", "[")):
            bundles.add(tokens[0].strip(",:;\"'"))
        elif len(tokens) >= 2 and tokens[0].isdigit() and "." in tokens[1]:
            bundles.add(tokens[1].strip(",:;\"'"))
        else:
            match = re.search(r'"?bundleName"?\s*:\s*"?([A-Za-z0-9_.-]+)"?', line)
            if match and "." in match.group(1):
                bundles.add(match.group(1))
    return sorted(bundles)


def _list_arkts_bundles(hdc_bin: str, target: str) -> list[str]:
    proc = run_cmd([hdc_bin, "-t", target, "shell", "bm", "dump", "-a"], timeout=30)
    if proc.returncode != 0:
        raise RuntimeError((proc.stderr or proc.stdout).strip() or "bm dump -a failed")
    return _parse_bm_dump_bundles(proc.stdout)


def cleanup_arkts_bundles(
    bundles: Iterable[str] | None = None,
    target: str | None = None,
    hdc: str | None = None,
    dry_run: bool = False,
    match_known_prefixes: bool = False,
) -> dict[str, Any]:
    """Force-stop and uninstall matching benchmark bundles on an OpenHarmony device/emulator."""
    hdc_bin = hdc or default_hdc()
    resolved_target = _resolve_hdc_target(hdc_bin, target)
    if not resolved_target:
        return {
            "platform": "arkts",
            "available": False,
            "target": target or os.environ.get("HDC_TARGET") or os.environ.get("LTB_HDC_TARGET"),
            "installedBefore": [],
            "uninstalled": [],
            "failed": [],
            "remaining": [],
        }

    try:
        installed = _list_arkts_bundles(hdc_bin, resolved_target)
    except (OSError, subprocess.TimeoutExpired, RuntimeError) as error:
        return {
            "platform": "arkts",
            "available": False,
            "target": resolved_target,
            "error": str(error),
            "installedBefore": [],
            "uninstalled": [],
            "failed": [],
            "remaining": [],
        }

    explicit = list(dict.fromkeys(b for b in (bundles or []) if b))
    explicit_set = set(explicit)
    non_system = [b for b in installed if b not in ARKTS_SYSTEM_EXACT and not b.startswith(ARKTS_SYSTEM_PREFIXES)]
    if match_known_prefixes:
        to_remove = [b for b in non_system if is_benchmark_arkts_bundle(b, explicit_set)]
    else:
        installed_set = set(installed)
        to_remove = [b for b in explicit if b in installed_set]

    uninstalled: list[str] = []
    failed: list[dict[str, str]] = []
    if not dry_run:
        for bundle in to_remove:
            try:
                run_cmd([hdc_bin, "-t", resolved_target, "shell", "aa", "force-stop", bundle], timeout=20)
                proc = run_cmd([hdc_bin, "-t", resolved_target, "uninstall", bundle], timeout=60)
                out = (proc.stdout + proc.stderr).strip()
                if proc.returncode == 0 and ("successfully" in out.lower() or "fail" not in out.lower()):
                    uninstalled.append(bundle)
                else:
                    failed.append({"bundle": bundle, "error": out or f"exit {proc.returncode}"})
            except (OSError, subprocess.TimeoutExpired) as error:
                failed.append({"bundle": bundle, "error": str(error)})

    try:
        remaining_set = set(_list_arkts_bundles(hdc_bin, resolved_target))
        remaining = [b for b in to_remove if b in remaining_set]
    except (OSError, subprocess.TimeoutExpired, RuntimeError):
        remaining = [b for b in to_remove if b not in set(uninstalled)]

    return {
        "platform": "arkts",
        "available": True,
        "target": resolved_target,
        "dryRun": dry_run,
        "nonSystemBundlesBefore": non_system,
        "installedBefore": to_remove,
        "uninstalled": uninstalled,
        "failed": failed,
        "remaining": remaining,
    }


def cleanup_task_apps(
    migration: Path,
    platform: str,
    project: Path,
    extra_env: dict[str, str] | None = None,
) -> dict[str, Any]:
    """Best-effort cleanup of the app/test package(s) installed during a single task evaluation."""
    try:
        packages = resolve_task_device_packages(migration, platform, project)
        if not packages:
            return {"platform": platform, "available": False, "reason": "no package identifiers resolved"}
        env = extra_env or {}
        if platform == "android":
            serial = env.get("ANDROID_SERIAL") or os.environ.get("ANDROID_SERIAL")
            return cleanup_android_packages(packages, serial=serial)
        if platform == "arkts":
            target = env.get("HDC_TARGET") or env.get("LTB_HDC_TARGET") or os.environ.get("HDC_TARGET") or os.environ.get("LTB_HDC_TARGET")
            hdc_bin = env.get("HDC_BIN") or env.get("HDC")
            return cleanup_arkts_bundles(packages, target=target, hdc=hdc_bin)
        return {"platform": platform, "available": False, "reason": f"unknown platform {platform}"}
    except Exception as error:  # best-effort safety hook must never mask calibration/eval errors
        return {"platform": platform, "available": False, "error": str(error)}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=("android", "arkts", "all"), default="all")
    parser.add_argument("--android-serial", default=None)
    parser.add_argument("--hdc-target", default=None)
    parser.add_argument("--package", action="append", default=[], help="Extra Android package to uninstall")
    parser.add_argument("--bundle", action="append", default=[], help="Extra OpenHarmony bundle to uninstall")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--list-all-third-party", action="store_true")
    args = parser.parse_args(argv)

    discovered = discover_benchmark_packages(ROOT)
    report: dict[str, Any] = {
        "discoveredCounts": {
            "android": len(discovered["android"]),
            "arkts": len(discovered["arkts"]),
        }
    }

    exit_code = 0
    if args.platform in {"android", "all"}:
        pkgs = discovered["android"] | set(args.package)
        res = cleanup_android_packages(
            pkgs,
            serial=args.android_serial,
            dry_run=args.dry_run,
            match_known_prefixes=True,
        )
        if not args.list_all_third_party and "thirdPartyPackagesBefore" in res:
            res = dict(res)
            res["otherThirdPartyPackages"] = [p for p in res.pop("thirdPartyPackagesBefore") if p not in set(res["installedBefore"])]
        report["android"] = res
        if res.get("failed") or res.get("remaining"):
            exit_code = 1

    if args.platform in {"arkts", "all"}:
        bundles = discovered["arkts"] | set(args.bundle)
        res = cleanup_arkts_bundles(
            bundles,
            target=args.hdc_target,
            dry_run=args.dry_run,
            match_known_prefixes=True,
        )
        if not args.list_all_third_party and "nonSystemBundlesBefore" in res:
            res = dict(res)
            res["otherNonSystemBundles"] = [b for b in res.pop("nonSystemBundlesBefore") if b not in set(res["installedBefore"])]
        report["arkts"] = res
        if res.get("failed") or res.get("remaining"):
            exit_code = 1

    print(json.dumps(report, ensure_ascii=False, indent=2))
    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())
