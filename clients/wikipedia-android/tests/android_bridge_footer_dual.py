"""Wikipedia Android P0 PCS footer dual verification (`bridge.footer.history-talk-actions`).

Installs upstream prodDebug APK, opens Earth, scrolls to PCS footer, verifies:
1. View edit history -> EditHistoryListActivity opens (`edit_history_recycler`)
2. View talk page -> TalkTopicsActivity opens
3. Read More (`pcs-footer-container-readmore-heading`) & View article in browser / license actions present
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
        "feature": "bridge-footer-history-talk-actions-dual",
        "serial": args.serial,
        "article": args.article,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "counterpartOf": "harmony-reader-footer-actions-v1",
        "steps": [],
        "behaviors": {
            "footerHistoryOpened": False,
            "footerTalkOpened": False,
            "footerActionsVisible": False,
        },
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
        remote = f"/data/local/tmp/wiki-footer-dual-{os.getpid()}.xml"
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
        remote = f"/sdcard/wiki-footer-{name}.png"
        command("shell", "screencap", "-p", remote)
        command("pull", remote, str(out / f"{name}.png"))
        command("shell", "rm", "-f", remote)

    def tap_node(node: ET.Element, name: str) -> None:
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
        assert x2 > x1 and y2 > y1, node.get("bounds")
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

    def open_article() -> None:
        entry = "https://en.wikipedia.org/wiki/" + quote(args.article.replace(" ", "_"), safe="")
        command("shell", "am", "start", "-W", "-a", "android.intent.action.VIEW", "-d", entry, "-p", package)
        time.sleep(3)
        for idx in range(10):
            tree = dump(f"open-article-{idx}")
            if any(n.get("resource-id") == f"{package}:id/page_contents" for n in tree.iter("node")):
                return
            if dismiss_overlays(tree):
                command("shell", "am", "start", "-W", "-a", "android.intent.action.VIEW", "-d", entry, "-p", package)
                time.sleep(2)
                continue
            time.sleep(1.5)
        raise AssertionError("Article reader did not become ready")

    def scroll_to_footer() -> ET.Element:
        tree = dump("reader-before-contents")
        toc_btns = [n for n in tree.iter("node") if n.get("resource-id") == f"{package}:id/page_contents"]
        assert toc_btns, "page_contents missing"
        tap_node(toc_btns[0], "open-contents")
        for attempt in range(12):
            toc_tree = dump(f"toc-{attempt}")
            about = [
                n for n in toc_tree.iter("node")
                if (n.get("text") or "").strip() == "About this article"
                and n.get("class") == "android.widget.TextView"
            ]
            if about:
                tap_node(about[-1], "tap-about-this-article")
                break
            scrolls = [n for n in toc_tree.iter("node") if n.get("scrollable") == "true"]
            if scrolls:
                x1, y1, x2, y2 = map(int, re.findall(r"\d+", scrolls[-1].get("bounds", "")))
                command("shell", "input", "swipe", str((x1 + x2) // 2), str(y2 - 120), str((x1 + x2) // 2), str(y1 + 120), "300")
            time.sleep(0.6)
        else:
            raise AssertionError("About this article not found in ToC")

        for attempt in range(14):
            ftree = dump(f"footer-scan-{attempt}")
            hist = [
                n for n in ftree.iter("node")
                if ((n.get("text") or "") + " " + (n.get("content-desc") or "")).strip().startswith("View edit history")
                and n.get("clickable") == "true"
            ]
            browser = [
                n for n in ftree.iter("node")
                if ((n.get("text") or "") + " " + (n.get("content-desc") or "")).strip() == "View article in browser"
            ]
            if hist and browser:
                return ftree
            webs = [n for n in ftree.iter("node") if n.get("class") == "android.webkit.WebView"]
            if webs:
                x1, y1, x2, y2 = map(int, re.findall(r"\d+", webs[-1].get("bounds", "")))
                command("shell", "input", "swipe", str((x1 + x2) // 2), str(min(y2 - 150, 1750)), str((x1 + x2) // 2), str(max(y1 + 160, 450)), "450")
            else:
                command("shell", "input", "swipe", "540", "1700", "540", "500", "450")
            time.sleep(0.9)
        raise AssertionError("PCS footer items not visible after scrolling")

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

            open_article()
            ftree = scroll_to_footer()
            capture("footer-visible")

            # Verify Read More & View in browser actions present
            has_readmore = any(
                (n.get("resource-id") or "") == "pcs-footer-container-readmore-heading"
                or (n.get("text") or "").strip().upper() == "READ MORE"
                for n in ftree.iter("node")
            )
            has_browser = any(
                ((n.get("text") or "") + " " + (n.get("content-desc") or "")).strip() == "View article in browser"
                for n in ftree.iter("node")
            )
            assert has_readmore and has_browser, (has_readmore, has_browser)
            report["behaviors"]["footerActionsVisible"] = True

            # 1. Open Edit History from footer
            hist_nodes = [
                n for n in ftree.iter("node")
                if ((n.get("text") or "") + " " + (n.get("content-desc") or "")).strip().startswith("View edit history")
                and n.get("clickable") == "true"
            ]
            assert hist_nodes, "View edit history clickable node missing"
            tap_node(hist_nodes[0], "tap-footer-history")
            for idx in range(25):
                htree = dump(f"history-open-{idx}")
                if any(n.get("resource-id") == f"{package}:id/edit_history_recycler" for n in htree.iter("node")):
                    report["behaviors"]["footerHistoryOpened"] = True
                    capture("footer-history")
                    break
                time.sleep(1.0)
            assert report["behaviors"]["footerHistoryOpened"], "edit_history_recycler did not open"

            # Return to article footer
            command("shell", "input", "keyevent", "4")
            time.sleep(1.5)
            ftree2 = dump("footer-after-history-back")
            talk_nodes = [
                n for n in ftree2.iter("node")
                if ((n.get("text") or "") + " " + (n.get("content-desc") or "")).strip().startswith("View talk page")
                and n.get("clickable") == "true"
            ]
            if not talk_nodes:
                ftree2 = scroll_to_footer()
                talk_nodes = [
                    n for n in ftree2.iter("node")
                    if ((n.get("text") or "") + " " + (n.get("content-desc") or "")).strip().startswith("View talk page")
                    and n.get("clickable") == "true"
                ]
            assert talk_nodes, "View talk page clickable node missing"
            tap_node(talk_nodes[0], "tap-footer-talk")
            for idx in range(25):
                ttree = dump(f"talk-open-{idx}")
                texts = [(n.get("text") or "").strip() for n in ttree.iter("node") if (n.get("text") or "").strip()]
                rids = [n.get("resource-id") or "" for n in ttree.iter("node")]
                if any(r in rids for r in [f"{package}:id/talkRecyclerView", f"{package}:id/talkNewTopicButton"]) or any("Talk:" in t or "New topic" in t for t in texts):
                    report["behaviors"]["footerTalkOpened"] = True
                    capture("footer-talk")
                    break
                time.sleep(1.0)
            assert report["behaviors"]["footerTalkOpened"], "TalkTopicsActivity did not open from footer"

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
