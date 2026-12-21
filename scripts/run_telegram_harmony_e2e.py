#!/usr/bin/env python3
"""Boot LTB_API23 HarmonyOS emulator, install Telegram HAP, verify NAPI + multi-page UI, and capture evidence."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
import sys
import time
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(SCRIPT_DIR))
from ltb_paths import hdc_bin  # noqa: E402

ROOT = SCRIPT_DIR.parent
EMU_EXE = Path(r"D:\Envs\Huawei\EmulatorRuntime\Emulator.exe")
INSTANCES_DIR = ROOT.parent / "harmony_devices"
AVD_NAME = "LTB_API23"
BUNDLE = "org.telegram.messenger.harmony"
HAP_PATH = ROOT / "clients" / "telegram-android" / "harmony" / "entry" / "build" / "default" / "outputs" / "default" / "entry-default-unsigned.hap"


def _hdc_targets(hdc: str) -> list[str]:
    res = subprocess.run([hdc, "list", "targets"], capture_output=True, text=True, encoding="utf-8", errors="replace")
    lines = [l.strip() for l in res.stdout.splitlines() if l.strip() and "[Empty]" not in l]
    return lines


def _walk_attrs(node: dict[str, Any]) -> list[dict[str, Any]]:
    out = [node.get("attributes", {})]
    for ch in node.get("children", []):
        out.extend(_walk_attrs(ch))
    return out


def _center_of_text(rows: list[dict[str, Any]], needle: str) -> tuple[int, int] | None:
    for r in rows:
        if r.get("visible") == "true" and needle in (r.get("text") or ""):
            m = re.findall(r"\d+", r.get("bounds", ""))
            if len(m) == 4:
                x1, y1, x2, y2 = map(int, m)
                return (x1 + x2) // 2, (y1 + y2) // 2
    return None


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--evidence", type=Path, default=ROOT / "audits" / "full_client_tasks_20261217" / "tg_harmony_emulator_e2e_v1")
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    hdc = str(hdc_bin())

    if not HAP_PATH.is_file():
        raise FileNotFoundError(f"Missing HAP: {HAP_PATH}")

    started_emu = False
    targets = _hdc_targets(hdc)
    if not targets:
        subprocess.Popen(
            [str(EMU_EXE), "-start", AVD_NAME, "-instancePath", str(INSTANCES_DIR), "-bootmode", "snapshot", "-hdcPort", "15555"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        started_emu = True
        deadline = time.monotonic() + 180
        while time.monotonic() < deadline:
            subprocess.run([hdc, "tconn", "127.0.0.1:15555"], capture_output=True, text=True)
            targets = _hdc_targets(hdc)
            if targets:
                probe = subprocess.run([hdc, "-t", targets[0], "shell", "getprop", "sys.boot_completed"], capture_output=True, text=True)
                if "1" in probe.stdout:
                    break
            time.sleep(3)
        if not targets:
            raise RuntimeError("LTB_API23 failed to appear in hdc list targets")
        time.sleep(8)

    serial = targets[0]

    def cmd(*values: str, timeout: int = 90) -> str:
        res = subprocess.run([hdc, "-t", serial, *values], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout)
        if res.returncode != 0 or "[Fail]" in res.stdout:
            raise RuntimeError(res.stdout + res.stderr)
        return res.stdout

    def dump(name: str) -> list[dict[str, Any]]:
        for _ in range(8):
            resp = cmd("shell", "uitest", "dumpLayout")
            m = re.search(r"/data/\S+\.json", resp)
            if m:
                payload = cmd("shell", "cat", m.group())
                (out / f"{name}.json").write_text(payload, encoding="utf-8")
                return _walk_attrs(json.loads(payload))
            time.sleep(1)
        raise RuntimeError(f"dumpLayout failed for {name}")

    def screencap(name: str) -> str:
        resp = cmd("shell", "uitest", "screenCap", "-p", f"/data/local/tmp/{name}.png")
        local = out / f"{name}.png"
        cmd("file", "recv", f"/data/local/tmp/{name}.png", str(local))
        return str(local.relative_to(ROOT)).replace("\\", "/")

    report: dict[str, Any] = {
        "schemaVersion": 1,
        "projectId": "telegram-android",
        "bundle": BUNDLE,
        "avd": AVD_NAME,
        "serial": serial,
        "hapSha256": hashlib.sha256(HAP_PATH.read_bytes()).hexdigest(),
        "hapBytes": HAP_PATH.stat().st_size,
        "nativeVerified": False,
        "timelinePageVerified": False,
        "starsPageBoostVerified": False,
        "passed": False,
    }

    try:
        try:
            cmd("uninstall", BUNDLE)
        except Exception:
            pass
        cmd("install", "-r", str(HAP_PATH), timeout=120)
        cmd("shell", "aa", "force-stop", BUNDLE)
        cmd("shell", "aa", "start", "-b", BUNDLE, "-a", "EntryAbility")

        home_rows: list[dict[str, Any]] = []
        deadline = time.monotonic() + 35
        while time.monotonic() < deadline:
            home_rows = dump("tg-home")
            texts = " ".join((r.get("text") or "") for r in home_rows if r.get("visible") == "true")
            if "NAPI libtelegram_native.so OK" in texts:
                report["nativeVerified"] = True
                report["nativeBannerText"] = next((r.get("text") for r in home_rows if "NAPI libtelegram_native.so OK" in (r.get("text") or "")), "")
                break
            time.sleep(1)
        report["homeScreenshot"] = screencap("tg-home")
        if not report["nativeVerified"]:
            raise RuntimeError("Native NAPI banner not verified on home screen")

        # Navigate to ChatTimelinePage
        pt = _center_of_text(home_rows, "Open Chat Timeline & Topics")
        if pt is None:
            raise RuntimeError("ChatTimelinePage button not found")
        cmd("shell", "uitest", "uiInput", "click", str(pt[0]), str(pt[1]))
        time.sleep(1.5)
        tl_rows = dump("tg-timeline")
        tl_texts = " ".join((r.get("text") or "") for r in tl_rows if r.get("visible") == "true")
        report["timelinePageVerified"] = ("Timeline: General" in tl_texts) and ("Video quality: auto" in tl_texts)

        back_pt = _center_of_text(tl_rows, "Back")
        if back_pt is not None:
            cmd("shell", "uitest", "uiInput", "click", str(back_pt[0]), str(back_pt[1]))
            time.sleep(1.2)

        # Navigate to StarsAndGiftsPage and click Boost Channel
        home_rows2 = dump("tg-home-2")
        st_pt = _center_of_text(home_rows2, "Stars, Boosts & Gifts")
        if st_pt is not None:
            cmd("shell", "uitest", "uiInput", "click", str(st_pt[0]), str(st_pt[1]))
            time.sleep(1.5)
            stars_rows = dump("tg-stars-before")
            boost_pt = _center_of_text(stars_rows, "Boost Channel")
            if boost_pt is not None:
                cmd("shell", "uitest", "uiInput", "click", str(boost_pt[0]), str(boost_pt[1]))
                time.sleep(1.0)
                stars_after = dump("tg-stars-after")
                after_texts = " ".join((r.get("text") or "") for r in stars_after if r.get("visible") == "true")
                report["starsPageBoostVerified"] = "Channel Boost Level: 1" in after_texts
                report["starsScreenshot"] = screencap("tg-stars-after")

        report["passed"] = bool(report["nativeVerified"] and report["timelinePageVerified"] and report["starsPageBoostVerified"])
    finally:
        try:
            cmd("shell", "aa", "force-stop", BUNDLE)
        except Exception:
            pass
        try:
            cmd("uninstall", BUNDLE)
            report["uninstalled"] = True
        except Exception:
            report["uninstalled"] = False
        if started_emu:
            subprocess.run([str(EMU_EXE), "-stop", AVD_NAME], capture_output=True, text=True, timeout=60)
        (out / "report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(json.dumps(report, indent=2, ensure_ascii=False))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
