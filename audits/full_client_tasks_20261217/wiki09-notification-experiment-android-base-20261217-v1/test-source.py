"""Real-emulator 4-way Android leg runner for wikipedia-android / 09_notification_experiment.

Runs either:
  --role base  (r/50614-r-2026-10-20, commit 992b34ca): opens More -> Settings ->
               Discover reading list, confirms UpdatesFrequencyView ("Updates ...") is visible.
  --role final (beta/50615-beta-2026-10-29, commit 566e03e1): enables Notifications Experiment V1
               (notificationsIsTestActive=true, ab_test_discover-notifications-test-1=1,
               recommendedReadingListEnabled=true, recommendedReadingListNotificationEnabled=true),
               opens Discover reading list, confirms Discover settings are rendered while
               UpdatesFrequencyView ("Updates ...") is hidden for experiment-eligible users.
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
        "androidRef": "r/50614-r-2026-10-20",
        "androidCommit": "992b34cad8fd6ead91f3de5cd504888e2a46265f",
        "productProfile": "task04_final",
    },
    "final": {
        "androidRef": "beta/50615-beta-2026-10-29",
        "androidCommit": "566e03e19d699542133210942a2199afa9619eb9",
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
    package = "org.wikipedia.dev"
    adb = str(android_sdk() / "platform-tools/adb.exe")

    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    report: dict = {
        "schemaVersion": 1,
        "kind": "full-upstream-client-real-ui-regression",
        "platform": "android",
        "projectId": "wikipedia-android",
        "taskId": "09_notification_experiment",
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
            "kind": f"upstream-devDebug-{args.role}",
            "sourcePath": str(apk.relative_to(ROOT)).replace("\\", "/") if apk.is_relative_to(ROOT) else str(apk),
        },
        "steps": [],
        "checks": {},
    }
    (out / "test-source.py").write_bytes(Path(__file__).read_bytes())
    report["testSourceSha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    remote_xml = f"/data/local/tmp/ltb-wiki09-{os.getpid()}.xml"
    remote_png = f"/sdcard/ltb-wiki09-{os.getpid()}.png"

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
        skip_text = [
            n for n in tree.iter("node")
            if (n.get("text") or "").strip() in (
                "Skip", "Not now", "No thanks", "Got it",
                "Continue without logging in", "Maybe later", "Dismiss", "Done", "Accept",
            )
            and n.get("bounds")
        ]
        if skip_text:
            tap_node(skip_text[0], f"dismiss-{skip_text[0].get('text')}")
            return True
        forward = [n for n in tree.iter("node") if (n.get("content-desc") or "") in ("Forward", "Next") and n.get("bounds")]
        if forward:
            tap_node(forward[0], "onboarding-forward")
            return True
        closes = [n for n in tree.iter("node") if (n.get("content-desc") or "") in ("Close", "Navigate up") and n.get("bounds")]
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
        get_started = [n for n in tree.iter("node") if (n.get("text") or "").strip() == "Get started" and n.get("bounds")]
        if get_started:
            tap_node(get_started[0], "onboarding-get-started")
            return True
        return False

    def wait_more_ready(timeout: int = 75) -> ET.Element:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(None)
            if matches(tree, f"{package}:id/nav_tab_more") or any(
                (n.get("text") or "").strip() == "More" for n in tree.iter("node")
            ):
                return tree
            dismiss_overlays(tree)
            time.sleep(1.0)
        raise AssertionError("Timed out waiting for Wikipedia navigation")

    def patch_prefs(ints: dict[str, int], bools: dict[str, bool], strs: dict[str, str] | None = None) -> None:
        raw = soft("shell", "run-as", package, "cat", f"shared_prefs/{package}_preferences.xml")
        if "<map" not in raw:
            raw = "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>\n<map>\n</map>\n"
        patched = raw
        for k, v in ints.items():
            tag = f'<int name="{k}" value="{v}" />'
            if f'<int name="{k}"' in patched:
                patched = re.sub(rf'<int name="{re.escape(k)}"[^/]*/>', tag, patched, count=1)
            else:
                patched = patched.replace("</map>", f"    {tag}\n</map>")
        for k, v in bools.items():
            bval = "true" if v else "false"
            tag = f'<boolean name="{k}" value="{bval}" />'
            if f'<boolean name="{k}"' in patched:
                patched = re.sub(rf'<boolean name="{re.escape(k)}"[^/]*/>', tag, patched, count=1)
            else:
                patched = patched.replace("</map>", f"    {tag}\n</map>")
        for k, v in (strs or {}).items():
            tag = f'<string name="{k}">{v}</string>'
            if f'<string name="{k}"' in patched:
                patched = re.sub(rf'<string name="{re.escape(k)}"[^>]*>[^<]*</string>', tag, patched, count=1)
            else:
                patched = patched.replace("</map>", f"    {tag}\n</map>")
        tmp_local = out / "_tmp_prefs.xml"
        tmp_local.write_text(patched, encoding="utf8")
        remote_tmp = f"/data/local/tmp/ltb-prefs-{os.getpid()}.xml"
        command("push", str(tmp_local), remote_tmp)
        command("shell", "run-as", package, "cp", remote_tmp, f"shared_prefs/{package}_preferences.xml")
        soft("shell", "rm", "-f", remote_tmp)
        tmp_local.unlink(missing_ok=True)

    lock_f = lock_path("ltb-android-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lock_f.open("a+") as lease:
        flock(lease, LOCK_EX)
        try:
            (out / "failure.xml").unlink(missing_ok=True)
            (out / "failure.png").unlink(missing_ok=True)
            soft("uninstall", package)
            soft("uninstall", "org.wikipedia")
            install_out = command("install", "-r", str(apk), timeout=180)
            assert "Success" in install_out, install_out
            report["installOutput"] = install_out.strip()

            command("shell", "am", "force-stop", package)
            command("shell", "am", "start", "-W", "-n", f"{package}/org.wikipedia.main.MainActivity")
            time.sleep(2.5)
            wait_more_ready(timeout=75)

            command("shell", "am", "force-stop", package)
            patch_prefs(
                {"ab_test_discover-notifications-test-1": 1},
                {
                    "recommendedReadingListEnabled": True,
                    "recommendedReadingListNotificationEnabled": True,
                    "recommendedReadingListOnboardingShown": True,
                    "notificationsIsTestActive": True,
                },
                {"recommendedReadingListSource": "HISTORY"},
            )
            report["prefsPatched"] = {
                "ab_test_discover-notifications-test-1": 1,
                "recommendedReadingListEnabled": True,
                "recommendedReadingListNotificationEnabled": True,
                "recommendedReadingListOnboardingShown": True,
                "notificationsIsTestActive": True,
                "recommendedReadingListSource": "HISTORY",
            }
            command("shell", "am", "start", "-W", "-n", f"{package}/org.wikipedia.main.MainActivity")
            time.sleep(2.0)
            tree = wait_more_ready(timeout=60)

            more_nodes = matches(tree, f"{package}:id/nav_tab_more") or [
                n for n in tree.iter("node") if (n.get("text") or "").strip() == "More"
            ]
            assert more_nodes, "More tab missing"
            tap_node(more_nodes[0], "tap-more")
            time.sleep(1.0)

            settings_nodes = [n for n in dump(None).iter("node") if (n.get("text") or "").strip() == "Settings"]
            assert settings_nodes, "Settings button missing"
            tap_node(settings_nodes[0], "open-settings")
            time.sleep(1.2)

            rrl_node = None
            for idx in range(10):
                t = dump(None)
                hits = [
                    n for n in t.iter("node")
                    if (n.get("text") or "").strip() in ("Discover reading list", "Discover collection", "Recommended reading list")
                ]
                if hits:
                    rrl_node = hits[0]
                    break
                command("shell", "input", "swipe", "540", "1700", "540", "700", "400")
                report["steps"].append({"name": f"scroll-settings-{idx}", "realUi": True})
                time.sleep(0.5)
            assert rrl_node is not None, "Discover reading list item missing in Settings"
            tap_node(rrl_node, "open-discover-settings")
            time.sleep(1.8)

            scr_tree = dump(f"{args.role}-discover-settings")
            capture(f"{args.role}-discover-settings")
            scr_texts = [n.get("text").strip() for n in scr_tree.iter("node") if (n.get("text") or "").strip()]
            has_discover_built = any("How Discover is built" in tx or "Based on your" in tx for tx in scr_texts)
            has_updates_freq = any(re.match(r"^Updates\s+(daily|weekly|monthly)", tx, re.I) for tx in scr_texts)

            if args.role == "base":
                assert has_discover_built and has_updates_freq, f"Expected Discover + Updates frequency in base: {scr_texts[:30]}"
                report["checks"] = {
                    "discoverSettingsReachable": True,
                    "updateFrequencySelectorVisible": True,
                    "observedTexts": scr_texts[:30],
                }
                report["passed"] = True
            else:
                assert has_discover_built, f"Discover settings did not render: {scr_texts[:30]}"
                assert not has_updates_freq, f"Expected Updates frequency hidden for experiment treatment: {scr_texts[:30]}"
                report["checks"] = {
                    "discoverSettingsReachable": True,
                    "experimentEnforcedWeeklyScheduleFrequencyHidden": True,
                    "observedTexts": scr_texts[:30],
                }
                report["passed"] = True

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
