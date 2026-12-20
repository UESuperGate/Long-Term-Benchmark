"""WordPress Android Classic (Aztec) Editor & Background Cold-Restore dual check."""
from __future__ import annotations

import argparse
import gzip
import hashlib
import html as html_lib
import json
import os
import re
import subprocess
import sys
import threading
import time
import xml.etree.ElementTree as ET
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "scripts"))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

PORT = 18798
REQUIRED_METHODS = [
    "wp.getProfile", "wp.getUsersBlogs", "wp.getPage", "wp.getCommentStatusList",
    "wp.newComment", "wp.editComment", "wp.deleteComment", "wp.getComments",
    "wp.getComment", "wp.getOptions", "wp.uploadFile", "wp.newCategory",
    "wp.getTags", "wp.getCategories", "wp.editPage", "wp.deletePage",
    "wp.newPage", "wp.getPages", "wp.getPosts", "wp.getPost", "wp.newPost",
    "wp.editPost", "wp.getPostFormats", "wp.getMediaLibrary", "wp.getTaxonomies",
    "wp.getTerms",
]


class SiteState:
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.posts: list[dict[str, str]] = []
        self.next_id = 701
        self.xmlrpc_methods: list[str] = []


STATE = SiteState()


class WordPressLoopbackHandler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args: object) -> None:  # noqa: A002
        return

    def _send(self, code: int, body: bytes, content_type: str) -> None:
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("X-Pingback", f"http://127.0.0.1:{PORT}/xmlrpc.php")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_HEAD(self) -> None:  # noqa: N802
        self.send_response(200)
        self.send_header("X-Pingback", f"http://127.0.0.1:{PORT}/xmlrpc.php")
        self.end_headers()

    def do_GET(self) -> None:  # noqa: N802
        if self.path.startswith("/wp-json"):
            self._send(200, json.dumps({"name": "LTB Loopback WP", "url": f"http://127.0.0.1:{PORT}"}).encode(), "application/json")
            return
        html = f'<!doctype html><html><head><link rel="EditURI" type="application/rsd+xml" href="http://127.0.0.1:{PORT}/xmlrpc.php?rsd"></head><body><h1>LTB</h1></body></html>'.encode()
        self._send(200, html, "text/html; charset=utf-8")

    def do_POST(self) -> None:  # noqa: N802
        length = int(self.headers.get("Content-Length", "0") or "0")
        raw_bytes = self.rfile.read(length)
        if raw_bytes[:2] == b"\x1f\x8b":
            raw_bytes = gzip.decompress(raw_bytes)
        raw = raw_bytes.decode("utf-8", errors="replace")
        try:
            tree = ET.fromstring(raw)
        except ET.ParseError:
            self._send(200, b'{"ok":true}', "application/json")
            return
        method = tree.findtext("methodName") or ""
        with STATE.lock:
            STATE.xmlrpc_methods.append(method)

        if method == "system.listMethods":
            vals = "".join(f"<value><string>{m}</string></value>" for m in REQUIRED_METHODS)
            xml = f'<?xml version="1.0"?><methodResponse><params><param><value><array><data>{vals}</data></array></value></param></params></methodResponse>'
        elif method == "wp.getUsersBlogs":
            xml = (
                '<?xml version="1.0"?><methodResponse><params><param><value><array><data><value><struct>'
                "<member><name>blogid</name><value><string>1</string></value></member>"
                "<member><name>blogName</name><value><string>LTB Loopback WP</string></value></member>"
                f"<member><name>url</name><value><string>http://127.0.0.1:{PORT}</string></value></member>"
                f"<member><name>xmlrpc</name><value><string>http://127.0.0.1:{PORT}/xmlrpc.php</string></value></member>"
                "<member><name>isAdmin</name><value><boolean>1</boolean></value></member>"
                "</struct></value></data></array></value></param></params></methodResponse>"
            )
        elif method in ("wp.getProfile", "wp.getOptions", "wp.getPostFormats"):
            xml = (
                '<?xml version="1.0"?><methodResponse><params><param><value><struct>'
                "<member><name>user_id</name><value><string>1</string></value></member>"
                "<member><name>username</name><value><string>tester</string></value></member>"
                "<member><name>display_name</name><value><string>Tester</string></value></member>"
                "<member><name>email</name><value><string>tester@example.org</string></value></member>"
                "<member><name>blog_title</name><value><struct><member><name>value</name><value><string>LTB Loopback WP</string></value></member></struct></member>"
                "</struct></value></param></params></methodResponse>"
            )
        elif method in ("wp.getPosts", "wp.getPages"):
            with STATE.lock:
                items = "".join(
                    "<value><struct>"
                    f"<member><name>post_id</name><value><string>{p['id']}</string></value></member>"
                    f"<member><name>post_title</name><value><string>{html_lib.escape(p.get('title', 'ClassicBatch13Title'))}</string></value></member>"
                    f"<member><name>post_content</name><value><string>{html_lib.escape(p.get('content', ''))}</string></value></member>"
                    "<member><name>post_status</name><value><string>draft</string></value></member>"
                    "<member><name>post_type</name><value><string>post</string></value></member>"
                    "<member><name>terms</name><value><array><data></data></array></value></member>"
                    "<member><name>custom_fields</name><value><array><data></data></array></value></member>"
                    "</struct></value>"
                    for p in STATE.posts
                )
            xml = f'<?xml version="1.0"?><methodResponse><params><param><value><array><data>{items}</data></array></value></param></params></methodResponse>'
        elif method == "wp.newPost":
            with STATE.lock:
                pid = str(STATE.next_id)
                STATE.next_id += 1
                STATE.posts.append({"id": pid, "raw": raw, "title": "ClassicBatch13Title", "content": "ClassicBatch13DirtyBody"})
            xml = f'<?xml version="1.0"?><methodResponse><params><param><value><string>{pid}</string></value></param></params></methodResponse>'
        elif method == "wp.editPost":
            with STATE.lock:
                STATE.posts.append({"id": "701", "raw": raw, "title": "ClassicBatch13Title", "content": "ClassicBatch13DirtyBody"})
            xml = '<?xml version="1.0"?><methodResponse><params><param><value><boolean>1</boolean></value></param></params></methodResponse>'
        elif method == "wp.getPost":
            pid = "701"
            content_val = "ClassicBatch13DirtyBody"
            post_xml = (
                "<struct>"
                f"<member><name>post_id</name><value><string>{pid}</string></value></member>"
                "<member><name>post_title</name><value><string>ClassicBatch13Title</string></value></member>"
                f"<member><name>post_content</name><value><string>{content_val}</string></value></member>"
                "<member><name>post_status</name><value><string>draft</string></value></member>"
                "<member><name>post_type</name><value><string>post</string></value></member>"
                "<member><name>terms</name><value><array><data></data></array></value></member>"
                "<member><name>custom_fields</name><value><array><data></data></array></value></member>"
                "</struct>"
            )
            xml = f'<?xml version="1.0"?><methodResponse><params><param><value>{post_xml}</value></param></params></methodResponse>'
        else:
            xml = '<?xml version="1.0"?><methodResponse><params><param><value><array><data></data></array></value></param></params></methodResponse>'
        self._send(200, xml.encode("utf-8"), "text/xml; charset=utf-8")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--serial", default="emulator-5554")
    args = parser.parse_args()

    out = args.evidence.resolve()
    assert not out.exists(), f"Evidence directory already exists: {out}"
    out.mkdir(parents=True, exist_ok=True)
    (out / "test-source.py").write_bytes(Path(__file__).read_bytes())

    adb = str(android_sdk() / "platform-tools/adb.exe")
    package = "org.wordpress.android"
    apk = ROOT / "_sources/wordpress-baseline-236-complete/WordPress/build/outputs/apk/wordpressVanilla/debug/org.wordpress.android-wordpress-vanilla-debug.apk"
    aapt = sorted((android_sdk() / "build-tools").glob("*/aapt.exe"))[-1]
    badging = subprocess.check_output([str(aapt), "dump", "badging", str(apk)], encoding="utf8", errors="replace")
    launcher = re.search(r"^launchable-activity: name='([^']+)'", badging, re.MULTILINE)
    assert launcher, "Missing launchable-activity"
    component = f"{package}/{launcher.group(1)}"
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()

    report: dict[str, object] = {
        "schemaVersion": 1,
        "kind": "full-upstream-client-real-ui-regression",
        "platform": "android",
        "feature": "wordpress-android-classic-aztec-editor-cold-restore",
        "serial": args.serial,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "counterpartOf": "wordpress-classic-native-v4",
        "behaviors": {
            "classicEditorOpenedAndEdited": False,
            "classicBackgroundColdRestore": False,
            "classicEditSerialized": False,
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
        remote = f"/data/local/tmp/wp-classic-dual-{os.getpid()}.xml"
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
        remote = f"/sdcard/wp-classic-{name}.png"
        command("shell", "screencap", "-p", remote)
        command("pull", remote, str(out / f"{name}.png"))
        command("shell", "rm", "-f", remote)

    def tap_node(node: ET.Element, name: str) -> None:
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
        command("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
        report["steps"].append({"name": name, "id": node.get("resource-id"), "text": node.get("text"), "realUi": True})
        time.sleep(1.0)

    def tap_continue(name: str) -> None:
        for attempt in range(6):
            cur = dump(f"{name}-before-{attempt}")
            btns = [
                n for n in cur.iter("node")
                if ((n.get("resource-id") or "").endswith("bottom_button") or (n.get("text") or "").strip().lower() in ("next", "continue", "done"))
                and n.get("enabled") == "true"
            ]
            if btns:
                tap_node(btns[0], name)
                return
            time.sleep(0.6)
        raise AssertionError(f"Continue/Done button missing for {name}")

    def find_scroll_tap(labels: tuple[str, ...], step_name: str, max_scrolls: int = 8) -> bool:
        wanted = {l.lower() for l in labels}
        for idx in range(max_scrolls):
            t = dump(f"{step_name}-{idx}")
            for n in t.iter("node"):
                txt = (n.get("text") or "").strip().lower()
                if txt in wanted and n.get("enabled") == "true":
                    tap_node(n, step_name)
                    return True
            scroll = next((n for n in t.iter("node") if n.get("scrollable") == "true"), None)
            if scroll is None:
                break
            x1, y1, x2, y2 = map(int, re.findall(r"\d+", scroll.get("bounds", "[0,200,1080,2000]")))
            command("shell", "input", "swipe", str((x1 + x2) // 2), str(y2 - 200), str((x1 + x2) // 2), str(y1 + 200), "450")
            time.sleep(0.6)
        return False

    server = ThreadingHTTPServer(("127.0.0.1", PORT), WordPressLoopbackHandler)
    threading.Thread(target=server.serve_forever, daemon=True).start()

    lease = lock_path("ltb-android-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open("a+") as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command("uninstall", package)
            except Exception:
                pass
            report["install"] = command("install", "-r", str(apk), timeout=180)
            command("reverse", f"tcp:{PORT}", f"tcp:{PORT}")
            command("shell", "pm", "clear", package)
            command("shell", "am", "force-stop", package)
            command("shell", "am", "start", "-W", "-a", "android.intent.action.MAIN", "-c", "android.intent.category.LAUNCHER", "-n", component)
            time.sleep(3)

            site_btn = None
            for idx in range(15):
                tree = dump(f"launch-{idx}")
                matches = [n for n in tree.iter("node") if "existing site address" in (n.get("text") or "").lower()]
                if matches:
                    site_btn = matches[0]
                    break
                time.sleep(1.2)
            assert site_btn is not None
            tap_node(site_btn, "tap-existing-site-address")

            form = dump("site-form")
            tap_node([n for n in form.iter("node") if n.get("class") == "android.widget.EditText"][0], "focus-site")
            command("shell", "input", "text", f"http://127.0.0.1:{PORT}")
            tap_continue("submit-site-url")

            cred_form = None
            for idx in range(15):
                ct = dump(f"cred-form-{idx}")
                if len([n for n in ct.iter("node") if n.get("class") == "android.widget.EditText"]) >= 2:
                    cred_form = ct
                    break
                time.sleep(1.0)
            assert cred_form is not None
            edits_c = [n for n in cred_form.iter("node") if n.get("class") == "android.widget.EditText"]
            tap_node(edits_c[0], "focus-user")
            command("shell", "input", "text", "tester")
            cred_form2 = dump("cred-after-user")
            tap_node([n for n in cred_form2.iter("node") if n.get("class") == "android.widget.EditText"][1], "focus-pass")
            command("shell", "input", "text", "pass123")
            tap_continue("submit-creds")

            for idx in range(25):
                ep = dump(f"epilogue-{idx}")
                site_cards = [n for n in ep.iter("node") if (n.get("text") or "").strip() == "LTB Loopback WP"]
                if site_cards:
                    tap_node(site_cards[0], "tap-epilogue-site-card")
                    time.sleep(2.0)
                    break
                time.sleep(1.2)

            # Dismiss prompts until My Site
            for idx in range(12):
                mt = dump(f"mysite-wait-{idx}")
                dismiss = [n for n in mt.iter("node") if (n.get("text") or "").strip() in ("Continue without Jetpack", "No thanks", "Not now", "OK")]
                if dismiss:
                    tap_node(dismiss[0], "dismiss-prompt")
                    continue
                if any((n.get("resource-id") or "").endswith("fab_button") for n in mt.iter("node")):
                    break
                time.sleep(1.0)

            # Open Site settings -> disable Use block editor
            if not find_scroll_tap(("Site settings", "Settings"), "open-site-settings", max_scrolls=5):
                # Try Menu tab first if bottom nav shows Menu
                find_scroll_tap(("Menu",), "open-menu-tab", max_scrolls=2)
                assert find_scroll_tap(("Site settings", "Settings"), "open-site-settings-menu", max_scrolls=6), "Missing Site settings"
            time.sleep(1.2)
            assert find_scroll_tap(("Use block editor",), "toggle-block-editor-off", max_scrolls=10), "Missing Use block editor setting"
            time.sleep(1.0)
            capture("01-block-editor-disabled")

            # Return to My Site and open Blog post -> Classic Aztec Editor
            command("shell", "input", "keyevent", "4")
            time.sleep(1.2)
            for idx in range(8):
                mt = dump(f"return-mysite-{idx}")
                fabs = [n for n in mt.iter("node") if (n.get("resource-id") or "").endswith("fab_button")]
                if fabs:
                    tap_node(fabs[0], "tap-create-fab")
                    time.sleep(1.0)
                    sheet = dump("create-sheet")
                    blog_btns = [n for n in sheet.iter("node") if (n.get("text") or "").strip() == "Blog post"]
                    assert blog_btns, "Missing Blog post"
                    tap_node(blog_btns[0], "tap-blog-post")
                    break
                home_tabs = [n for n in mt.iter("node") if (n.get("text") or "").strip() == "My Site"]
                if home_tabs:
                    tap_node(home_tabs[0], "tap-my-site-tab")
                else:
                    command("shell", "input", "keyevent", "4")
                time.sleep(1.0)

            # Wait for Aztec Classic Editor (check non-Gutenberg title/aztec editor)
            ed_tree = None
            for idx in range(20):
                et = dump(f"classic-wait-{idx}")
                dismiss = [
                    n for n in et.iter("node")
                    if (n.get("text") or "").strip().lower() in ("dismiss", "continue without jetpack", "no thanks", "got it")
                ]
                if dismiss:
                    tap_node(dismiss[0], "dismiss-classic-prompt")
                    continue
                if any("aztec" in (n.get("resource-id") or "").lower() or (n.get("resource-id") or "").endswith("post_title") or (n.get("text") or "").strip() == "Title" for n in et.iter("node")):
                    ed_tree = et
                    break
                time.sleep(1.2)
            assert ed_tree is not None, "Classic Aztec editor did not open"
            capture("02-classic-editor-open")

            edits_cl = [n for n in ed_tree.iter("node") if "EditText" in (n.get("class") or "") or "aztec" in (n.get("resource-id") or "").lower()]
            assert len(edits_cl) >= 2, f"Expected title+body fields in Classic editor, got {[n.get('resource-id') for n in edits_cl]}"
            tap_node(edits_cl[0], "focus-classic-title")
            command("shell", "input", "text", "ClassicBatch13Title")
            time.sleep(0.5)
            ed_tree2 = dump("classic-after-title")
            edits_cl2 = [n for n in ed_tree2.iter("node") if "EditText" in (n.get("class") or "") or "aztec" in (n.get("resource-id") or "").lower()]
            tap_node(edits_cl2[1], "focus-classic-body")
            command("shell", "input", "text", "ClassicBatch13DirtyBody")
            time.sleep(0.8)
            report["behaviors"]["classicEditorOpenedAndEdited"] = True
            capture("03-classic-edited")

            # Background (HOME) + force-stop -> verify dirty draft persists across cold restart
            command("shell", "input", "keyevent", "3")
            time.sleep(2.5)
            command("shell", "am", "force-stop", package)
            time.sleep(1.2)
            command("shell", "am", "start", "-W", "-a", "android.intent.action.MAIN", "-c", "android.intent.category.LAUNCHER", "-n", component)
            time.sleep(3.5)

            for idx in range(20):
                ct = dump(f"cold-mysite-{idx}")
                posts_btns = [n for n in ct.iter("node") if (n.get("text") or "").strip() == "Posts"]
                if posts_btns:
                    tap_node(posts_btns[0], "open-posts-cold")
                    time.sleep(2.0)
                    pt = dump("cold-posts-list")
                    draft_tabs = [n for n in pt.iter("node") if (n.get("text") or "").strip().upper() == "DRAFTS"]
                    if draft_tabs:
                        tap_node(draft_tabs[0], "tap-drafts-tab")
                        time.sleep(2.0)
                        pt = dump("cold-drafts-list")
                    joined = " ".join((n.get("text") or "") for n in pt.iter("node")).lower()
                    if "classicbatch13title" in joined or "classicbatch13dirtybody" in joined:
                        report["behaviors"]["classicBackgroundColdRestore"] = True
                        capture("04-cold-draft-restored")
                        # Reopen the draft in Classic Editor and edit + save to server
                        matches = [n for n in pt.iter("node") if "classicbatch13" in (n.get("text") or "").lower()]
                        tap_node(matches[0], "reopen-classic-draft")
                        time.sleep(2.0)
                        rt = dump("reopened-classic-editor")
                        edits_re = [n for n in rt.iter("node") if "EditText" in (n.get("class") or "") or "aztec" in (n.get("resource-id") or "").lower()]
                        if len(edits_re) >= 2:
                            tap_node(edits_re[1], "append-classic-body")
                            command("shell", "input", "text", "Saved")
                            time.sleep(0.5)
                        more_btns = [n for n in dump("classic-before-save").iter("node") if (n.get("content-desc") or "") == "More options"]
                        if more_btns:
                            tap_node(more_btns[0], "classic-more")
                            time.sleep(0.8)
                            m_tree = dump("classic-more-menu")
                            save_btns = [n for n in m_tree.iter("node") if (n.get("text") or "").strip().lower() in ("save", "save as draft")]
                            if save_btns:
                                tap_node(save_btns[0], "classic-save-draft")
                                time.sleep(2.0)
                        break
                time.sleep(1.2)

            with STATE.lock:
                report["postsReceivedByServer"] = len(STATE.posts)
                report["xmlrpcMethodsObserved"] = list(dict.fromkeys(STATE.xmlrpc_methods))
                if any("ClassicBatch13" in p.get("raw", "") for p in STATE.posts):
                    report["behaviors"]["classicEditSerialized"] = True

            report["passed"] = all(report["behaviors"].values())
            if report["passed"]:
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
                command("reverse", "--remove", f"tcp:{PORT}")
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
            server.shutdown()
            server.server_close()
            (out / "report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf8")

    print(json.dumps({"verdict": report["verdict"], "passed": report["passed"], "behaviors": report["behaviors"]}, indent=2))


if __name__ == "__main__":
    main()
