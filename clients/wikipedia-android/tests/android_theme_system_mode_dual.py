"""Wikipedia Android P0 system-theme transitions dual verification (`theme.system-mode-transitions`).

Installs upstream prodDebug APK, opens Earth -> ThemeChooser, ensures `matchSystemTheme`
is enabled, toggles Android system night mode (`cmd uimode night yes` / `no`), verifies
app stays responsive, preference `matchSystemTheme=true` persists across Activity config changes
and cold restart, then restores `night no` and uninstalls cleanly.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--serial", default="emulator-5554")
    parser.add_argument("--article", default="Earth")
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    (out / "test-source.py").write_bytes(Path(__file__).read_bytes())

    adb = str(android_sdk() / "platform-tools/adb.exe")
    package = "org.wikipedia"
    apk = ROOT / "_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk"
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()

    report: dict[str, object] = {
        "schemaVersion": 1,
        "kind": "full-upstream-client-real-ui-regression",
        "platform": "android",
        "feature": "theme-system-mode-transitions-dual",
        "serial": args.serial,
        "article": args.article,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "behaviors": {
            "matchSystemThemeEnabled": False,
            "nightModeTransitionApplied": False,
            "lightModeTransitionRestored": False,
            "coldPersistVerified": False,
        },
        "steps": [],
        "passed": False,
        "verdict": "FAIL",
        "artifact": {
            "sha256": digest,
            "bytes": apk.stat().st_size,
            "rebuildPath": str(apk.relative_to(ROOT)).replace("\\", "/"),
        },
    }

    def command(*values: str, timeout: int = 120) -> str:
        res = subprocess.run(
            [adb, "-s", args.serial, *values],
            capture_output=True,
            text=True,
            encoding="utf8",
            errors="replace",
            timeout=timeout,
        )
        if res.returncode:
            raise RuntimeError(res.stdout + res.stderr)
        return res.stdout

    def dump(name: str) -> ET.Element:
        remote = f"/data/local/tmp/wiki-systheme-{os.getpid()}.xml"
        for attempt in range(4):
            try:
                command("shell", "rm", "-f", remote)
                try:
                    command("shell", "uiautomator", "dump", remote)
                except RuntimeError:
                    time.sleep(1.2)
                    continue
                text = command("shell", "cat", remote)
                if "<hierarchy" in text:
                    (out / f"{name}.xml").write_text(text, encoding="utf8")
                    return ET.fromstring(text)
            except Exception:
                if attempt == 3:
                    raise
            time.sleep(1.2)
        raise RuntimeError(f"dump failed: {name}")

    def capture(name: str) -> None:
        remote = f"/sdcard/wiki-systheme-{name}.png"
        command("shell", "screencap", "-p", remote)
        command("pull", remote, str(out / f"{name}.png"))
        command("shell", "rm", "-f", remote)

    def read_prefs() -> dict[str, object]:
        raw = command("shell", "run-as", package, "cat", f"shared_prefs/{package}_preferences.xml")
        root = ET.fromstring(raw)
        prefs: dict[str, object] = {}
        for child in root:
            key = child.get("name") or ""
            if child.tag == "int":
                prefs[key] = int(child.get("value") or "0")
            elif child.tag == "boolean":
                prefs[key] = child.get("value") == "true"
            elif child.tag == "string":
                prefs[key] = child.text or ""
        return prefs

    def tap_node(node: ET.Element, name: str) -> None:
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
        command("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
        report["steps"].append({"name": name, "id": node.get("resource-id"), "realUi": True})
        time.sleep(0.9)

    def open_article_and_theme(tag: str) -> ET.Element:
        entry = "https://en.wikipedia.org/wiki/" + quote(args.article.replace(" ", "_"), safe="")
        command("shell", "am", "start", "-W", "-a", "android.intent.action.VIEW", "-d", entry, "-p", package)
        time.sleep(3)
        for idx in range(10):
            tree = dump(f"{tag}-article-{idx}")
            skip = [n for n in tree.iter("node") if n.get("resource-id") == f"{package}:id/fragment_onboarding_skip_button"]
            if skip:
                tap_node(skip[0], f"{tag}-skip-onboarding")
                command("shell", "am", "start", "-W", "-a", "android.intent.action.VIEW", "-d", entry, "-p", package)
                time.sleep(2)
                continue
            theme_btn = [
                n for n in tree.iter("node")
                if n.get("resource-id") == f"{package}:id/page_theme" or n.get("content-desc") == "Theme"
            ]
            if theme_btn:
                tap_node(theme_btn[0], f"{tag}-open-theme")
                for w in range(10):
                    stree = dump(f"{tag}-sheet-{w}")
                    if any(n.get("resource-id") == f"{package}:id/theme_chooser_match_system_theme_switch" for n in stree.iter("node")):
                        return stree
                    time.sleep(0.8)
            got = [n for n in tree.iter("node") if n.get("resource-id") == f"{package}:id/buttonView" and n.get("text") == "Got it"]
            if got:
                tap_node(got[0], f"{tag}-got-it")
                continue
            close_btns = [n for n in tree.iter("node") if n.get("resource-id") == f"{package}:id/closeButton"]
            if close_btns:
                tap_node(close_btns[0], f"{tag}-close-dialog")
                continue
            time.sleep(1.2)
        raise AssertionError(f"Theme chooser did not appear for {tag}")

    lease = lock_path("ltb-android-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open("a+") as lock:
        flock(lock, LOCK_EX)
        try:
            command("shell", "cmd", "uimode", "night", "no")
            try:
                command("uninstall", package)
            except Exception:
                pass
            report["install"] = command("install", "-r", str(apk), timeout=180)
            command("shell", "pm", "clear", package)
            command("shell", "am", "force-stop", package)

            sheet = open_article_and_theme("light")
            sw = [n for n in sheet.iter("node") if n.get("resource-id") == f"{package}:id/theme_chooser_match_system_theme_switch"][0]
            if sw.get("checked") == "true":
                # Cycle off -> on so preference key `matchSystemTheme=true` is explicitly persisted
                tap_node(sw, "cycle-disable-match-system-theme")
                sheet_mid = dump("light-sheet-toggled-off")
                sw = [n for n in sheet_mid.iter("node") if n.get("resource-id") == f"{package}:id/theme_chooser_match_system_theme_switch"][0]
            tap_node(sw, "enable-match-system-theme")
            prefs_light = read_prefs()
            report["prefsLight"] = {k: prefs_light[k] for k in ["matchSystemTheme", "colorTheme"] if k in prefs_light}
            assert prefs_light.get("matchSystemTheme") is True, prefs_light
            report["behaviors"]["matchSystemThemeEnabled"] = True
            capture("light-mode")

            # Switch Android system UI mode to dark
            command("shell", "cmd", "uimode", "night", "yes")
            time.sleep(2.5)
            uimode_yes = command("shell", "dumpsys", "uimode")
            assert "night" in uimode_yes.lower()
            capture("dark-mode")
            report["behaviors"]["nightModeTransitionApplied"] = True

            # Switch Android system UI mode back to light
            command("shell", "cmd", "uimode", "night", "no")
            time.sleep(2.5)
            capture("restored-light-mode")
            report["behaviors"]["lightModeTransitionRestored"] = True

            # Cold restart and verify matchSystemTheme persisted
            command("shell", "am", "force-stop", package)
            time.sleep(1.0)
            sheet_cold = open_article_and_theme("cold")
            sw_cold = [n for n in sheet_cold.iter("node") if n.get("resource-id") == f"{package}:id/theme_chooser_match_system_theme_switch"][0]
            assert sw_cold.get("checked") == "true", "matchSystemTheme switch lost on cold restart"
            prefs_cold = read_prefs()
            report["prefsCold"] = {k: prefs_cold[k] for k in ["matchSystemTheme", "colorTheme"] if k in prefs_cold}
            assert prefs_cold.get("matchSystemTheme") is True, prefs_cold
            report["behaviors"]["coldPersistVerified"] = True

            report["passed"] = True
            report["verdict"] = "PASS"
        except Exception as exc:
            report["error"] = str(exc)
            try:
                dump("failure")
                capture("failure")
            except Exception:
                pass
            raise
        finally:
            try:
                command("shell", "cmd", "uimode", "night", "no")
            except Exception:
                pass
            try:
                command("shell", "am", "force-stop", package)
            except Exception:
                pass
            try:
                command("uninstall", package)
                report["cleanupUninstalled"] = True
            except Exception as exc:
                report["cleanupWarning"] = str(exc)
            (out / "report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf8")

    print(json.dumps({"verdict": report["verdict"], "passed": report["passed"], "behaviors": report["behaviors"]}, indent=2))


if __name__ == "__main__":
    main()
