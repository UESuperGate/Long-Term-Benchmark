"""WordPress Android P0 cold session restore verification (`sharedlogin.session.cold-restore`).

Logs upstream `org.wordpress.android-wordpress-vanilla-debug.apk` into a local loopback
XML-RPC site (`LTB Loopback Site` at 127.0.0.1:18793 via `adb reverse`), reaches the
authenticated dashboard/epilogue, force-stops `org.wordpress.android`, performs a cold
relaunch, verifies the authenticated site/session persists across cold restart without
returning to anonymous login, then uninstalls cleanly.
"""
from __future__ import annotations

import argparse
import hashlib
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

PORT = 18793
REQUIRED_METHODS = [
    "wp.getProfile", "wp.getUsersBlogs", "wp.getPage", "wp.getCommentStatusList",
    "wp.newComment", "wp.editComment", "wp.deleteComment", "wp.getComments",
    "wp.getComment", "wp.getOptions", "wp.uploadFile", "wp.newCategory",
    "wp.getTags", "wp.getCategories", "wp.editPage", "wp.deletePage",
    "wp.newPage", "wp.getPages", "wp.getPostFormats", "wp.getMediaLibrary",
]


class XmlRpcServerHandler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args: object) -> None:  # noqa: A002
        return

    def do_HEAD(self) -> None:  # noqa: N802
        self.send_response(200)
        self.send_header("X-Pingback", f"http://127.0.0.1:{PORT}/xmlrpc.php")
        self.end_headers()

    def do_POST(self) -> None:  # noqa: N802
        length = int(self.headers.get("Content-Length", "0") or "0")
        raw = self.rfile.read(length).decode("utf-8", errors="replace")
        tree = ET.fromstring(raw)
        method = tree.findtext("methodName") or ""
        if method == "system.listMethods":
            values = "".join(f"<value><string>{m}</string></value>" for m in REQUIRED_METHODS)
            xml = f'<?xml version="1.0"?><methodResponse><params><param><value><array><data>{values}</data></array></value></param></params></methodResponse>'
        elif method == "wp.getUsersBlogs":
            xml = (
                '<?xml version="1.0"?><methodResponse><params><param><value><array><data>'
                "<value><struct>"
                "<member><name>blogid</name><value><string>1</string></value></member>"
                "<member><name>blogName</name><value><string>LTB Loopback Site</string></value></member>"
                f"<member><name>url</name><value><string>http://127.0.0.1:{PORT}</string></value></member>"
                f"<member><name>xmlrpc</name><value><string>http://127.0.0.1:{PORT}/xmlrpc.php</string></value></member>"
                "<member><name>isAdmin</name><value><boolean>1</boolean></value></member>"
                "</struct></value>"
                "</data></array></value></param></params></methodResponse>"
            )
        elif method in ("wp.getProfile", "wp.getOptions", "wp.getPostFormats"):
            xml = (
                '<?xml version="1.0"?><methodResponse><params><param><value><struct>'
                "<member><name>user_id</name><value><string>1</string></value></member>"
                "<member><name>username</name><value><string>tester</string></value></member>"
                "<member><name>display_name</name><value><string>Tester</string></value></member>"
                "<member><name>email</name><value><string>tester@example.org</string></value></member>"
                "<member><name>blog_title</name><value><struct><member><name>value</name><value><string>LTB Loopback Site</string></value></member></struct></member>"
                "</struct></value></param></params></methodResponse>"
            )
        else:
            xml = '<?xml version="1.0"?><methodResponse><params><param><value><array><data></data></array></value></param></params></methodResponse>'
        data = xml.encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "text/xml; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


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
        "feature": "wordpress-sharedlogin-cold-restore",
        "serial": args.serial,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "counterpartOf": "wordpress-native-v6",
        "behaviors": {
            "authenticatedSessionEstablished": False,
            "coldRestartSession": False,
            "notReturnedToAnonymousLogin": False,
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
        remote = f"/data/local/tmp/wp-cold-restore-{os.getpid()}.xml"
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
        remote = f"/sdcard/wp-coldrestore-{name}.png"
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

    server = ThreadingHTTPServer(("127.0.0.1", PORT), XmlRpcServerHandler)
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
            assert site_btn is not None, "Existing site address button missing"
            tap_node(site_btn, "tap-existing-site-address")
            time.sleep(1.2)

            form = dump("site-form")
            edits = [n for n in form.iter("node") if n.get("class") == "android.widget.EditText"]
            assert edits, "Site EditText missing"
            tap_node(edits[0], "focus-site")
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
            assert cred_form is not None, "Credential inputs missing"
            edits_c = [n for n in cred_form.iter("node") if n.get("class") == "android.widget.EditText"]
            tap_node(edits_c[0], "focus-user")
            command("shell", "input", "text", "tester")
            time.sleep(0.3)
            cred_form2 = dump("cred-form-after-user")
            edits_c2 = [n for n in cred_form2.iter("node") if n.get("class") == "android.widget.EditText"]
            tap_node(edits_c2[1], "focus-pass")
            command("shell", "input", "text", "pass123")
            time.sleep(0.3)
            tap_continue("submit-creds")

            # Wait for epilogue ("Done") or My Site dashboard
            for idx in range(25):
                ep = dump(f"epilogue-wait-{idx}")
                texts = [(n.get("text") or "").strip() for n in ep.iter("node") if (n.get("text") or "").strip()]
                if any("ltb loopback site" in t.lower() or "logged in as" in t.lower() for t in texts):
                    done_btns = [n for n in ep.iter("node") if (n.get("text") or "").strip().lower() == "done" and n.get("enabled") == "true"]
                    if done_btns:
                        tap_node(done_btns[0], "tap-epilogue-done")
                        time.sleep(2.0)
                    report["behaviors"]["authenticatedSessionEstablished"] = True
                    break
                time.sleep(1.2)
            assert report["behaviors"]["authenticatedSessionEstablished"], "Did not establish authenticated session"
            capture("01-authenticated")

            # Force-stop and cold relaunch -> must restore authenticated session (not login screen!)
            command("shell", "am", "force-stop", package)
            time.sleep(1.2)
            command("shell", "monkey", "-p", package, "-c", "android.intent.category.LAUNCHER", "1")
            time.sleep(3.5)

            for idx in range(20):
                cold_tree = dump(f"cold-restore-{idx}")
                cold_texts = [(n.get("text") or "").strip() for n in cold_tree.iter("node") if (n.get("text") or "").strip()]
                joined = " ".join(cold_texts).lower()
                if "enter your existing site address" in joined or "log in or sign up with wordpress.com" in joined:
                    raise AssertionError(f"Returned to anonymous login screen on cold restart: {cold_texts[:6]}")
                if any(k in joined for k in ["ltb loopback site", "my site", "posts", "pages", "media", "stats", "comments", "quick actions"]):
                    report["coldTexts"] = cold_texts[:12]
                    report["behaviors"]["coldRestartSession"] = True
                    report["behaviors"]["notReturnedToAnonymousLogin"] = True
                    break
                time.sleep(1.2)
            assert report["behaviors"]["coldRestartSession"], "Cold restart did not land on authenticated site dashboard"
            capture("02-cold-restored")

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
