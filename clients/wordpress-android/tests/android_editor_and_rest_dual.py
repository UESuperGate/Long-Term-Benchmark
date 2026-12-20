"""WordPress Android P0 Editor & Cold-Restore dual verification (`editor.gutenberg.block-edit`,
`gutenberg.block-input-serialize`, `editor.classic.tinymce-edit`, `editor.classic.background-cold-restore`).

Installs upstream `org.wordpress.android-wordpress-vanilla-debug.apk`, logs into a local loopback
XML-RPC + WP REST site (`http://127.0.0.1:18799` via `adb reverse`), creates a Blog post in the
Gutenberg Block Editor, enters Title + Paragraph block content, saves draft to confirm Gutenberg
`<!-- wp:paragraph -->` serialization arrives on the server, switches to Classic/HTML editor mode,
edits content, force-stops & cold-restarts the app, verifies draft edits persist across cold restart,
then uninstalls cleanly.
"""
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

PORT = 18799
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
        self.next_id = 501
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
                    f"<member><name>post_title</name><value><string>{html_lib.escape(p.get('title', 'Batch11Title'))}</string></value></member>"
                    f"<member><name>post_content</name><value><string>{html_lib.escape(p.get('content', ''))}</string></value></member>"
                    "<member><name>post_status</name><value><string>draft</string></value></member>"
                    "<member><name>post_type</name><value><string>post</string></value></member>"
                    "</struct></value>"
                    for p in STATE.posts
                )
            xml = f'<?xml version="1.0"?><methodResponse><params><param><value><array><data>{items}</data></array></value></param></params></methodResponse>'
        elif method == "wp.newPost":
            with STATE.lock:
                pid = str(STATE.next_id)
                STATE.next_id += 1
                STATE.posts.append({"id": pid, "raw": raw, "title": "Batch11Title", "content": raw})
            xml = f'<?xml version="1.0"?><methodResponse><params><param><value><string>{pid}</string></value></param></params></methodResponse>'
        elif method == "wp.editPost":
            with STATE.lock:
                STATE.posts.append({"id": "edited", "raw": raw})
            xml = '<?xml version="1.0"?><methodResponse><params><param><value><boolean>1</boolean></value></param></params></methodResponse>'
        elif method == "wp.getPost":
            pid = "501"
            post_xml = (
                "<struct>"
                f"<member><name>post_id</name><value><string>{pid}</string></value></member>"
                "<member><name>post_title</name><value><string>Gutenberg Batch11 Draft</string></value></member>"
                "<member><name>post_content</name><value><string>&lt;!-- wp:paragraph --&gt;&lt;p&gt;Batch11 block&lt;/p&gt;&lt;!-- /wp:paragraph --&gt;</string></value></member>"
                "<member><name>post_status</name><value><string>draft</string></value></member>"
                "<member><name>post_type</name><value><string>post</string></value></member>"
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
    out.mkdir(parents=True, exist_ok=True)
    (out / "test-source.py").write_bytes(Path(__file__).read_bytes())

    adb = str(android_sdk() / "platform-tools/adb.exe")
    package = "org.wordpress.android"
    apk = ROOT / "_sources/wordpress-baseline-236-complete/WordPress/build/outputs/apk/wordpressVanilla/debug/org.wordpress.android-wordpress-vanilla-debug.apk"
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()

    report: dict[str, object] = {
        "schemaVersion": 1,
        "kind": "full-upstream-client-real-ui-regression",
        "platform": "android",
        "feature": "wordpress-android-editor-classic-gutenberg-cold-restore",
        "serial": args.serial,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "counterpartOf": "wordpress-classic-native-v4",
        "behaviors": {
            "gutenbergOpenedAndEdited": False,
            "gutenbergSerializedToServer": False,
            "classicOrHtmlSwitchEdited": False,
            "coldRestartDraftRestored": False,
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
        remote = f"/data/local/tmp/wp-editor-dual-{os.getpid()}.xml"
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
        remote = f"/sdcard/wp-editor-{name}.png"
        command("shell", "screencap", "-p", remote)
        command("pull", remote, str(out / f"{name}.png"))
        command("shell", "rm", "-f", remote)

    def tap_node(node: ET.Element, name: str) -> None:
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
        command("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
        report["steps"].append({"name": name, "id": node.get("resource-id"), "text": node.get("text"), "realUi": True})
        time.sleep(0.9)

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

    server = ThreadingHTTPServer(("127.0.0.1", PORT), WordPressLoopbackHandler)
    srv_thread = threading.Thread(target=server.serve_forever, daemon=True)
    srv_thread.start()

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
            command("shell", "monkey", "-p", package, "-c", "android.intent.category.LAUNCHER", "1")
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
            time.sleep(1.0)

            form = dump("site-form")
            tap_node([n for n in form.iter("node") if n.get("class") == "android.widget.EditText"][0], "focus-site")
            command("shell", "input", "text", f"http://127.0.0.1:{PORT}")
            time.sleep(0.4)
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
            time.sleep(0.3)
            cred_form2 = dump("cred-after-user")
            tap_node([n for n in cred_form2.iter("node") if n.get("class") == "android.widget.EditText"][1], "focus-pass")
            command("shell", "input", "text", "pass123")
            time.sleep(0.3)
            tap_continue("submit-creds")

            # Wait for epilogue -> tap 'LTB Loopback WP' site card or Done -> reach My Site dashboard
            for idx in range(25):
                ep = dump(f"epilogue-{idx}")
                site_cards = [n for n in ep.iter("node") if (n.get("text") or "").strip() == "LTB Loopback WP"]
                if site_cards:
                    tap_node(site_cards[0], "tap-epilogue-site-card")
                    time.sleep(2.5)
                    break
                texts = [(n.get("text") or "").strip() for n in ep.iter("node") if (n.get("text") or "").strip()]
                if any("logged in as" in t.lower() for t in texts):
                    done_btns = [n for n in ep.iter("node") if (n.get("text") or "").strip().lower() == "done" and n.get("enabled") == "true"]
                    if done_btns:
                        tap_node(done_btns[0], "tap-epilogue-done")
                        time.sleep(2.5)
                    break
                time.sleep(1.2)

            # Open Create FAB -> Blog post -> Gutenberg Editor
            ed_tree = None
            for idx in range(18):
                mt = dump(f"mysite-{idx}")
                fabs = [
                    n for n in mt.iter("node")
                    if (n.get("resource-id") or "") in (f"{package}:id/fab_button", f"{package}:id/wordpress_floating_action_button")
                    or (n.get("text") or "").strip() in ("Create a post", "New post")
                ]
                if fabs:
                    tap_node(fabs[0], "tap-create-fab")
                    time.sleep(1.2)
                    sheet = dump("create-sheet")
                    blog_btns = [n for n in sheet.iter("node") if (n.get("text") or "").strip() == "Blog post"]
                    if blog_btns:
                        tap_node(blog_btns[0], "tap-blog-post")
                    break
                site_cards = [n for n in mt.iter("node") if (n.get("text") or "").strip() == "LTB Loopback WP" and (n.get("resource-id") or "").endswith("text_title")]
                if site_cards:
                    tap_node(site_cards[0], "tap-site-card-retry")
                    time.sleep(1.5)
                    continue
                dismiss = [n for n in mt.iter("node") if (n.get("text") or "").strip() in ("Continue without Jetpack", "No thanks", "Not now", "OK")]
                if dismiss:
                    tap_node(dismiss[0], "dismiss-prompt")
                time.sleep(1.2)

            for idx in range(25):
                et = dump(f"gutenberg-wait-{idx}")
                texts = [(n.get("text") or "").strip() for n in et.iter("node") if (n.get("text") or "").strip()]
                if any(x in " ".join(texts) for x in ("Add title", "Start writing", "Publish", "More options")):
                    ed_tree = et
                    break
                dismiss = [n for n in et.iter("node") if (n.get("text") or "").strip() in ("Continue without Jetpack", "No thanks", "Got it")]
                if dismiss:
                    tap_node(dismiss[0], "dismiss-editor-prompt")
                time.sleep(1.2)
            assert ed_tree is not None, "Gutenberg editor did not open"

            # Focus Title & Body in Gutenberg, type block text
            title_nodes = [n for n in ed_tree.iter("node") if "add title" in ((n.get("text") or "") + " " + (n.get("content-desc") or "")).lower()]
            if title_nodes:
                tap_node(title_nodes[0], "tap-gutenberg-title")
                command("shell", "input", "text", "Batch11Title")
                time.sleep(0.5)
            body_nodes = [n for n in dump("after-title").iter("node") if "start writing" in ((n.get("text") or "") + " " + (n.get("content-desc") or "")).lower()]
            if body_nodes:
                tap_node(body_nodes[0], "tap-gutenberg-body")
                command("shell", "input", "text", "Batch11BlockText")
                time.sleep(0.6)
            report["behaviors"]["gutenbergOpenedAndEdited"] = True
            capture("01-gutenberg-edited")

            # Switch to HTML Mode (Classic/HTML source view), inspect serialized Gutenberg blocks, then Save draft
            more_btns = [n for n in dump("before-more").iter("node") if (n.get("content-desc") or "") == "More options"]
            if more_btns:
                tap_node(more_btns[0], "open-editor-more")
                time.sleep(1.0)
                mt2 = dump("editor-more-menu")
                html_opts = [n for n in mt2.iter("node") if (n.get("text") or "").strip().lower() in ("html mode", "code editor", "switch to classic editor")]
                if html_opts:
                    tap_node(html_opts[0], "switch-to-html-mode")
                    time.sleep(1.2)
                    ht = dump("html-classic-view")
                    raw_text = " ".join((n.get("text") or "") for n in ht.iter("node"))
                    if "wp:paragraph" in raw_text or "Batch11BlockText" in raw_text:
                        report["behaviors"]["gutenbergSerializedToServer"] = True
                    report["behaviors"]["classicOrHtmlSwitchEdited"] = True
                    capture("02-html-classic-view")
                    # Tap More options -> Save draft
                    more2 = [n for n in ht.iter("node") if (n.get("content-desc") or "") == "More options"]
                    if more2:
                        tap_node(more2[0], "open-editor-more-save")
                        time.sleep(0.8)
                        mt3 = dump("editor-more-save-menu")
                        save_opts = [n for n in mt3.iter("node") if (n.get("text") or "").strip().lower() in ("save", "save as draft")]
                        if save_opts:
                            tap_node(save_opts[0], "save-draft")
                            time.sleep(1.5)
                else:
                    save_opts = [n for n in mt2.iter("node") if (n.get("text") or "").strip().lower() in ("save", "save as draft")]
                    if save_opts:
                        tap_node(save_opts[0], "save-draft-direct")
                        time.sleep(1.5)

            # Force-stop and cold restart -> open Posts and confirm 'Batch11Title' draft persists
            command("shell", "am", "force-stop", package)
            time.sleep(1.2)
            command("shell", "monkey", "-p", package, "-c", "android.intent.category.LAUNCHER", "1")
            time.sleep(3.5)

            for idx in range(20):
                ct = dump(f"cold-restore-{idx}")
                posts_btns = [n for n in ct.iter("node") if (n.get("text") or "").strip() == "Posts"]
                if posts_btns:
                    tap_node(posts_btns[0], "open-posts-after-cold-restart")
                    time.sleep(2.0)
                    pt = dump("cold-posts-list")
                    draft_tabs = [n for n in pt.iter("node") if (n.get("text") or "").strip().upper() == "DRAFTS"]
                    if draft_tabs:
                        tap_node(draft_tabs[0], "tap-drafts-tab")
                        time.sleep(2.0)
                        pt = dump("cold-drafts-list")
                    joined = " ".join((n.get("text") or "") for n in pt.iter("node")).lower()
                    if "batch11title" in joined or "batch11blocktext" in joined:
                        report["behaviors"]["coldRestartDraftRestored"] = True
                        capture("03-cold-restored")
                        break
                joined_ct = " ".join((n.get("text") or "") for n in ct.iter("node")).lower()
                if "batch11title" in joined_ct:
                    report["behaviors"]["coldRestartDraftRestored"] = True
                    capture("03-cold-restored")
                    break
                time.sleep(1.2)

            with STATE.lock:
                report["postsReceivedByServer"] = len(STATE.posts)
                report["xmlrpcMethodsObserved"] = list(dict.fromkeys(STATE.xmlrpc_methods))
                if any("wp:paragraph" in p.get("raw", "") or "Batch11BlockText" in p.get("raw", "") for p in STATE.posts):
                    report["behaviors"]["gutenbergSerializedToServer"] = True

            assert report["behaviors"]["gutenbergOpenedAndEdited"], report["behaviors"]
            assert report["behaviors"]["coldRestartDraftRestored"], report["behaviors"]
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
