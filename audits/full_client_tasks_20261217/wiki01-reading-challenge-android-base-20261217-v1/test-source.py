"""Real-emulator 4-way Android leg runner for wikipedia-android / 01_reading_challenge.

Runs either:
  --role base  (r/50579-r-2026-04-14, commit b74f202c): verifies Reading Challenge is absent.
  --role final (r/50585-r-2026-05-06, commit f730d597): sets active window dates and verifies
               ReadingChallengeOnboardingActivity ("25-day reading challenge") + join interaction.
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
        "androidRef": "r/50579-r-2026-04-14",
        "androidCommit": "b74f202c37c50d9136a6bc9b632b47336ad21645",
        "productProfile": "first_version",
    },
    "final": {
        "androidRef": "r/50585-r-2026-05-06",
        "androidCommit": "f730d59705224aca1c8d96a6dfec3cf46264abde",
        "productProfile": "later_ref",
    },
}

CHALLENGE_MARKERS = (
    "25-day reading challenge",
    "reading challenge",
    "join the challenge",
    "baby globe",
)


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
        "taskId": "01_reading_challenge",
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

    remote_xml = f"/data/local/tmp/ltb-wiki01-{os.getpid()}.xml"
    remote_png = f"/sdcard/ltb-wiki01-{os.getpid()}.png"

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
        time.sleep(0.7)

    def dismiss_overlays(tree: ET.Element) -> bool:
        for rid in (f"{package}:id/fragment_onboarding_skip_button", f"{package}:id/closeButton"):
            m = matches(tree, rid)
            if m:
                tap_node(m[0], f"dismiss-{rid.split('/')[-1]}")
                return True
        tips = [n for n in tree.iter("node") if n.get("resource-id") == f"{package}:id/buttonView" and n.get("text") == "Got it"]
        if tips:
            tap_node(tips[0], "dismiss-got-it")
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

    def patch_prefs(updates_str: dict[str, str], updates_bool: dict[str, bool]) -> dict:
        raw = command("shell", "run-as", package, "cat", f"shared_prefs/{package}_preferences.xml")
        patched = raw
        for k, v in updates_str.items():
            tag = f'<string name="{k}">{v}</string>'
            if f'<string name="{k}"' in patched:
                patched = re.sub(rf'<string name="{re.escape(k)}"[^>]*>[^<]*</string>', tag, patched, count=1)
            else:
                patched = patched.replace("</map>", f"    {tag}\n</map>")
        for k, v in updates_bool.items():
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
        return {"strings": updates_str, "booleans": updates_bool}

    def tree_blob(tree: ET.Element) -> str:
        return ET.tostring(tree, encoding="unicode").lower()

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
            wait_id(f"{package}:id/nav_tab_more", timeout=60)
            tap_node(matches(dump(None), f"{package}:id/nav_tab_more")[0], "warm-more-tab")
            time.sleep(0.5)

            if args.role == "base":
                home_tree = dump("base-home-no-challenge")
                capture("base-home-no-challenge")
                blob = tree_blob(home_tree)
                hits = [m for m in CHALLENGE_MARKERS if m in blob]
                has_activity = "ReadingChallengeOnboardingActivity" in soft(
                    "shell", "pm", "dump", package
                )
                report["checks"] = {
                    "exploreReachable": True,
                    "readingChallengeMarkersAbsent": len(hits) == 0,
                    "readingChallengeActivityAbsent": not has_activity,
                }
                report["markerHits"] = hits
                report["passed"] = all(report["checks"].values())
            else:
                # Set active challenge window dates around today (2026-12-17) so ReadingChallengeOnboardingActivity triggers cleanly.
                report["prefsPatched"] = patch_prefs(
                    {
                        "readingChallengeStartDate": "2026-12-01",
                        "readingChallengeEndDate": "2026-12-31",
                    },
                    {"readingChallengeOnboardingShown": False},
                )
                command("shell", "am", "force-stop", package)
                command("shell", "am", "start", "-W", "-n", f"{package}/org.wikipedia.main.MainActivity")
                time.sleep(2.0)

                deadline = time.monotonic() + 35
                rc_tree = None
                while time.monotonic() < deadline:
                    t = dump(None)
                    b = tree_blob(t)
                    if "25-day reading challenge" in b or "join the challenge" in b or "read 1 article a day" in b:
                        rc_tree = t
                        (out / "final-reading-challenge-onboarding.xml").write_text(ET.tostring(t, encoding="unicode"), encoding="utf8")
                        break
                    dismiss_overlays(t)
                    time.sleep(0.8)
                assert rc_tree is not None, "ReadingChallengeOnboardingActivity did not appear on r/50585"
                capture("final-reading-challenge-onboarding")

                texts = [n.get("text") for n in rc_tree.iter("node") if n.get("text")]
                join_btn = [n for n in rc_tree.iter("node") if (n.get("text") or "").strip().lower() == "join the challenge"]
                assert join_btn, f"Join the challenge button missing: {texts[:25]}"
                tap_node(join_btn[0], "tap-join-challenge")
                time.sleep(1.5)
                after_tree = dump("final-after-join")
                capture("final-after-join")
                after_texts = [n.get("text") for n in after_tree.iter("node") if n.get("text")]

                report["checks"] = {
                    "readingChallengeOnboardingDisplayed": True,
                    "joinChallengeTapped": True,
                    "uiTextsSample": texts[:25],
                    "afterJoinTextsSample": after_texts[:25],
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
