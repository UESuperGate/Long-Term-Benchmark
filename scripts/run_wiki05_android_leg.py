"""Real-emulator 4-way Android leg runner for wikipedia-android / 05_evergreen_account.

Runs either:
  --role base  (r/50603-r-2026-08-25, commit 12d1dd2b): verifies CreateAccountEncourageActivity
               and encouragement screen do not exist when createAccountEncourageImpressions == -1.
  --role final (beta/50604-beta-2026-09-02, commit 669a5405): patches
               createAccountEncourageImpressions = -1, relaunches MainActivity, verifies
               "Wikipedia is better with an account" + "Create account" + "Maybe later",
               and dismisses back to main navigation.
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
        "androidRef": "r/50603-r-2026-08-25",
        "androidCommit": "12d1dd2bffea3db7ead5a69b2025bcbf287fe64d",
        "productProfile": "task04_final",
    },
    "final": {
        "androidRef": "beta/50604-beta-2026-09-02",
        "androidCommit": "669a5405fc78ef888203c974c1d67b6259f0eff2",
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
        "taskId": "05_evergreen_account",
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

    remote_xml = f"/data/local/tmp/ltb-wiki05-{os.getpid()}.xml"
    remote_png = f"/sdcard/ltb-wiki05-{os.getpid()}.png"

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

    def patch_prefs(ints: dict[str, int], bools: dict[str, bool]) -> None:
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
                {"createAccountEncourageImpressions": -1},
                {
                    "initialOnboardingEnabled": False,
                    "exploreFeedUpdatePromptShown": True,
                    "yearInReviewVisited": True,
                },
            )
            report["prefsPatched"] = {
                "createAccountEncourageImpressions": -1,
                "initialOnboardingEnabled": False,
                "exploreFeedUpdatePromptShown": True,
                "yearInReviewVisited": True,
            }
            command("shell", "am", "start", "-W", "-n", f"{package}/org.wikipedia.main.MainActivity")
            time.sleep(2.5)

            pm_dump = soft("shell", "pm", "dump", package)
            if args.role == "base":
                home_tree = wait_more_ready(timeout=60)
                (out / "base-home-no-evergreen.xml").write_text(ET.tostring(home_tree, encoding="unicode"), encoding="utf8")
                capture("base-home-no-evergreen")
                texts = [n.get("text") or "" for n in home_tree.iter("node") if n.get("text")]
                no_activity = "CreateAccountEncourageActivity" not in pm_dump
                no_title = not any("Wikipedia is better with an account" in tx for tx in texts)
                report["checks"] = {
                    "navigationReachable": True,
                    "createAccountEncourageActivityAbsent": no_activity,
                    "encouragementScreenAbsent": no_title,
                }
                report["passed"] = no_activity and no_title
                assert report["passed"], report["checks"]
            else:
                has_activity = "CreateAccountEncourageActivity" in pm_dump
                deadline = time.monotonic() + 35
                enc_tree = None
                while time.monotonic() < deadline:
                    t = dump(None)
                    texts_now = [n.get("text") or "" for n in t.iter("node") if n.get("text")]
                    if any("Wikipedia is better with an account" in tx for tx in texts_now):
                        enc_tree = t
                        break
                    # Dismiss any non-evergreen overlay (e.g. YiR) without tapping Maybe later on evergreen!
                    for label in ("Close", "Navigate up"):
                        c = [n for n in t.iter("node") if (n.get("content-desc") or "") == label and n.get("bounds")]
                        if c:
                            tap_node(c[0], "dismiss-overlay")
                            break
                    else:
                        cw = [n for n in t.iter("node") if (n.get("text") or "").strip() == "Continue without logging in" and n.get("bounds")]
                        if cw:
                            tap_node(cw[0], "dismiss-yir-login")
                    time.sleep(0.8)
                assert enc_tree is not None, "CreateAccountEncourageActivity did not appear on beta/50604"
                (out / "final-evergreen-encouragement.xml").write_text(ET.tostring(enc_tree, encoding="unicode"), encoding="utf8")
                capture("final-evergreen-encouragement")
                texts = [n.get("text").strip() for n in enc_tree.iter("node") if (n.get("text") or "").strip()]
                has_title = any("Wikipedia is better with an account" in tx for tx in texts)
                create_btn = [n for n in enc_tree.iter("node") if tx_match(n, "Create account")]
                maybe_btn = [n for n in enc_tree.iter("node") if tx_match(n, "Maybe later")]
                assert create_btn and maybe_btn, f"Missing expected CTA buttons: {texts[:25]}"
                tap_node(maybe_btn[0], "dismiss-maybe-later")
                after_tree = wait_more_ready(timeout=45)
                (out / "final-after-dismiss.xml").write_text(ET.tostring(after_tree, encoding="unicode"), encoding="utf8")
                capture("final-after-dismiss")
                report["checks"] = {
                    "createAccountEncourageActivityPresent": has_activity,
                    "encouragementScreenShown": has_title,
                    "createAccountCtaPresent": bool(create_btn),
                    "maybeLaterDismissedToNav": True,
                    "observedTexts": texts[:25],
                }
                report["passed"] = has_activity and has_title and bool(create_btn)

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


def tx_match(node: ET.Element, target: str) -> bool:
    return (node.get("text") or "").strip() == target and bool(node.get("bounds"))


if __name__ == "__main__":
    raise SystemExit(main())
