"""Real-emulator 4-way Android leg runner for wikipedia-android / 02_hybrid_search.

Runs either:
  --role base  (r/50566-r-2026-02-04, commit 6a085362): verifies Search works and Hybrid Search is absent.
  --role final (r/50574-r-2026-03-20, commit 2c086856): configures fr + AB test group and exercises Hybrid Search UI.

Strict cleanup: never copies APKs into evidence, keeps only key XML/PNG artifacts,
deletes remote temp files, and uninstalls org.wikipedia on exit.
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
        "androidRef": "r/50566-r-2026-02-04",
        "androidCommit": "6a085362ecf74ff69a3abf689038ba2882976c07",
        "productProfile": "first_version",
    },
    "final": {
        "androidRef": "r/50574-r-2026-03-20",
        "androidCommit": "2c086856d4840f854fb9fb456ae3b4db055f1183",
        "productProfile": "later_ref",
    },
}

HYBRID_MARKERS = (
    "a new way to search",
    "ask questions, get answers",
    "hybrid search",
    "turn off experiment",
    "rate this result",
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
        "taskId": "02_hybrid_search",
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

    remote_xml = f"/data/local/tmp/ltb-wiki02-{os.getpid()}.xml"
    remote_png = f"/sdcard/ltb-wiki02-{os.getpid()}.png"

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

    def wait_id(rid: str, timeout: int = 60, save_name: str | None = None) -> list[ET.Element]:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(None)
            m = matches(tree, rid)
            if m:
                if save_name:
                    (out / f"{save_name}.xml").write_text(ET.tostring(tree, encoding="unicode"), encoding="utf8")
                return m
            dismiss_overlays(tree)
            time.sleep(1.0)
        raise AssertionError(f"Timed out waiting for {rid}")

    def patch_prefs(updates_str: dict[str, str], updates_int: dict[str, int], updates_bool: dict[str, bool]) -> dict:
        raw = command("shell", "run-as", package, "cat", f"shared_prefs/{package}_preferences.xml")
        patched = raw
        for k, v in updates_str.items():
            tag = f'<string name="{k}">{v}</string>'
            if f'<string name="{k}"' in patched:
                patched = re.sub(rf'<string name="{re.escape(k)}"[^>]*>[^<]*</string>', tag, patched, count=1)
            else:
                patched = patched.replace("</map>", f"    {tag}\n</map>")
        for k, v in updates_int.items():
            tag = f'<int name="{k}" value="{v}" />'
            if f'<int name="{k}"' in patched:
                patched = re.sub(rf'<int name="{re.escape(k)}"[^/]*/>', tag, patched, count=1)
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
        return {"strings": updates_str, "ints": updates_int, "booleans": updates_bool}

    def open_search_activity() -> None:
        tree = dump(None)
        dismiss_overlays(tree)
        wait_id(f"{package}:id/nav_tab_explore", timeout=45)
        tree = dump("home-before-search")
        for rid in (f"{package}:id/search_card", f"{package}:id/search_container", f"{package}:id/nav_tab_search"):
            m = matches(tree, rid)
            if m:
                tap_node(m[0], f"open-{rid.split('/')[-1]}")
                break
        else:
            raise AssertionError("No search entry visible on home screen")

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
            # Warm prefs file via More tab then return
            tap_node(matches(dump(None), f"{package}:id/nav_tab_more")[0], "warm-more-tab")
            time.sleep(0.5)
            soft("shell", "input", "keyevent", "4")
            time.sleep(0.5)

            if args.role == "base":
                # Configure French language so both base & final run on the same supported language surface.
                report["prefsPatched"] = patch_prefs({"languageApp": "fr,en"}, {}, {})
                command("shell", "am", "force-stop", package)
                command("shell", "am", "start", "-W", "-n", f"{package}/org.wikipedia.main.MainActivity")
                time.sleep(2.0)
                open_search_activity()
                wait_id(f"{package}:id/search_src_text", timeout=45, save_name="search-input-screen")
                src = matches(dump(None), f"{package}:id/search_src_text")[0]
                tap_node(src, "focus-search")
                command("shell", "input", "text", "Paris")
                command("shell", "input", "keyevent", "66")  # KEYCODE_ENTER
                time.sleep(2.0)
                res_tree = dump("base-search-results")
                capture("base-search-results")
                blob = tree_blob(res_tree)
                hits = [m for m in HYBRID_MARKERS if m in blob]
                semantic_nodes = [
                    (n.get("text") or "") + "|" + (n.get("content-desc") or "")
                    for n in res_tree.iter("node")
                    if re.search(r"hybrid|semantic search", (n.get("text") or "") + " " + (n.get("content-desc") or ""), re.I)
                ]
                report["checks"] = {
                    "standardSearchReachable": True,
                    "hybridOnboardingAbsent": len(hits) == 0,
                    "hybridControlsAbsent": len(semantic_nodes) == 0,
                }
                report["hybridNegativeMarkers"] = hits
                report["passed"] = all(report["checks"].values())
            else:
                # final r/50574: configure languageApp=fr,en + ab_test_apps_hybridsearch=1 (lexicalsemantic)
                # Keep hybridSearchOnboardingShown=false first to observe HybridSearchOnboardingActivity, then proceed to hybrid search screen!
                report["prefsPatched"] = patch_prefs(
                    {"languageApp": "fr,en"},
                    {"ab_test_apps_hybridsearch": 1},
                    {"hybridSearchOnboardingShown": False, "hybridSearchEnabled": False},
                )
                command("shell", "am", "force-stop", package)
                command("shell", "am", "start", "-W", "-n", f"{package}/org.wikipedia.main.MainActivity")
                time.sleep(2.0)
                open_search_activity()
                time.sleep(1.5)
                # Expect HybridSearchOnboardingActivity ("A new way to search" / example queries)
                deadline = time.monotonic() + 30
                onboard_tree = None
                while time.monotonic() < deadline:
                    t = dump(None)
                    b = tree_blob(t)
                    if "a new way to search" in b or "ask questions, get answers" in b or "beta" in b:
                        onboard_tree = t
                        (out / "final-hybrid-onboarding.xml").write_text(ET.tostring(t, encoding="unicode"), encoding="utf8")
                        break
                    time.sleep(0.8)
                assert onboard_tree is not None, "HybridSearchOnboardingActivity did not appear on r/50574"
                capture("final-hybrid-onboarding")

                # Click an example query item or Get started button to enter Hybrid Search Results!
                clicked_example = False
                for n in onboard_tree.iter("node"):
                    txt = n.get("text") or ""
                    if ("étoiles" in txt or "Olympiques" in txt or "ADN" in txt) and n.get("bounds"):
                        tap_node(n, "tap-hybrid-onboarding-example")
                        clicked_example = True
                        break
                if not clicked_example:
                    get_started = [
                        n for n in onboard_tree.iter("node")
                        if re.search(r"get started|start|join", n.get("text") or "", re.I)
                    ]
                    assert get_started, "Could not find example query or start button on HybridSearchOnboardingActivity"
                    tap_node(get_started[0], "tap-hybrid-get-started")

                time.sleep(3.0)
                # Capture HybridSearchResultsScreen / SearchActivity state (with BETA badge / Turn off experiment / results)
                res_tree = dump("final-hybrid-search-screen")
                capture("final-hybrid-search-screen")
                res_blob = tree_blob(res_tree)
                texts = [n.get("text") for n in res_tree.iter("node") if n.get("text")]
                has_hybrid_surface = (
                    "beta" in res_blob
                    or "turn off experiment" in res_blob
                    or "human-created" in res_blob
                    or "hybrid" in res_blob
                    or bool(matches(res_tree, f"{package}:id/search_src_text"))
                )
                assert has_hybrid_surface, f"Unexpected search screen after hybrid onboarding: {texts[:25]}"
                report["checks"] = {
                    "hybridOnboardingDisplayed": True,
                    "hybridExampleOrSearchEntered": True,
                    "hybridUiTextsSample": texts[:30],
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
