"""WordPress HarmonyOS P0 self-hosted RSD discovery fallback verification (`sharedlogin.selfhosted.discovery-fallback`).

Verifies the migrated HarmonyOS HAP handles a self-hosted site whose root `/xmlrpc.php`
returns 404, fetches HTML `<link rel="EditURI" type="application/rsd+xml" href="/rsd.xml">`,
follows RSD `<api name="WordPress" apiLink="http://127.0.0.1:18792/custom-xmlrpc.php">`,
authenticates into the dashboard (`posts`, `comments`, `media`), and cleans up cleanly.
"""
from __future__ import annotations

import argparse
import hashlib
import json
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
from ltb_arkts_ui import tap_control
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin

PORT = 18792
REQUIRED_METHODS = [
    "wp.getProfile", "wp.getUsersBlogs", "wp.getPage", "wp.getCommentStatusList",
    "wp.newComment", "wp.editComment", "wp.deleteComment", "wp.getComments",
    "wp.getComment", "wp.getOptions", "wp.uploadFile", "wp.newCategory",
    "wp.getTags", "wp.getCategories", "wp.editPage", "wp.deletePage",
    "wp.newPage", "wp.getPages",
]


class FallbackState:
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.paths_seen: list[str] = []


STATE = FallbackState()


class RsdFallbackHandler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args: object) -> None:  # noqa: A002
        return

    def _send(self, code: int, body: bytes, content_type: str) -> None:
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:  # noqa: N802
        with STATE.lock:
            STATE.paths_seen.append(f"GET {self.path}")
        if self.path in ("/", ""):
            html = (
                "<!doctype html><html><head>"
                f'<link rel="EditURI" type="application/rsd+xml" title="RSD" href="/rsd.xml">'
                "</head><body><h1>Self-hosted RSD Fallback Site</h1></body></html>"
            ).encode("utf-8")
            self._send(200, html, "text/html; charset=utf-8")
            return
        if self.path == "/rsd.xml":
            rsd = (
                '<?xml version="1.0" encoding="UTF-8"?>'
                '<rsd version="1.0" xmlns="http://archipelago.phrasewise.com/rsd">'
                f'<service><engineName>WordPress</engineName><homePageLink>http://127.0.0.1:{PORT}</homePageLink>'
                f'<apis><api name="WordPress" blogID="1" preferred="true" apiLink="http://127.0.0.1:{PORT}/sub/xmlrpc.php"/></apis>'
                "</service></rsd>"
            ).encode("utf-8")
            self._send(200, rsd, "application/rsd+xml")
            return
        self._send(404, b"Not Found", "text/plain")

    def do_POST(self) -> None:  # noqa: N802
        with STATE.lock:
            STATE.paths_seen.append(f"POST {self.path}")
        if self.path == "/xmlrpc.php":
            self._send(404, b"Direct /xmlrpc.php disabled", "text/plain")
            return
        if self.path != "/sub/xmlrpc.php":
            self._send(404, b"Not Found", "text/plain")
            return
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
                "<member><name>blogName</name><value><string>RSD Fallback Site</string></value></member>"
                f"<member><name>url</name><value><string>http://127.0.0.1:{PORT}</string></value></member>"
                f"<member><name>xmlrpc</name><value><string>http://127.0.0.1:{PORT}/sub/xmlrpc.php</string></value></member>"
                "<member><name>isAdmin</name><value><boolean>1</boolean></value></member>"
                "</struct></value>"
                "</data></array></value></param></params></methodResponse>"
            )
        else:
            xml = '<?xml version="1.0"?><methodResponse><params><param><value><array><data></data></array></value></param></params></methodResponse>'
        self._send(200, xml.encode("utf-8"), "text/xml; charset=utf-8")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--serial", default="127.0.0.1:5555")
    parser.add_argument("--evidence", type=Path, required=True)
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    (out / "test-source.py").write_bytes(Path(__file__).read_bytes())

    binary = str(hdc_bin())
    bundle = "org.wordpress.harmony.baseline"
    hap = ROOT / "clients/wordpress-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap"
    digest = hashlib.sha256(hap.read_bytes()).hexdigest()

    report: dict[str, object] = {
        "schemaVersion": 1,
        "kind": "shared-client-real-ui-regression",
        "platform": "harmony",
        "feature": "wordpress-selfhosted-discovery-fallback",
        "serial": args.serial,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "counterpartOf": "wordpress-android-selfhosted-discovery-v3",
        "behaviors": {
            "directXmlrpc404Handled": False,
            "rsdFallbackEndpointDiscovered": False,
            "authenticatedDashboardReached": False,
        },
        "steps": [],
        "passed": False,
        "verdict": "FAIL",
        "artifact": {
            "sha256": digest,
            "bytes": hap.stat().st_size,
            "rebuildPath": str(hap.relative_to(ROOT)).replace("\\", "/"),
            "copiedToEvidence": False,
        },
    }

    def command(*values: str, timeout: int = 90) -> str:
        res = subprocess.run(
            [binary, "-t", args.serial, *values],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
        )
        if res.returncode or "[Fail]" in res.stdout:
            raise RuntimeError(res.stdout + res.stderr)
        return res.stdout

    def dump(name: str) -> str:
        for _ in range(5):
            resp = command("shell", "uitest", "dumpLayout")
            m = re.search(r"/data/\S+\.json", resp)
            if m:
                payload = command("shell", "cat", m.group())
                command("shell", "rm", "-f", m.group())
                (out / f"{name}.json").write_text(payload, encoding="utf-8")
                return payload
            time.sleep(1)
        raise RuntimeError(f"dumpLayout failed: {name}")

    def attributes(payload: str) -> list[dict[str, str]]:
        def walk(node: dict[str, object]):
            yield node.get("attributes", {})  # type: ignore[misc]
            for child in node.get("children", []):  # type: ignore[attr-defined]
                yield from walk(child)

        return list(walk(json.loads(payload)))  # type: ignore[arg-type]

    def wait_for(control_id: str, name: str, timeout: int = 45) -> str:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            if any(a.get("id") == control_id and a.get("visible") != "false" for a in attributes(payload)):
                return payload
            time.sleep(1)
        raise AssertionError(f"Timed out waiting for control id={control_id}")

    server = ThreadingHTTPServer(("127.0.0.1", PORT), RsdFallbackHandler)
    srv_thread = threading.Thread(target=server.serve_forever, daemon=True)
    srv_thread.start()

    lease = lock_path("ltb-harmony-device-" + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open("a+") as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command("uninstall", bundle)
            except Exception:
                pass
            command("install", str(hap))
            command("rport", f"tcp:{PORT}", f"tcp:{PORT}")
            command("shell", "aa", "force-stop", bundle)
            command("shell", "aa", "start", "-a", "EntryAbility", "-b", bundle)

            wait_for("login", "01-launch")
            report["steps"].append(tap_control(binary, args.serial, "site-address", "enter-site", out / "02-site.json", action_type="inputText", text_value=f"http://127.0.0.1:{PORT}", replace_text=True, hide_keyboard=True))
            report["steps"].append(tap_control(binary, args.serial, "username", "enter-user", out / "03-user.json", action_type="inputText", text_value="tester", replace_text=True, hide_keyboard=True))
            report["steps"].append(tap_control(binary, args.serial, "password", "enter-pass", out / "04-pass.json", action_type="inputText", text_value="pass123", replace_text=True, hide_keyboard=True))
            report["steps"].append(tap_control(binary, args.serial, "login", "submit-login", out / "05-login.json"))

            dash_payload = wait_for("posts", "06-dashboard", timeout=35)
            dash_ids = {a.get("id") for a in attributes(dash_payload)}
            assert {"posts", "comments", "media"}.issubset(dash_ids), dash_ids

            with STATE.lock:
                paths = list(STATE.paths_seen)
            report["pathsObserved"] = paths
            assert "POST /xmlrpc.php" in paths, paths
            assert "GET /" in paths and "GET /rsd.xml" in paths, paths
            assert "POST /sub/xmlrpc.php" in paths, paths
            report["behaviors"]["directXmlrpc404Handled"] = True
            report["behaviors"]["rsdFallbackEndpointDiscovered"] = True
            report["behaviors"]["authenticatedDashboardReached"] = True

            report["passed"] = True
            report["verdict"] = "PASS"
        except Exception as exc:
            report["error"] = str(exc)
            try:
                dump("failure")
            except Exception:
                pass
            raise
        finally:
            try:
                command("fport", "rm", f"tcp:{PORT}", f"tcp:{PORT}")
            except Exception:
                pass
            try:
                command("shell", "aa", "force-stop", bundle)
            except Exception:
                pass
            try:
                command("uninstall", bundle)
                report["cleanupUninstalled"] = True
            except Exception as exc:
                report["cleanupWarning"] = str(exc)
            server.shutdown()
            server.server_close()
            (out / "report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(json.dumps({"verdict": report["verdict"], "passed": report["passed"], "behaviors": report["behaviors"]}, indent=2))


if __name__ == "__main__":
    main()
