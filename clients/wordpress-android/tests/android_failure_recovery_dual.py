"""WordPress Android P0 failure & recovery verification (`WordPress.application_root.failure.recovery`).

Installs upstream `org.wordpress.android-wordpress-vanilla-debug.apk` on Android emulator,
launches, taps 'Enter your existing site address', submits an unreachable URL to verify
explicit connection failure UI, then starts a local loopback discovery server on 127.0.0.1:18786
with `adb reverse`, retries with `http://127.0.0.1:18786`, and verifies recovery to the
username/password login form without crash, then uninstalls cleanly.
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

PORT = 18786
REQUIRED_METHODS = [
    "wp.getProfile", "wp.getUsersBlogs", "wp.getPage", "wp.getCommentStatusList",
    "wp.newComment", "wp.editComment", "wp.deleteComment", "wp.getComments",
    "wp.getComment", "wp.getOptions", "wp.uploadFile", "wp.newCategory",
    "wp.getTags", "wp.getCategories", "wp.editPage", "wp.deletePage",
    "wp.newPage", "wp.getPages", "wp.getPostFormats", "wp.getMediaLibrary",
]


class DiscoveryHandler(BaseHTTPRequestHandler):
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

    def do_GET(self) -> None:  # noqa: N802
        if self.path.startswith("/wp-json"):
            payload = json.dumps({"name": "LTB Loopback WordPress", "url": f"http://127.0.0.1:{PORT}"}).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)
            return
        if self.path.startswith("/?rsd") or self.path.startswith("/xmlrpc.php"):
            xml = (
                '<?xml version="1.0" encoding="UTF-8"?>'
                '<rsd version="1.0" xmlns="http://archipelago.phrasewise.com/rsd">'
                f'<service><engineName>WordPress</engineName><homePageLink>http://127.0.0.1:{PORT}</homePageLink>'
                f'<apis><api name="WordPress" blogID="1" preferred="true" apiLink="http://127.0.0.1:{PORT}/xmlrpc.php"/></apis>'
                "</service></rsd>"
            ).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/rsd+xml")
            self.send_header("Content-Length", str(len(xml)))
            self.end_headers()
            self.wfile.write(xml)
            return
        html = (
            "<!doctype html><html><head>"
            f'<link rel="EditURI" type="application/rsd+xml" title="RSD" href="http://127.0.0.1:{PORT}/xmlrpc.php?rsd">'
            "</head><body><h1>LTB Loopback</h1></body></html>"
        ).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("X-Pingback", f"http://127.0.0.1:{PORT}/xmlrpc.php")
        self.send_header("Content-Length", str(len(html)))
        self.end_headers()
        self.wfile.write(html)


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
        "feature": "wordpress-application-root-failure-recovery",
        "serial": args.serial,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "behaviors": {
            "failureSurfaced": False,
            "recoveryVerified": False,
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
        remote = f"/data/local/tmp/wp-recovery-{os.getpid()}.xml"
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
        remote = f"/sdcard/wp-recovery-{name}.png"
        command("shell", "screencap", "-p", remote)
        command("pull", remote, str(out / f"{name}.png"))
        command("shell", "rm", "-f", remote)

    def tap_node(node: ET.Element, name: str) -> None:
        x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds", "")))
        command("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
        report["steps"].append({"name": name, "id": node.get("resource-id"), "text": node.get("text"), "realUi": True})
        time.sleep(0.9)

    def tap_continue(name: str) -> None:
        for attempt in range(5):
            cur = dump(f"{name}-before-{attempt}")
            btns = [
                n for n in cur.iter("node")
                if ((n.get("resource-id") or "").endswith("bottom_button") or (n.get("text") or "").strip().lower() in ("next", "continue"))
                and n.get("enabled") == "true"
            ]
            if btns:
                tap_node(btns[0], name)
                return
            time.sleep(0.5)
        raise AssertionError(f"Enabled Continue/Next button missing for {name}")

    server = ThreadingHTTPServer(("127.0.0.1", PORT), DiscoveryHandler)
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
                time.sleep(1.5)
            assert site_btn is not None, "Existing site address entry button missing"
            tap_node(site_btn, "tap-existing-site-address")
            time.sleep(1.5)

            # Step 1: Enter invalid/unreachable site address and submit -> expect explicit failure message
            form = dump("site-address-form")
            edits = [n for n in form.iter("node") if n.get("class") == "android.widget.EditText"]
            assert edits, "Site address EditText missing"
            tap_node(edits[0], "focus-site-input")
            command("shell", "input", "text", "http://127.0.0.1:19999")
            time.sleep(0.5)
            tap_continue("submit-unreachable-url")

            # Wait for Username/Password form on unreachable URL, then submit credentials to trigger failure
            user_form = None
            for idx in range(15):
                utree = dump(f"cred-form-{idx}")
                edits_u = [n for n in utree.iter("node") if n.get("class") == "android.widget.EditText"]
                if len(edits_u) >= 2:
                    user_form = utree
                    break
                time.sleep(1.0)
            assert user_form is not None, "Username/Password form did not appear"
            edits_u = [n for n in user_form.iter("node") if n.get("class") == "android.widget.EditText"]
            tap_node(edits_u[0], "focus-username-fail")
            command("shell", "input", "text", "tester")
            time.sleep(0.3)
            user_form2 = dump("cred-form-after-user")
            edits_u2 = [n for n in user_form2.iter("node") if n.get("class") == "android.widget.EditText"]
            tap_node(edits_u2[1], "focus-password-fail")
            command("shell", "input", "text", "pass123")
            time.sleep(0.3)
            tap_continue("submit-unreachable-creds")

            err_texts: list[str] = []
            for idx in range(20):
                etree = dump(f"error-wait-{idx}")
                texts = [(n.get("text") or "").strip() for n in etree.iter("node") if (n.get("text") or "").strip()]
                err_hits = [
                    t for t in texts
                    if any(w in t.lower() for w in ["couldn't", "could not", "unable", "connect", "invalid", "error", "wrong", "failed", "incorrect", "try again"])
                ]
                if err_hits:
                    err_texts = err_hits
                    break
                time.sleep(1.2)
            assert err_texts, "Expected failure message did not surface on unreachable URL credentials submit"
            report["errorTextsObserved"] = err_texts
            report["behaviors"]["failureSurfaced"] = True
            capture("failure-state")

            # Step 2: Recover by going back to site-address form and entering live loopback XML-RPC server
            site_edit_tree = None
            for back_try in range(4):
                command("shell", "input", "keyevent", "4")
                time.sleep(1.2)
                bt = dump(f"back-{back_try}")
                edits_b = [n for n in bt.iter("node") if n.get("class") == "android.widget.EditText" and "username" not in (n.get("text") or "").lower()]
                labels_b = " ".join((n.get("text") or "").lower() for n in bt.iter("node"))
                if edits_b and "address of the wordpress site" in labels_b:
                    site_edit_tree = bt
                    break
            assert site_edit_tree is not None, "Could not navigate back to site-address entry screen"
            edits2 = [n for n in site_edit_tree.iter("node") if n.get("class") == "android.widget.EditText"]
            tap_node(edits2[0], "focus-recovery-input")
            command("shell", "input", "keyevent", "123")  # MOVE_END
            for _ in range(32):
                command("shell", "input", "keyevent", "67")  # DEL
            command("shell", "input", "text", f"http://127.0.0.1:{PORT}")
            time.sleep(0.5)
            tap_continue("submit-recovery-url")

            rec_form = None
            for idx in range(15):
                rf = dump(f"recover-cred-{idx}")
                edits_r = [n for n in rf.iter("node") if n.get("class") == "android.widget.EditText"]
                if len(edits_r) >= 2:
                    rec_form = rf
                    break
                time.sleep(1.0)
            assert rec_form is not None, "Recovery Username/Password form missing"
            edits_r = [n for n in rec_form.iter("node") if n.get("class") == "android.widget.EditText"]
            tap_node(edits_r[0], "focus-username-recover")
            command("shell", "input", "text", "tester")
            time.sleep(0.3)
            rec_form2 = dump("recover-cred-after-user")
            edits_r2 = [n for n in rec_form2.iter("node") if n.get("class") == "android.widget.EditText"]
            tap_node(edits_r2[1], "focus-password-recover")
            command("shell", "input", "text", "pass123")
            time.sleep(0.3)
            tap_continue("submit-recovery-creds")

            recovered = False
            for idx in range(25):
                rtree = dump(f"recover-wait-{idx}")
                texts = [(n.get("text") or "").strip() for n in rtree.iter("node") if (n.get("text") or "").strip()]
                if any(k in " ".join(texts).lower() for k in ["ltb loopback site", "done", "logged in as", "my site", "posts", "continue"]):
                    # Ignore the credential screen's own "Continue" button
                    if not any("enter your account information" in t.lower() for t in texts):
                        recovered = True
                        report["recoveryTexts"] = texts[:10]
                        break
                time.sleep(1.2)
            assert recovered, "Recovery epilogue / dashboard did not appear after valid loopback login"
            report["behaviors"]["recoveryVerified"] = True
            capture("recovered-state")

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
