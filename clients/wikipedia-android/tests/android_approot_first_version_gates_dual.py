"""Wikipedia Android P0 first-version gate verification (`application_root.startup.services-flags`).

Installs upstream prodDebug APK (r/50566 / 6a085362ecf7), launches MainActivity,
skips onboarding / dismisses overlays, inspects Explore, Search, More, and Settings UI
hierarchies to verify:
1. Core first-version navigation tabs (`Explore`, `Saved`, `Search`, `More`) are present.
2. Later-version gated entries (`Reading challenge`, `Home interests`, `Hybrid search`)
   are absent on r/50566 surfaces (matching Harmony's `harmony-version-gate-r50566-v1`).
Then force-stops and uninstalls cleanly.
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
        "feature": "application-root-first-version-gates",
        "serial": args.serial,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "counterpartOf": "harmony-version-gate-r50566-v1",
        "behaviors": {
            "coreFirstVersionTabsPresent": False,
            "laterVersionEntriesAbsent": False,
            "settingsSurfaceVerified": False,
        },
        "surfacesObserved": {},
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
        remote = f"/data/local/tmp/wiki-gates-{os.getpid()}.xml"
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

    def collect_labels(tree: ET.Element) -> list[str]:
        labels = []
        for n in tree.iter("node"):
            for attr in ("text", "content-desc"):
                val = (n.get(attr) or "").strip()
                if val and val not in labels:
                    labels.append(val)
        return labels

    def tap_node(node: ET.Element, name: str) -> None:
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
        command("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
        report["steps"].append({"name": name, "id": node.get("resource-id"), "text": node.get("text"), "realUi": True})
        time.sleep(0.9)

    def dismiss_overlays(tree: ET.Element) -> bool:
        for n in tree.iter("node"):
            rid = n.get("resource-id") or ""
            txt = (n.get("text") or "").strip()
            if rid == f"{package}:id/fragment_onboarding_skip_button":
                tap_node(n, "skip-onboarding")
                return True
            if rid == f"{package}:id/buttonView" and txt == "Got it":
                tap_node(n, "dismiss-got-it")
                return True
            if rid == f"{package}:id/closeButton":
                tap_node(n, "dismiss-close-button")
                return True
        return False

    lease = lock_path("ltb-android-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open("a+") as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command("uninstall", package)
            except Exception:
                pass
            report["install"] = command("install", "-r", str(apk), timeout=180)
            command("shell", "pm", "clear", package)
            command("shell", "am", "force-stop", package)
            command("shell", "am", "start", "-W", "-n", f"{package}/.main.MainActivity")
            time.sleep(3)

            explore_tree = None
            for idx in range(12):
                t = dump(f"main-{idx}")
                labels = collect_labels(t)
                if all(tab in labels for tab in ("Explore", "Saved", "Search", "More")):
                    explore_tree = t
                    report["surfacesObserved"]["explore"] = labels[:20]
                    break
                dismiss_overlays(t)
                time.sleep(1.2)
            assert explore_tree is not None, "Core first-version bottom nav tabs missing"
            report["behaviors"]["coreFirstVersionTabsPresent"] = True

            # Visit Search tab
            search_tabs = [n for n in explore_tree.iter("node") if (n.get("content-desc") or n.get("text") or "").strip() == "Search"]
            if search_tabs:
                tap_node(search_tabs[0], "tap-search-tab")
                stree = dump("search-tab")
                report["surfacesObserved"]["search"] = collect_labels(stree)[:20]

            # Visit More drawer + Settings
            more_tabs = [n for n in explore_tree.iter("node") if (n.get("content-desc") or n.get("text") or "").strip() == "More"]
            assert more_tabs, "More tab missing"
            tap_node(more_tabs[-1], "tap-more-tab")
            mtree = dump("more-menu")
            more_labels = collect_labels(mtree)
            report["surfacesObserved"]["more"] = more_labels[:20]

            settings_nodes = [n for n in mtree.iter("node") if (n.get("text") or "").strip() == "Settings"]
            assert settings_nodes, "Settings entry missing in More sheet"
            tap_node(settings_nodes[0], "tap-settings")
            time.sleep(1.0)
            set_tree = dump("settings-screen")
            set_labels = collect_labels(set_tree)
            report["surfacesObserved"]["settings"] = set_labels[:25]
            assert any("Wikipedia" in l or "Explore feed" in l or "General" in l for l in set_labels), set_labels
            report["behaviors"]["settingsSurfaceVerified"] = True

            # Assert later-version gated entries do not appear on r/50566 surfaces
            all_observed_lower = " | ".join(
                sum((v for v in report["surfacesObserved"].values()), [])
            ).lower()
            forbidden_later = ["reading challenge", "home interests", "hybrid search"]
            hits = [item for item in forbidden_later if item in all_observed_lower]
            assert not hits, f"Unexpected later-version entries surfaced on 50566: {hits}"
            report["behaviors"]["laterVersionEntriesAbsent"] = True

            report["passed"] = True
            report["verdict"] = "PASS"
        except Exception as exc:
            report["error"] = str(exc)
            try:
                dump("failure")
            except Exception:
                pass
            raise
        finally:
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
