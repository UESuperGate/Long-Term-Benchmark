"""Wikipedia Android P0 Featured Widget offline refresh/cold cache verification (`widgets.featured.offline-refresh-cache`).

Installs upstream prodDebug APK, skips onboarding, adds the Wikipedia Featured page
widget to the Android home screen, waits for `widget_content_title` to load online,
cuts connectivity (airplane mode + wifi/data off), kills `org.wikipedia` background process,
taps the Featured widget, verifies offline cached launch into the article reader,
restores connectivity, and uninstalls cleanly.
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

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--serial", default="emulator-5554")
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
        "feature": "widgets-featured-offline-refresh-cache",
        "serial": args.serial,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "counterpartOf": "featured-widget-offline-v2",
        "behaviors": {
            "featuredWidgetPopulatedOnline": False,
            "coldProcessOffline": False,
            "offlineWidgetLaunchArticle": False,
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

    def command(*values: str, timeout: int = 90) -> str:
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
        remote = f"/data/local/tmp/wiki-widget-off-{os.getpid()}.xml"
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
        remote = f"/sdcard/wiki-widget-off-{name}.png"
        command("shell", "screencap", "-p", remote)
        command("pull", remote, str(out / f"{name}.png"))
        command("shell", "rm", "-f", remote)

    def tap_node(node: ET.Element, name: str) -> None:
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
        command("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
        report["steps"].append({"name": name, "id": node.get("resource-id"), "text": node.get("text"), "realUi": True})
        time.sleep(0.9)

    def wait_node(value: str, name: str, field: str = "resource-id", timeout: int = 60) -> list[ET.Element]:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            t = dump(name)
            found = [n for n in t.iter("node") if (n.get(field) or "") == value and n.get("enabled") == "true"]
            if found and (field != "resource-id" or value != f"{package}:id/widget_content_title" or (found[-1].get("text") or "").strip()):
                return found
            time.sleep(1.2)
        raise AssertionError(f"Timed out waiting for {field}={value}")

    lease = lock_path("ltb-android-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open("a+") as lock:
        flock(lock, LOCK_EX)
        try:
            command("shell", "cmd", "connectivity", "airplane-mode", "disable")
            command("shell", "svc", "wifi", "enable")
            command("shell", "svc", "data", "enable")
            try:
                command("uninstall", package)
            except Exception:
                pass
            report["install"] = command("install", "-r", str(apk), timeout=180)
            command("shell", "pm", "clear", package)
            command("shell", "am", "start", "-W", "-n", f"{package}/.main.MainActivity")
            time.sleep(3)

            # Skip onboarding if present so app cache initializes cleanly
            t0 = dump("startup")
            skip = [n for n in t0.iter("node") if n.get("resource-id") == f"{package}:id/fragment_onboarding_skip_button"]
            if skip:
                tap_node(skip[0], "skip-onboarding")
                time.sleep(1.5)

            # Check home screen or add Wikipedia featured widget
            command("shell", "input", "keyevent", "3")
            time.sleep(1.5)
            ht = dump("home-initial")
            existing = [n for n in ht.iter("node") if (n.get("content-desc") or "") == "Wikipedia featured page"]
            if not existing:
                command("shell", "input", "swipe", "540", "1800", "540", "1800", "750")
                time.sleep(1.0)
                tap_node(wait_node("Widgets", "widgets-menu", "text")[0], "open-widgets")
                tap_node(wait_node("Search", "search-widgets", "content-desc")[0], "search-widgets")
                command("shell", "input", "text", "Wikipedia")
                time.sleep(1.2)
                wt = dump("wikipedia-widgets")
                headers = [
                    n for n in wt.iter("node")
                    if n.get("text") == "Wikipedia" and n.get("class") == "android.widget.TextView"
                    and int(re.findall(r"\d+", n.get("bounds", "0 0 0 0"))[1]) > 400
                ]
                assert headers, "Wikipedia widget provider not found"
                # Use matching provider index (last or index 2 when multiple providers shown)
                provider = headers[2] if len(headers) > 2 else headers[-1]
                tap_node(provider, "select-wikipedia-provider")
                previews = wait_node("com.android.launcher3.widgetpicker:id/widget_preview", "widget-preview")
                tap_node(previews[1] if len(previews) > 1 else previews[0], "pick-featured-widget")
                tap_node(wait_node("Add Wikipedia featured page widget", "add-featured", "content-desc")[0], "add-featured-widget")
                time.sleep(2.0)

            command("shell", "input", "keyevent", "3")
            titles = wait_node(f"{package}:id/widget_content_title", "featured-loaded", timeout=120)
            featured_title = (titles[-1].get("text") or "").strip()
            assert featured_title, "Featured widget title empty"
            report["featuredTitle"] = featured_title
            report["behaviors"]["featuredWidgetPopulatedOnline"] = True
            capture("01-widget-online")

            # Cut network connectivity and kill app background process
            command("shell", "cmd", "connectivity", "airplane-mode", "enable")
            command("shell", "svc", "wifi", "disable")
            command("shell", "svc", "data", "disable")
            time.sleep(1.5)
            for _ in range(12):
                command("shell", "am", "kill", package)
                time.sleep(0.8)
                pid_out = subprocess.run([adb, "-s", args.serial, "shell", "pidof", package], capture_output=True, text=True).stdout.strip()
                if not pid_out:
                    report["behaviors"]["coldProcessOffline"] = True
                    break
            assert report["behaviors"]["coldProcessOffline"], "Process did not terminate before offline widget tap"

            # Tap widget while offline & verify cold launch opens cached article or reader
            w_target = wait_node("Wikipedia featured page", "widget-offline-target", "content-desc", timeout=30)
            tap_node(w_target[-1], "tap-featured-widget-offline")
            for idx in range(25):
                rt = dump(f"offline-open-{idx}")
                rids = {n.get("resource-id") or "" for n in rt.iter("node")}
                pkgs = {n.get("package") or "" for n in rt.iter("node")}
                if package in pkgs and any(r in rids for r in (f"{package}:id/page_web_view", f"{package}:id/page_contents", f"{package}:id/page_save")):
                    report["behaviors"]["offlineWidgetLaunchArticle"] = True
                    capture("02-offline-opened")
                    break
                time.sleep(1.2)
            assert report["behaviors"]["offlineWidgetLaunchArticle"], "Featured widget did not open article surface while offline"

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
                command("shell", "cmd", "connectivity", "airplane-mode", "disable")
                command("shell", "svc", "wifi", "enable")
                command("shell", "svc", "data", "enable")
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
