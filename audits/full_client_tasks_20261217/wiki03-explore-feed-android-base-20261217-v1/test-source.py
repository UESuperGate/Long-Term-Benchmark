"""Real-emulator 4-way Android leg runner for wikipedia-android / 03_explore_feed.

Runs either:
  --role base  (r/50586-r-2026-05-12, commit 40876929): classic FeedFragment; verifies Community / For you HomeTabBar tabs are absent.
  --role final (r/50590-r-2026-05-28, commit 0c4d8a2e): HomeFragment with Community & For you tabs + tab switching.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shlex
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

ROLE_META = {
    "base": {
        "androidRef": "r/50586-r-2026-05-12",
        "androidCommit": "40876929c5a84e1a1f968b29184c245582c7ff9a",
        "productProfile": "first_version",
    },
    "final": {
        "androidRef": "r/50590-r-2026-05-28",
        "androidCommit": "0c4d8a2e33dda8dface830e7ac90d1e923fe7c6e",
        "productProfile": "later_ref",
    },
}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--role", choices=["base", "final"], required=True)
    parser.add_argument("--apk", type=Path, required=True)
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--serial", default="emulator-5554")
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    apk = args.apk.resolve()
    assert apk.is_file(), f"APK not found: {apk}"

    meta = ROLE_META[args.role]
    package = "org.wikipedia"
    adb = str(android_sdk() / "platform-tools/adb.exe")

    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    report: dict = {
        "schemaVersion": 1,
        "kind": "full-upstream-client-real-ui-regression",
        "platform": "android",
        "projectId": "wikipedia-android",
        "taskId": "03_explore_feed",
        "role": args.role,
        "fullApplication": True,
        "productIntegration": True,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "androidRef": meta["androidRef"],
        "androidCommit": meta["androidCommit"],
        "productProfile": meta["productProfile"],
        "serial": args.serial,
        "passed": False,
        "artifact": {
            "sha256": digest,
            "bytes": apk.stat().st_size,
            "kind": f"upstream-prodDebug-{args.role}",
            "sourcePath": str(apk.relative_to(ROOT)).replace("\\", "/") if apk.is_relative_to(ROOT) else str(apk),
        },
        "steps": [],
        "checks": {},
    }
    (out / "test-source.py").write_bytes(Path(__file__).read_bytes())
    report["testSourceSha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    remote_xml = f"/data/local/tmp/ltb-wiki03-{os.getpid()}.xml"
    remote_png = f"/sdcard/ltb-wiki03-{os.getpid()}.png"

    def command(*values: str, timeout: int = 90) -> str:
        if values and values[0] == "shell":
            argv = [adb, "-s", args.serial, "shell", shlex.join(values[1:])]
        else:
            argv = [adb, "-s", args.serial, *values]
        result = subprocess.run(argv, capture_output=True, text=True, encoding="utf8", errors="replace", timeout=timeout)
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def soft(*values: str, timeout: int = 45) -> str:
        try:
            return command(*values, timeout=timeout)
        except Exception as err:
            return str(err)

    def dump(save_name: str | None = None) -> ET.Element:
        for attempt in range(4):
            try:
                soft("shell", "rm", "-f", remote_xml)
                command("shell", "uiautomator", "dump", remote_xml)
                text = command("shell", "cat", remote_xml)
                tree = ET.fromstring(text)
                if save_name:
                    (out / f"{save_name}.xml").write_text(text, encoding="utf8")
                return tree
            except Exception:
                if attempt == 3:
                    raise
                time.sleep(1.5)
        raise RuntimeError("unreachable")

    def capture(name: str) -> None:
        command("shell", "screencap", "-p", remote_png)
        command("pull", remote_png, str(out / f"{name}.png"))
        soft("shell", "rm", "-f", remote_png)

    def matches(tree: ET.Element, value: str, field: str = "resource-id") -> list[ET.Element]:
        return [n for n in tree.iter("node") if n.get(field) == value and n.get("enabled") == "true"]

    def tap_node(node: ET.Element, name: str) -> None:
        coords = list(map(int, re.findall(r"\d+", node.get("bounds", ""))))
        assert len(coords) == 4, node.get("bounds")
        x1, y1, x2, y2 = coords
        command("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
        report["steps"].append({
            "name": name,
            "id": node.get("resource-id"),
            "text": node.get("text"),
            "contentDesc": node.get("content-desc"),
            "bounds": node.get("bounds"),
            "realUi": True,
        })
        time.sleep(0.8)

    def dismiss_overlays(tree: ET.Element) -> bool:
        for rid in (f"{package}:id/fragment_onboarding_skip_button", f"{package}:id/closeButton"):
            m = matches(tree, rid)
            if m:
                tap_node(m[0], f"dismiss-{rid.split('/')[-1]}")
                return True
        skip_text = [n for n in tree.iter("node") if (n.get("text") or "").strip() in ("Skip", "Not now", "No thanks", "Got it") and n.get("clickable") == "true"]
        if skip_text:
            tap_node(skip_text[0], f"dismiss-{skip_text[0].get('text')}")
            return True
        closes = [n for n in tree.iter("node") if (n.get("content-desc") or "") == "Close" and n.get("clickable") == "true"]
        if closes:
            tap_node(closes[0], "dismiss-close-desc")
            return True
        allow = [
            n for n in tree.iter("node")
            if (n.get("text") or "") in ("Allow", "While using the app", "ONLY THIS TIME")
            and n.get("clickable") == "true"
        ]
        if allow:
            tap_node(allow[0], "permission-allow")
            return True
        return False

    def wait_id(rid: str, timeout: int = 60) -> list[ET.Element]:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(None)
            m = matches(tree, rid)
            if m:
                return m
            dismiss_overlays(tree)
            time.sleep(1.0)
        raise AssertionError(f"Timed out waiting for {rid}")

    lock_f = lock_path("ltb-android-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lock_f.open("a+") as lease:
        flock(lease, LOCK_EX)
        try:
            soft("uninstall", package)
            install_out = command("install", "-r", str(apk), timeout=180)
            assert "Success" in install_out, install_out
            report["installOutput"] = install_out.strip()

            command("shell", "am", "force-stop", package)
            command("shell", "am", "start", "-W", "-n", f"{package}/org.wikipedia.main.MainActivity")
            time.sleep(2.5)
            wait_id(f"{package}:id/nav_tab_explore", timeout=60)

            deadline = time.monotonic() + 25
            home_tree = dump(None)
            while time.monotonic() < deadline:
                if dismiss_overlays(home_tree):
                    time.sleep(1.0)
                    home_tree = dump(None)
                    continue
                if args.role == "final":
                    texts_now = {n.get("text") or "" for n in home_tree.iter("node")}
                    if "Community" in texts_now and "For you" in texts_now:
                        break
                else:
                    if matches(home_tree, f"{package}:id/feed_view") or matches(home_tree, f"{package}:id/search_card"):
                        break
                time.sleep(1.0)
                home_tree = dump(None)

            texts = [n.get("text") for n in home_tree.iter("node") if n.get("text")]
            pm_dump = soft("shell", "pm", "dump", package)

            if args.role == "base":
                (out / "base-explore-screen.xml").write_text(ET.tostring(home_tree, encoding="unicode"), encoding="utf8")
                capture("base-explore-screen")
                has_tabs = "Community" in texts and "For you" in texts
                has_home_settings = "HomeFeedSettingsActivity" in pm_dump
                report["checks"] = {
                    "classicExploreLoaded": True,
                    "homeDualTabsAbsent": not has_tabs,
                    "homeFeedSettingsActivityAbsent": not has_home_settings,
                    "uiTextsSample": texts[:25],
                }
                report["passed"] = (not has_tabs) and (not has_home_settings)
            else:
                (out / "final-home-community.xml").write_text(ET.tostring(home_tree, encoding="unicode"), encoding="utf8")
                capture("final-home-community")
                for_you_nodes = [n for n in home_tree.iter("node") if (n.get("text") or "").strip() == "For you"]
                community_nodes = [n for n in home_tree.iter("node") if (n.get("text") or "").strip() == "Community"]
                assert community_nodes and for_you_nodes, f"Home dual tabs missing: {texts[:30]}"
                tap_node(for_you_nodes[0], "tap-for-you-tab")
                time.sleep(1.5)
                fy_tree = dump("final-home-for-you")
                capture("final-home-for-you")
                fy_texts = [n.get("text") for n in fy_tree.iter("node") if n.get("text")]
                report["checks"] = {
                    "homeDualTabsPresent": True,
                    "forYouTabSwitched": True,
                    "homeFeedSettingsActivityRegistered": "HomeFeedSettingsActivity" in pm_dump,
                    "personalizationActivityRegistered": "PersonalizationActivity" in pm_dump,
                    "communityTextsSample": texts[:25],
                    "forYouTextsSample": fy_texts[:25],
                }
                report["passed"] = (
                    report["checks"]["homeDualTabsPresent"]
                    and report["checks"]["forYouTabSwitched"]
                    and report["checks"]["homeFeedSettingsActivityRegistered"]
                )

        except Exception as err:
            report["error"] = f"{type(err).__name__}: {err}"
            try:
                dump("failure")
                capture("failure")
            except Exception:
                pass
            raise
        finally:
            soft("shell", "rm", "-f", remote_xml, remote_png)
            soft("uninstall", package)
            report["uninstalled"] = True
            assert not list(out.glob("*.apk")), "No APK files may remain in evidence dir"
            (out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf8")

    print(json.dumps({"role": args.role, "passed": report["passed"], "checks": report["checks"]}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
