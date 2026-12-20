"""Real-emulator 4-way Android leg runner for wikipedia-android / 06_donation_reminder_v3.

Runs either:
  --role base  (r/50603-r-2026-06-18, commit 12d1dd2b): dev flavor (`org.wikipedia.dev`), opens
               More -> Settings -> Donation reminders, toggles reminders on, opens the V2
               read-frequency dropdown and verifies presets [5, 10, 15, 25, 50] with 20 absent.
  --role final (r/50605-r-2026-06-29, commit 2fa2f953): dev flavor (`org.wikipedia.dev`), opens
               More -> Settings -> Donation reminders, toggles reminders on, and verifies V3
               inline FlowRow presets [5, 10, 20] and amount presets [$1, $3, $5].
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
        "androidRef": "r/50603-r-2026-06-18",
        "androidCommit": "12d1dd2bffea3db7ead5a69b2025bcbf287fe64d",
        "productProfile": "task04_final",
    },
    "final": {
        "androidRef": "r/50605-r-2026-06-29",
        "androidCommit": "2fa2f953c76e7f4be0e9133f8e05a21d083cb7f0",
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
        "taskId": "06_donation_reminder_v3",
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

    remote_xml = f"/data/local/tmp/ltb-wiki06-{os.getpid()}.xml"
    remote_png = f"/sdcard/ltb-wiki06-{os.getpid()}.png"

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
                "Continue without logging in", "Maybe later", "Dismiss",
                "Done", "Accept",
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
        get_started = [
            n for n in tree.iter("node")
            if (n.get("text") or "").strip() == "Get started" and n.get("bounds")
        ]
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

    def patch_int_pref(key: str, val: int) -> None:
        raw = soft("shell", "run-as", package, "cat", f"shared_prefs/{package}_preferences.xml")
        if "<map" not in raw:
            raw = "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>\n<map>\n</map>\n"
        tag = f'<int name="{key}" value="{val}" />'
        if f'<int name="{key}"' in raw:
            patched = re.sub(rf'<int name="{re.escape(key)}"[^/]*/>', tag, raw, count=1)
        else:
            patched = raw.replace("</map>", f"    {tag}\n</map>")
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

            # Force DonationReminderAbTest group = GROUP_2 (1) so Donation reminders appears in Settings.
            command("shell", "am", "force-stop", package)
            patch_int_pref("ab_test_donationReminder", 1)
            report["abTestPatched"] = {"ab_test_donationReminder": 1}
            command("shell", "am", "start", "-W", "-n", f"{package}/org.wikipedia.main.MainActivity")
            time.sleep(2.0)
            tree = wait_more_ready(timeout=60)

            more_nodes = matches(tree, f"{package}:id/nav_tab_more") or [
                n for n in tree.iter("node") if (n.get("text") or "").strip() == "More"
            ]
            assert more_nodes, "More tab missing"
            tap_node(more_nodes[0], "tap-more")
            time.sleep(1.0)

            settings_tree = dump(None)
            settings_nodes = [n for n in settings_tree.iter("node") if (n.get("text") or "").strip() == "Settings"]
            assert settings_nodes, "Settings button missing in More drawer"
            tap_node(settings_nodes[0], "open-settings")
            time.sleep(1.5)

            don_node = None
            for idx in range(10):
                t = dump(None)
                hits = [n for n in t.iter("node") if (n.get("text") or "").strip() == "Donation reminders"]
                if hits:
                    don_node = hits[0]
                    break
                command("shell", "input", "swipe", "540", "1700", "540", "700", "400")
                report["steps"].append({"name": f"scroll-settings-{idx}", "realUi": True})
                time.sleep(0.5)
            assert don_node is not None, "Donation reminders setting item missing after A/B group patch"
            tap_node(don_node, "open-donation-reminders")
            time.sleep(2.0)

            # Wait for DonationReminderScreen (either loading finishes or error/switch appears)
            deadline = time.monotonic() + 30
            screen_tree = None
            while time.monotonic() < deadline:
                t = dump(None)
                texts_now = [n.get("text") or "" for n in t.iter("node") if n.get("text")]
                if any("Whenever I read" in tx or "When I read" in tx or "Donation reminders" in tx or "Retry" in tx for tx in texts_now):
                    screen_tree = t
                    if any("Whenever I read" in tx or "When I read" in tx or "Retry" in tx or any(n.get("class") == "android.widget.Switch" or n.get("checkable") == "true" for n in t.iter("node")) for tx in texts_now):
                        break
                time.sleep(0.8)
            assert screen_tree is not None, "DonationReminderScreen did not render"

            # Enable Donation reminders switch if frequency options aren't shown yet
            for _ in range(3):
                t = dump(None)
                texts_now = [n.get("text") or "" for n in t.iter("node") if n.get("text")]
                if any("Whenever I read" in tx or "When I read" in tx for tx in texts_now):
                    screen_tree = t
                    break
                switches = [n for n in t.iter("node") if n.get("checkable") == "true" and n.get("checked") != "true"]
                if switches:
                    tap_node(switches[0], "enable-donation-reminder-switch")
                    time.sleep(1.0)
                else:
                    time.sleep(1.0)
            screen_tree = dump("screen-after-enable")
            texts_screen = [n.get("text") or "" for n in screen_tree.iter("node") if n.get("text")]
            assert any("Whenever I read" in tx or "When I read" in tx for tx in texts_screen), f"Expected frequency label on DonationReminderScreen, got: {texts_screen[:25]}"

            if args.role == "base":
                # Open the V2 frequency dropdown (defaults to '15 articles' on r/50603)
                freq_nodes = [
                    n for n in screen_tree.iter("node")
                    if re.fullmatch(r"(5|10|15|25|50)(\s+articles?)?", (n.get("text") or "").strip())
                ]
                assert freq_nodes, f"V2 frequency dropdown button not found: {texts_screen[:25]}"
                tap_node(freq_nodes[0], "open-v2-frequency-dropdown")
                time.sleep(1.0)
                dd_tree = dump("base-v2-frequency-dropdown")
                capture("base-v2-frequency-dropdown")
                dd_texts = [n.get("text").strip() for n in dd_tree.iter("node") if (n.get("text") or "").strip()]
                has_v2 = all(any(re.match(rf"^{v}(\s|$)", tx) for tx in dd_texts) for v in ("5", "10", "15", "25", "50"))
                no_v3_20 = not any(re.match(r"^20(\s|$)", tx) for tx in dd_texts)
                report["checks"] = {
                    "donationRemindersSettingsVisible": True,
                    "v2DropdownOpened": True,
                    "v2FrequencyPresetsPresent": has_v2,
                    "v3Frequency20Absent": no_v3_20,
                    "observedTexts": dd_texts[:30],
                }
                report["passed"] = has_v2 and no_v3_20
                assert report["passed"], report["checks"]
            else:
                capture("final-v3-inline-presets")
                (out / "final-v3-inline-presets.xml").write_text(ET.tostring(screen_tree, encoding="unicode"), encoding="utf8")
                inline_texts = [n.get("text").strip() for n in screen_tree.iter("node") if (n.get("text") or "").strip()]
                has_v3_freq = all(v in inline_texts for v in ("5", "10", "20"))
                no_v2_freq = not any(v in inline_texts for v in ("15", "25", "50"))
                has_v3_amounts = sum(1 for tx in inline_texts if re.search(r"(^|[^\d])(1|3|5)(\.00)?$", tx)) >= 3
                freq20 = [n for n in screen_tree.iter("node") if (n.get("text") or "").strip() == "20"]
                if freq20:
                    tap_node(freq20[0], "tap-v3-freq-20")
                after_tree = dump("final-v3-after-select")
                capture("final-v3-after-select")
                report["checks"] = {
                    "donationRemindersSettingsVisible": True,
                    "v3FrequencyPresetsPresent": has_v3_freq,
                    "v2OnlyFrequenciesAbsent": no_v2_freq,
                    "v3AmountPresetsPresent": has_v3_amounts,
                    "v3Freq20Tapped": bool(freq20),
                    "observedTexts": inline_texts[:35],
                }
                report["passed"] = has_v3_freq and no_v2_freq and has_v3_amounts
                assert report["passed"], report["checks"]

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
